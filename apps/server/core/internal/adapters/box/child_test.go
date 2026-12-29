package box_test

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"io"
	"reflect"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/adapters/box/qjs"
	"ecran.live/server/internal/domain"
)

// The child's side, run here and not in a process of its own: what it does
// when the server's side is not what it should be. A child holds the server
// to the pipe's form as the server holds the child.

// frame is a frame as bytes, whatever its length says.
func frame(kind byte, length int, bytes []byte) []byte {
	head := [5]byte{kind}
	binary.LittleEndian.PutUint32(head[1:], uint32(length))
	return append(head[:], bytes...)
}

func whole(kind byte, bytes []byte) []byte { return frame(kind, len(bytes), bytes) }

// second is an ask's time, a second of it, and what the file is told.
func second(told string) []byte { return append(box.Number(1000), told...) }

// counted counts what was read of it.
type counted struct {
	from io.Reader
	read int
}

func (c *counted) Read(p []byte) (int, error) {
	n, err := c.from.Read(p)
	c.read += n
	return n, err
}

func TestTheChildAnswersOverItsPipe(t *testing.T) {
	var said bytes.Buffer
	in := append(whole(box.TheFile, []byte(`export function rows(ask) { return ask.date }`)), whole(box.TheAsk, second(`{"date":"2031-05-18"}`))...)
	if err := box.Child(bytes.NewReader(in), &said); err != nil {
		t.Fatal(err)
	}
	kind, answer, err := box.Receive(bufio.NewReader(&said))
	if err != nil || kind != box.Answered || string(answer) != `"2031-05-18"` {
		t.Errorf("the child said a frame of kind %q, %q and %v", kind, answer, err)
	}
	if said.Len() != 0 {
		t.Errorf("the child said %d bytes after its answer", said.Len())
	}
}

func TestTheChildSaysNothingToAServerOutOfForm(t *testing.T) {
	file := whole(box.TheFile, []byte(`export function rows() { return 1 }`))
	ask := whole(box.TheAsk, second(`{}`))
	for name, in := range map[string][]byte{
		"nothing at all":                 nil,
		"an ask before the file":         append(append([]byte{}, ask...), file...),
		"two files":                      append(append([]byte{}, file...), file...),
		"a file and nothing":             file,
		"a file cut short":               frame(box.TheFile, 100, []byte("function")),
		"an ask without its time":        append(append([]byte{}, file...), whole(box.TheAsk, []byte{1, 2})...),
		"an ask with no time at all":     append(append([]byte{}, file...), whole(box.TheAsk, append(box.Number(0), `{}`...))...),
		"a frame of no kind for the ask": append(append([]byte{}, file...), whole('Z', second(`{}`))...),
	} {
		t.Run(name, func(t *testing.T) {
			var said bytes.Buffer
			if err := box.Child(bytes.NewReader(in), &said); err == nil {
				t.Error("the child went on")
			}
			if said.Len() != 0 {
				t.Errorf("the child said %d bytes", said.Len())
			}
		})
	}
}

func TestTheChildRefusesAFrameTooLongBeforeItReadsIt(t *testing.T) {
	long := &counted{from: io.MultiReader(bytes.NewReader(frame(box.TheFile, box.FrameMost+1, nil)), strings.NewReader(strings.Repeat(" ", box.FrameMost+1)))}
	var said bytes.Buffer
	if err := box.Child(long, &said); err == nil {
		t.Error("the child took a frame longer than a frame may be")
	}
	// It reads through a buffer of its own, and no further.
	if long.read > 1<<20 {
		t.Errorf("the child read %d bytes of a frame it had to refuse", long.read)
	}
	// The control: the longest frame there may be is read.
	most := append(frame(box.TheFile, box.FrameMost, bytes.Repeat([]byte(" "), box.FrameMost-8)), "rows=1;;"...)
	in := append(most, whole(box.TheAsk, second(`{}`))...)
	if err := box.Child(bytes.NewReader(in), &said); err != nil {
		t.Errorf("the child refused the longest frame there may be: %v", err)
	}
}

// answering is a child run here, whose fetch is answered with these bytes.
func answering(t *testing.T, answer []byte) (byte, []byte, error) {
	t.Helper()
	toChild, fromServer := io.Pipe()
	toServer, fromChild := io.Pipe()
	ended := make(chan error, 1)
	go func() {
		err := box.Child(toChild, fromChild)
		fromChild.Close()
		ended <- err
	}()
	go func() {
		_, _ = fromServer.Write(whole(box.TheFile, []byte(`export async function rows(ask, host) {
  try { const answer = await host.fetch("https://lists.example.org/"); return [answer.status, await answer.text()] } catch (error) { return error.message }
}`)))
		_, _ = fromServer.Write(whole(box.TheAsk, append(box.Number(20000), `{}`...)))
	}()
	from := bufio.NewReader(toServer)
	if kind, address, err := box.Receive(from); err != nil || kind != box.Wanted || string(address) != "https://lists.example.org/" {
		t.Fatalf("the child wanted a frame of kind %q, %q and %v", kind, address, err)
	}
	go func() {
		_, _ = fromServer.Write(answer)
		fromServer.Close()
	}()
	kind, said, _ := box.Receive(from)
	select {
	case err := <-ended:
		return kind, said, err
	case <-time.After(30 * time.Second):
		t.Fatal("the child did not end")
		return 0, nil, nil
	}
}

func TestTheChildHoldsAFetchsAnswerToItsForm(t *testing.T) {
	if kind, said, err := answering(t, whole(box.Fetched, append(box.Number(201), "made"...))); err != nil || kind != box.Answered || string(said) != `[201,"made"]` {
		t.Errorf("a fetch that was made: the child said %q, %q and %v", kind, said, err)
	}
	if kind, said, err := answering(t, whole(box.Refused, []byte("not today"))); err != nil || kind != box.Answered || string(said) != `"not today"` {
		t.Errorf("a fetch that was not made: the child said %q, %q and %v", kind, said, err)
	}
	if kind, said, err := answering(t, whole(box.Refused, nil)); err != nil || kind != box.Answered || string(said) != `"the address was not fetched"` {
		t.Errorf("a fetch that was not made, with no word why: the child said %q, %q and %v", kind, said, err)
	}
	for name, answer := range map[string][]byte{
		"an answer without its status": whole(box.Fetched, []byte{1}),
		"a frame of no kind":           whole('Z', []byte("something")),
		"the file again":               whole(box.TheFile, []byte("rows = () => 2")),
		"a frame too long":             frame(box.Fetched, box.FrameMost+1, nil),
		"nothing":                      nil,
	} {
		if kind, said, err := answering(t, answer); err == nil || len(said) != 0 {
			t.Errorf("a fetch answered with %s: the child said %q, %q and %v", name, kind, said, err)
		}
	}
}

// Everything the interpreter can ask of a system is one of these, and of
// them it is told the time and that there is no environment. The rest is a
// refusal, whatever it is called with.
func TestEveryAskOfASystemIsARefusal(t *testing.T) {
	const asks = 21
	if n := reflect.TypeFor[qjs.Xwasi_snapshot_preview1]().NumMethod(); n != asks {
		t.Fatalf("the interpreter's module asks its system for %d things, and %d are known", n, asks)
	}
	answered := map[string]bool{"Xclock_time_get": true, "Xenviron_get": true, "Xenviron_sizes_get": true, "Xproc_exit": true}
	refusals := reflect.ValueOf(box.Refusals())
	refused := 0
	for i := range refusals.NumMethod() {
		name, method := refusals.Type().Method(i).Name, refusals.Method(i)
		if !strings.HasPrefix(name, "X") || answered[name] {
			continue
		}
		if !strings.HasPrefix(name, "Xfd_") && !strings.HasPrefix(name, "Xpath_") && name != "Xpoll_oneoff" {
			t.Errorf("%s is neither a file's nor a wait: what is it answered?", name)
		}
		for _, given := range []int64{0, 1, 2, 3, 1 << 20} {
			arguments := make([]reflect.Value, method.Type().NumIn())
			for a := range arguments {
				arguments[a] = reflect.ValueOf(given).Convert(method.Type().In(a))
			}
			if said := method.Call(arguments); len(said) != 1 || said[0].Int() == 0 {
				t.Errorf("%s, asked with %d, was not refused", name, given)
			}
		}
		refused++
	}
	if refused != asks-len(answered) {
		t.Errorf("%d asks were refused, and %d should be", refused, asks-len(answered))
	}
}

// The box's memory is the made file's own most, and that is the domain's.
func TestTheMadeFilesMemoryIsTheBoxs(t *testing.T) {
	if _, most := qjs.MemoryLimits(); most<<16 != domain.BoxMemory {
		t.Errorf("the made file lets the interpreter have %d MiB, and a box has %d", most>>4, domain.BoxMemory>>20)
	}
}
