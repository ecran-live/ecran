package box_test

import (
	"bufio"
	"context"
	"encoding/binary"
	"encoding/json"
	"errors"
	"os"
	"runtime"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/domain"
)

// The stand-ins: children that do what a child must not. The box is the
// second wall, so the server holds a child as it holds the file: whatever
// the child says, it is somebody else's by then.
var standIns = map[string]func(){
	// Says what it finds around it: what a child is started with.
	"look": func() {
		taken()
		found, _ := json.Marshal(map[string]any{"environment": os.Environ(), "arguments": os.Args[1:], "open": open()})
		say(box.Answered, found)
	},
	// Its own Go code recurses without end.
	"deep": box.Fall,
	// Leaves without a word.
	"gone": func() {},
	// Neither reads nor says anything, for as long as it is let.
	"mute": func() { time.Sleep(stays) },
	// Says a frame of no kind, and stays.
	"stays": func() { taken(); say('Z', []byte("something")); time.Sleep(stays) },
	// Answers, and stays to be asked again.
	"lingers": func() { taken(); say(box.Answered, []byte(`"so"`)); time.Sleep(stays) },
	// Says a frame of no kind.
	"odd": func() { taken(); say('Z', []byte("something")) },
	// Says a frame longer than a frame may be, and sends all of it. It is a
	// file's own words by its kind, which are cut and never refused for
	// their length: only the frame's bound stands against it.
	"long": func() { taken(); say(box.Failed, make([]byte, box.FrameMost+1)) },
	// Answers more than a file may answer.
	"much": func() { taken(); say(box.Answered, make([]byte, domain.FileAnswerMost+1)) },
	// Answers the most a file may.
	"most": func() { taken(); say(box.Answered, make([]byte, domain.FileAnswerMost)) },
	// Wants one fetch more than a file gets.
	"greedy": func() {
		from := taken()
		for range domain.FileFetchesMost + 1 {
			say(box.Wanted, []byte("https://lists.example.org/"))
			if _, _, err := box.Receive(from); err != nil {
				return
			}
		}
		say(box.Answered, []byte(`"every one was fetched"`))
	},
	// Wants an address longer than an address may be.
	"far": func() {
		from := taken()
		say(box.Wanted, []byte("https://lists.example.org/"+strings.Repeat("a", domain.FetchAddressMost)))
		_, _, _ = box.Receive(from)
		say(box.Answered, []byte(`"it was fetched"`))
	},
	// Says what the server told it for a fetch, as it was told.
	"echo": func() {
		from := taken()
		say(box.Wanted, []byte("https://lists.example.org/"))
		kind, bytes, _ := box.Receive(from)
		said, _ := json.Marshal(map[string]any{"kind": string(kind), "bytes": len(bytes), "words": string(bytes[:min(len(bytes), 200)])})
		say(box.Answered, said)
	},
	// Says its file's words as longer than is kept, and not as text.
	"wordy": func() { taken(); say(box.Failed, append([]byte{0xff, 0xfe}, make([]byte, 2*domain.FileSaidMost)...)) },
}

// stays is how long a stand-in that does not leave is there, when nothing
// ends it: longer than any test waits, and not for good.
const stays = 90 * time.Second

// taken reads the file and the ask, as a child does first.
func taken() *bufio.Reader {
	from := bufio.NewReader(os.Stdin)
	for range 2 {
		if _, _, err := box.Receive(from); err != nil {
			os.Exit(1)
		}
	}
	return from
}

// say writes a frame without asking how long it may be.
func say(kind byte, bytes []byte) {
	head := [5]byte{kind}
	binary.LittleEndian.PutUint32(head[1:], uint32(len(bytes)))
	_, _ = os.Stdout.Write(append(head[:], bytes...))
}

// standIn asks a stand-in of a word, and fails the test if it takes long:
// a stand-in says what it says at once, and one that stays after it is
// killed, not waited for until the clock.
func standIn(t *testing.T, word string, fetch domain.Fetch) ([]byte, error) {
	t.Helper()
	began := time.Now()
	answer, err := boxes(t, box.Times{Own: 20 * time.Second, Kill: 6 * time.Second}).Saying(word).Rows(context.Background(), "1", day, fetch)
	if took := time.Since(began); took > 4*time.Second {
		t.Errorf("the child %q was waited on for %v: it should have been ended at once", word, took)
	}
	return answer, err
}

func TestAChildOutOfFormIsTheBoxBroken(t *testing.T) {
	for word, what := range map[string]string{
		"gone":  "leaves without a word",
		"odd":   "says a frame of no kind",
		"stays": "says a frame of no kind and stays",
		"long":  "says a frame longer than a frame may be",
		"much":  "answers more than a file may",
		"deep":  "falls in its own Go code",
	} {
		t.Run(what, func(t *testing.T) {
			t.Parallel()
			answer, err := standIn(t, word, nothing(t))
			if !errors.Is(err, domain.ErrBoxFell) {
				t.Errorf("a child that %s was answered %d bytes and %v", what, len(answer), err)
			}
		})
	}
	// The control: the most a file may answer is an answer.
	if answer, err := standIn(t, "most", nothing(t)); err != nil || len(answer) != domain.FileAnswerMost {
		t.Errorf("a child that answers the most a file may was answered %d bytes and %v", len(answer), err)
	}
}

func TestAChildThatWantsTooManyFetchesIsEnded(t *testing.T) {
	var made atomic.Int32
	fetch := func(context.Context, string) (domain.Fetched, error) {
		made.Add(1)
		return domain.Fetched{Status: 200}, nil
	}
	if _, err := standIn(t, "greedy", fetch); !errors.Is(err, domain.ErrBoxFell) {
		t.Errorf("a child that wanted one fetch too many was answered %v", err)
	}
	if made.Load() != domain.FileFetchesMost {
		t.Errorf("%d fetches were made for one ask, and %d may be", made.Load(), domain.FileFetchesMost)
	}
}

func TestAChildThatWantsAnAddressTooLongIsEnded(t *testing.T) {
	fetch := func(_ context.Context, address string) (domain.Fetched, error) {
		t.Errorf("an address of %d bytes was fetched", len(address))
		return domain.Fetched{Status: 200}, nil
	}
	if _, err := standIn(t, "far", fetch); !errors.Is(err, domain.ErrBoxFell) {
		t.Errorf("a child that wanted an address too long was answered %v", err)
	}
}

func TestAFetchedAnswerIsCutForTheChild(t *testing.T) {
	fetch := func(context.Context, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: make([]byte, domain.FetchedMost+1000)}, nil
	}
	answer, err := standIn(t, "echo", fetch)
	if err != nil {
		t.Fatal(err)
	}
	var told struct {
		Kind  string
		Bytes int
	}
	if json.Unmarshal(answer, &told) != nil || told.Kind != string(box.Fetched) || told.Bytes != 4+domain.FetchedMost {
		t.Errorf("the child was handed %s, and should have been handed the status and %d bytes", answer, domain.FetchedMost)
	}
}

func TestWhyAFetchWasNotMadeIsCutForTheChild(t *testing.T) {
	fetch := func(context.Context, string) (domain.Fetched, error) {
		return domain.Fetched{}, errors.New("that host was not approved" + strings.Repeat(".", 2*domain.FileSaidMost))
	}
	answer, err := standIn(t, "echo", fetch)
	if err != nil {
		t.Fatal(err)
	}
	var told struct {
		Kind, Words string
		Bytes       int
	}
	if json.Unmarshal(answer, &told) != nil || told.Kind != string(box.Refused) || told.Bytes != domain.FileSaidMost || !strings.HasPrefix(told.Words, "that host was not approved") {
		t.Errorf("the child was told %s", answer)
	}
}

func TestWhatAChildSaysAFileSaidIsCutAndIsText(t *testing.T) {
	_, err := standIn(t, "wordy", nothing(t))
	said := saidBy(t, err)
	if len(said) > domain.FileSaidMost || !strings.HasPrefix(said, "?\x00") {
		t.Errorf("%d bytes of what a child said were kept, beginning %q", len(said), said[:min(len(said), 8)])
	}
}

// A child is asked once: it is killed after its answer, whether it leaves
// by itself or not.
func TestAChildThatAnsweredIsKilled(t *testing.T) {
	if answer, err := standIn(t, "lingers", nothing(t)); err != nil || string(answer) != `"so"` {
		t.Errorf("a child that answers and stays was answered %q and %v", answer, err)
	}
}

func TestAChildThatSaysNothingIsKilled(t *testing.T) {
	began := time.Now()
	_, err := boxes(t, box.Times{Own: 20 * time.Second, Kill: 300 * time.Millisecond}).Saying("mute").Rows(context.Background(), "1", day, nothing(t))
	if !errors.Is(err, domain.ErrBoxEnded) {
		t.Errorf("a child that says nothing was answered %v", err)
	}
	if took := time.Since(began); took > 10*time.Second {
		t.Errorf("a child that says nothing was waited on for %v", took)
	}
}

// What a child is started with: nothing of the server's.
func TestAChildIsGivenNothingOfTheServers(t *testing.T) {
	t.Setenv("ECRAN_DATA_DIR", "/a/folder/of/the/server")
	t.Setenv("HOME", "/a/home")
	held := holding(t)
	answer, err := standIn(t, "look", nothing(t))
	if err != nil {
		t.Fatal(err)
	}
	var found struct {
		Environment []string
		Arguments   []string
		Open        []descriptor
	}
	if err := json.Unmarshal(answer, &found); err != nil {
		t.Fatal(err)
	}
	for _, variable := range found.Environment {
		// Windows starts no program without this one, and Go adds it.
		if runtime.GOOS == "windows" && strings.HasPrefix(strings.ToUpper(variable), "SYSTEMROOT=") {
			continue
		}
		t.Errorf("the child has a variable of its environment: %s", variable)
	}
	if len(found.Arguments) != 1 || found.Arguments[0] != "look" {
		t.Errorf("the child was started with %q, and should be with its word alone", found.Arguments)
	}
	held.notIn(t, found.Open)
}
