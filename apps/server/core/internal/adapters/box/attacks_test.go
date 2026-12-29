package box_test

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/domain"
)

// What a file can do to go on for ever: in its own code, and in the
// interpreter's own, which no check between two of the file's steps reaches.
var hangs = map[string]string{
	"a loop without end":                  `for (;;) {}`,
	"a regular expression built to hang":  `/^(a+)+$/.test("a".repeat(40) + "b")`,
	"indexOf at its worst":                `for (;;) "a".repeat(4e6).indexOf("a".repeat(2e6) + "b")`,
	"a loop of JSON.stringify":            `const a = new Array(2e5).fill(1.5); for (;;) JSON.stringify(a)`,
	"sorts without end":                   `const t = new Float64Array(3e6); for (;;) { for (let i = 0; i < t.length; i += 3) t[i] = -i * 7919 % 100003; t.sort() }`,
	"copyWithin for ever":                 `const u = new Uint8Array(28e6); for (;;) u.copyWithin(1, 0)`,
	"a promise that makes a promise":      `(function next() { Promise.resolve().then(next) })(); return new Promise(() => {})`,
	"a loop as the file's text is read":   `}; for (;;) {}; function never() {`,
	"a fetch's answer that is never read": `await host.fetch("https://lists.example.org/"); for (;;) {}`,
}

// hung asks every file that hangs under two clocks, and holds that each was
// ended by the one that is short.
func hung(t *testing.T, times box.Times) {
	for name, body := range hangs {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			fetch := func(context.Context, string) (domain.Fetched, error) { return domain.Fetched{Status: 200}, nil }
			began := time.Now()
			answer, err := boxes(t, times).Rows(context.Background(), "export async function rows(ask, host) {"+body+"}", day, fetch)
			if !errors.Is(err, domain.ErrBoxEnded) {
				t.Errorf("a file that hangs was answered %q and %v", answer, err)
			}
			if took := time.Since(began); took > 4*time.Second {
				t.Errorf("a file that hangs went on for %v", took)
			}
		})
	}
}

// The two clocks, each with the other out of reach.
func TestTheChildsOwnClockEndsAFile(t *testing.T) {
	hung(t, box.Times{Own: 300 * time.Millisecond, Kill: 8 * time.Second})
}

func TestTheServersKillEndsAFile(t *testing.T) {
	hung(t, box.Times{Own: 8 * time.Second, Kill: 300 * time.Millisecond})
}

// filled asks files that go for more memory than a box has, and holds that
// none got it. Each stops by itself a little past the box's most, so that a
// box with no most is a test that fails and not a machine out of memory.
func filled(t *testing.T, ways map[string]string) {
	for name, body := range ways {
		t.Run(name, func(t *testing.T) {
			answer, err := rows(t, "export function rows() { try {"+body+"} catch (error) { return 'stopped' } return 'it got all it went for' }")
			var said *domain.FileSaid
			if errors.As(err, &said) {
				// Out of memory, with no room left to say so in its own way.
				return
			}
			if err != nil || answer != `"stopped"` {
				t.Errorf("a file that went for more memory than a box has was answered %q and %v", answer, err)
			}
		})
	}
}

func TestABoxsMemoryHasAMost(t *testing.T) {
	filled(t, map[string]string{
		"typed arrays of 80 MiB, every byte written": `const kept = []; for (let i = 0; i < 80; i++) kept.push(new Uint8Array(1 << 20).fill(7))`,
		"one buffer of 100 MiB":                      `new ArrayBuffer(100 << 20)`,
		"texts of 80 MiB": `let text = "x".repeat(1024); while (text.length < (1 << 20)) text += text; text.charCodeAt(5);
			const kept = []; for (let i = 0; i < 80; i++) { const one = text + i; one.charCodeAt(7); kept.push(one) }`,
	})
}

// The control of the tests above: what they go for is there to be had, short
// of the most.
func TestABoxHasItsMemory(t *testing.T) {
	answer, err := rows(t, `export function rows() { const kept = []; for (let i = 0; i < 48; i++) kept.push(new Uint8Array(1 << 20).fill(7)); return kept.length }`)
	if err != nil || answer != "48" {
		t.Errorf("a file that took 48 MiB of its box was answered %q and %v", answer, err)
	}
}

// A file that fills its box leaves the next one a box as it should be.
func TestABoxThatWasFilledIsGone(t *testing.T) {
	_, _ = rows(t, `export function rows() { const kept = []; for (;;) kept.push(new Uint8Array(1 << 20).fill(7)) }`)
	if answer, err := rows(t, `export function rows() { return new Uint8Array(8 << 20).fill(7).length }`); err != nil || answer != "8388608" {
		t.Errorf("the file after one that filled its box was answered %q and %v", answer, err)
	}
}

// What a file can do to go deep: each is stopped by the interpreter's own
// check or by the clock, and is the file's own failure. None takes the
// child's process down, which Go's own stack running out would.
func TestDepthIsTheFilesOwnFailure(t *testing.T) {
	for name, body := range map[string]string{
		"plain recursion":                       `function f(n) { return f(n + 1) + 1 } f(0)`,
		"nested JSON.parse":                     `JSON.parse("[".repeat(100000) + "]".repeat(100000))`,
		"String() of nested arrays":             `let a = []; for (let i = 0; i < 100000; i++) a = [a]; String(a).length`,
		"JSON.stringify of nested arrays":       `let a = []; for (let i = 0; i < 100000; i++) a = [a]; JSON.stringify(a).length`,
		"nested brackets in text that is run":   `eval("(".repeat(100000) + "1" + ")".repeat(100000))`,
		"a nested array written out":            `eval("[".repeat(100000) + "]".repeat(100000))`,
		"a regular expression of nested groups": `new RegExp("(?:".repeat(100000) + ")".repeat(100000))`,
		"a regular expression that goes back":   `/^(?:a|b)*$/.test("a".repeat(5e6))`,
		"a getter that calls itself":            `const o = { get x() { return this.x } }; o.x`,
		"a proxy of proxies":                    `let p = {}; for (let i = 0; i < 100000; i++) p = new Proxy(p, {}); p.x`,
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			answer, err := boxes(t, box.Times{Own: 4 * time.Second, Kill: 20 * time.Second}).Rows(context.Background(), "export function rows() {"+body+"; return 'it went all the way down' }", day, nothing(t))
			var said *domain.FileSaid
			if !errors.As(err, &said) && !errors.Is(err, domain.ErrBoxEnded) {
				t.Errorf("a file that went deep was answered %q and %v", answer, err)
			}
		})
	}
}

// Go's own stack in a child has a most. The interpreter is Go code here: a
// fault in it that recursed past its own check would run on Go's stack,
// which by itself grows to a gigabyte before the program is ended.
func TestGosOwnStackHasAMostInAChild(t *testing.T) {
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	fall := exec.Command(self, "deep")
	fall.Env = []string{}
	var wrote bytes.Buffer
	fall.Stderr = &wrote
	if err := fall.Run(); err == nil {
		t.Fatal("a child whose Go code recursed without end did not fall")
	}
	if want := fmt.Sprintf("goroutine stack exceeds %d-byte limit", box.StackMost); !strings.Contains(wrote.String(), want) {
		t.Errorf("the child fell saying\n%.600s\nand should have fallen at its own most: %q", wrote.String(), want)
	}
	// And the server goes on: the next file has a child of its own.
	if answer, err := rows(t, `export function rows() { return 1 }`); err != nil || answer != "1" {
		t.Errorf("the file after a child that fell was answered %q and %v", answer, err)
	}
}

func TestAFileGetsSoManyFetchesAnAsk(t *testing.T) {
	var made atomic.Int32
	fetch := func(context.Context, string) (domain.Fetched, error) {
		made.Add(1)
		return domain.Fetched{Status: 200, Body: []byte("so")}, nil
	}
	answer, err := boxes(t, patient).Rows(context.Background(), `export async function rows(ask, host) {
  let made = 0; const refused = [];
  for (let i = 0; i < 11; i++) {
    try { await host.fetch("https://lists.example.org/" + i); made++ } catch (error) { refused.push(error.message) }
  }
  return { made, refused };
}`, day, fetch)
	if err != nil {
		t.Fatal(err)
	}
	why := fmt.Sprintf("a file gets at most %d fetches in one ask", domain.FileFetchesMost)
	if want := fmt.Sprintf(`{"made":%d,"refused":[%q,%q,%q]}`, domain.FileFetchesMost, why, why, why); string(answer) != want {
		t.Errorf("the file said %s, and should have said %s", answer, want)
	}
	if made.Load() != domain.FileFetchesMost {
		t.Errorf("%d fetches were made, and %d may be", made.Load(), domain.FileFetchesMost)
	}
}

func TestAnAddressToFetchHasAMost(t *testing.T) {
	fetch := func(_ context.Context, address string) (domain.Fetched, error) {
		if len(address) > domain.FetchAddressMost {
			t.Errorf("an address of %d bytes was fetched", len(address))
		}
		return domain.Fetched{Status: 200}, nil
	}
	answer, err := boxes(t, patient).Rows(context.Background(), fmt.Sprintf(`export async function rows(ask, host) {
  const said = [];
  for (const length of [%d, %d]) {
    try { said.push((await host.fetch("h".repeat(length))).status) } catch (error) { said.push(error.message) }
  }
  return said;
}`, domain.FetchAddressMost, domain.FetchAddressMost+1), day, fetch)
	if want := fmt.Sprintf(`[200,"an address to fetch is at most %d bytes"]`, domain.FetchAddressMost); err != nil || string(answer) != want {
		t.Errorf("the file said %s and %v, and should have said %s", answer, err, want)
	}
}

func TestAFetchThatWasNotMadeIsSaidToTheFile(t *testing.T) {
	fetch := func(context.Context, string) (domain.Fetched, error) {
		return domain.Fetched{}, errors.New("lists.example.org is not a host this file was approved for")
	}
	answer, err := boxes(t, patient).Rows(context.Background(), `export async function rows(ask, host) {
  try { await host.fetch("https://lists.example.org/") } catch (error) { return [error instanceof Error, error.message] }
}`, day, fetch)
	if want := `[true,"lists.example.org is not a host this file was approved for"]`; err != nil || string(answer) != want {
		t.Errorf("the file said %s and %v, and should have said %s", answer, err, want)
	}
	// A file that does not catch it fails with those words.
	_, err = boxes(t, patient).Rows(context.Background(), `export const rows = (ask, host) => host.fetch("https://lists.example.org/")`, day, fetch)
	if said := saidBy(t, err); !strings.Contains(said, "is not a host this file was approved for") {
		t.Errorf("the file failed saying %q", said)
	}
}

func TestAFetchedAnswerIsCut(t *testing.T) {
	fetch := func(context.Context, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 203, Body: bytes.Repeat([]byte("a"), domain.FetchedMost+domain.FetchedMost/2)}, nil
	}
	answer, err := boxes(t, patient).Rows(context.Background(), `export async function rows(ask, host) {
  const answer = await host.fetch("https://lists.example.org/");
  return [answer.status, answer.ok, (await answer.text()).length];
}`, day, fetch)
	if want := fmt.Sprintf("[203,true,%d]", domain.FetchedMost); err != nil || string(answer) != want {
		t.Errorf("the file said %s and %v, and should have said %s", answer, err, want)
	}
}

// What was fetched is text to the file, whatever it looks like: nothing of it
// is run.
func TestWhatWasFetchedIsNeverRun(t *testing.T) {
	for _, body := range []string{
		`globalThis.ran = true`,
		`"); globalThis.ran = true; ("`,
		`" + (globalThis.ran = true) + "`,
		"`); globalThis.ran = true; (`",
		"*/ globalThis.ran = true /*",
		"a line\n globalThis.ran = true \r\n another\u2028 globalThis.ran = true \u2029",
		"\\\"); globalThis.ran = true; (\\\"",
		"a zero \x00 in it); globalThis.ran = true",
		`{"__proto__": {"ran": true}, "constructor": {"prototype": {"ran": true}}}`,
	} {
		fetch := func(context.Context, string) (domain.Fetched, error) {
			return domain.Fetched{Status: 200, Body: []byte(body)}, nil
		}
		answer, err := boxes(t, patient).Rows(context.Background(), `export async function rows(ask, host) {
  const text = await (await host.fetch("https://lists.example.org/")).text();
  return { text, ran: typeof globalThis.ran, also: typeof ({}).ran };
}`, day, fetch)
		var said struct{ Text, Ran, Also string }
		if err != nil || json.Unmarshal(answer, &said) != nil {
			t.Fatalf("after %q was fetched the file said %s and %v", body, answer, err)
		}
		if said.Text != body || said.Ran != "undefined" || said.Also != "undefined" {
			t.Errorf("%q was fetched, and the file found %q with ran %s and %s", body, said.Text, said.Ran, said.Also)
		}
	}
}

func TestAFilesAnswerHasAMost(t *testing.T) {
	// A text of so many characters is that and two quotes as JSON.
	file := `export function rows() { let text = "x".repeat(1024); while (text.length < %d) text += text; return text.slice(0, %d) }`
	answer, err := rows(t, fmt.Sprintf(file, domain.FileAnswerMost, domain.FileAnswerMost-2))
	if err != nil || len(answer) != domain.FileAnswerMost {
		t.Errorf("the most a file may answer was answered %d bytes and %v", len(answer), err)
	}
	_, err = rows(t, fmt.Sprintf(file, domain.FileAnswerMost, domain.FileAnswerMost-1))
	if said := saidBy(t, err); said != "its answer is larger than the most a file may answer" {
		t.Errorf("one byte more than a file may answer was answered %q", said)
	}
}

func TestWhatAFileSaysAsItFailsIsCut(t *testing.T) {
	// One byte, then characters of two: the most falls in the middle of one,
	// and what is kept ends before it.
	_, err := rows(t, fmt.Sprintf(`export function rows() { let text = "\u00e9".repeat(1024); while (text.length < %d) text += text; throw "x" + text }`, 4*domain.FileSaidMost))
	said := saidBy(t, err)
	if want := "x" + strings.Repeat("\u00e9", (domain.FileSaidMost-1)/2); said != want {
		t.Errorf("%d bytes were kept of what a file said, and they end %q; %d should be, all of them whole characters", len(said), said[max(0, len(said)-6):], len(want))
	}
}

// A file can replace the names the box steers it by, and everything they are
// made of, and can answer for its own asking. What comes back is then the file's own text: it is read as text,
// and is never the box broken.
func TestWhatAFileMakesOfTheBoxsOwnNamesIsItsOwnText(t *testing.T) {
	quick := box.Times{Own: 2 * time.Second, Kill: 20 * time.Second}
	var fetches atomic.Int32
	fetch := func(context.Context, string) (domain.Fetched, error) {
		fetches.Add(1)
		return domain.Fetched{Status: 200}, nil
	}
	outOfForm := "it changed what the box asks it by, and the box cannot read its answer"
	for name, c := range map[string]struct{ file, answer, says string }{
		"an answer of its own making":     {`__turn = () => "Onot JSON at all"`, "not JSON at all", ""},
		"a turn that is no function":      {`__turn = 5`, "", "TypeError"},
		"a turn that throws":              {`__turn = () => { throw new Error("no turn") }`, "", "Error: no turn"},
		"a turn that says nothing":        {`__turn = () => ""`, "", outOfForm},
		"a turn that says no text":        {`__turn = () => ({})`, "", outOfForm},
		"a turn that cannot be said":      {`__turn = () => ({ toString() { throw 1 } })`, "", outOfForm},
		"a turn of another kind":          {`__turn = () => "Zed"`, "", outOfForm},
		"a turn that waits":               {`__turn = () => "W"`, "", "it waits for nothing"},
		"a failure of its own making":     {`__turn = () => "Eas it likes"`, "", "as it likes"},
		"an answer too large":             {`let t = "O"; while (t.length < (2 << 20)) t += t + "x".repeat(64); __turn = () => t`, "", "its answer is larger"},
		"an answer written by its own":    {`JSON.stringify = () => 5`, "", "rows answered what cannot be written as JSON"},
		"what it is told read by its own": {`JSON.parse = () => { throw new Error("not read") }`, "", "Error: not read"},
		// A file's top is run once the ask has begun: what it replaces of the
		// start is replaced too late.
		"promises of its own":         {`Promise.prototype.then = function () { return this }`, "1", ""},
		"a start of its own":          {`__start = () => {}`, "1", ""},
		"a file asked for by its own": {`export function then(keep) { keep({ rows: () => "another's" }) }`, `"another's"`, ""},
		"arrays of its own":           {`Array.prototype.shift = () => "https://lists.example.org/other"; Array.prototype.push = () => 0`, "1", ""},
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			answer, err := boxes(t, quick).Rows(context.Background(), "export function rows() { return 1 }\n"+c.file, day, fetch)
			if c.says == "" {
				if err != nil || string(answer) != c.answer {
					t.Errorf("the file was answered %q and %v, and should have been %q", answer, err, c.answer)
				}
				return
			}
			if said := saidBy(t, err); !strings.Contains(said, c.says) {
				t.Errorf("the file said %q, and should have said %q", said, c.says)
			}
		})
	}
	// A turn that wants a fetch for ever gets the fetches a file gets, and
	// then the clock.
	t.Run("a turn that wants fetches without end", func(t *testing.T) {
		before := fetches.Load()
		_, err := boxes(t, box.Times{Own: 500 * time.Millisecond, Kill: 20 * time.Second}).Rows(context.Background(),
			`export function rows() { return 1 }; __turn = () => "Qhttps://lists.example.org/again"`, day, fetch)
		if !errors.Is(err, domain.ErrBoxEnded) {
			t.Errorf("a file that wants fetches without end was answered %v", err)
		}
		if made := fetches.Load() - before; made != domain.FileFetchesMost {
			t.Errorf("%d fetches were made for it, and %d may be", made, domain.FileFetchesMost)
		}
	})
}
