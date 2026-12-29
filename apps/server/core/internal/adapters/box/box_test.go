package box_test

import (
	"context"
	"errors"
	"fmt"
	"os"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/domain"
)

// The tests' child is the tests' own program started again: with the box's
// word it is a child as the server's program is one, and with a stand-in's
// word it is a child that does what a child must not (standins_test.go).
func TestMain(m *testing.M) {
	if len(os.Args) > 1 {
		if os.Args[1] == box.Word {
			if box.Child(os.Stdin, os.Stdout) != nil {
				os.Exit(1)
			}
			return
		}
		if standIn, ok := standIns[os.Args[1]]; ok {
			standIn()
			return
		}
	}
	os.Exit(m.Run())
}

// The clocks of a test: long enough for a child under the race detector,
// short enough that a file that hangs is not waited for.
var patient = box.Times{Own: 20 * time.Second, Kill: 25 * time.Second}

// boxes are the boxes of the tests' own program.
func boxes(t *testing.T, times box.Times) *box.Boxes {
	t.Helper()
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	return box.New(self, times)
}

var day = time.Date(2031, 5, 17, 23, 59, 0, 0, time.FixedZone("west", -7*3600))

// nothing is the fetch of a test whose file fetches nothing.
func nothing(t *testing.T) domain.Fetch {
	return func(_ context.Context, address string) (domain.Fetched, error) {
		t.Errorf("the file was fetched %q for, and should have asked for nothing", address)
		return domain.Fetched{}, errors.New("not in this test")
	}
}

// rows asks a file with nothing to fetch and gives its answer as text.
func rows(t *testing.T, file string) (string, error) {
	t.Helper()
	answer, err := boxes(t, patient).Rows(context.Background(), file, day, nothing(t))
	return string(answer), err
}

// saidBy is what a file said as it failed, where it failed so.
func saidBy(t *testing.T, err error) string {
	t.Helper()
	var said *domain.FileSaid
	if !errors.As(err, &said) {
		t.Fatalf("the file should have failed in words of its own, and the box said: %v", err)
	}
	return said.Text
}

const winners = `// ==ecran-plugin==
// {
//   "name": "winners",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["lists.example.org"]
// }
// ==/ecran-plugin==
export async function rows(ask, host) {
  const answer = await host.fetch("https://lists.example.org/films?year=" + ask.date.slice(0, 4));
  if (!answer.ok) throw new Error("the list answered " + answer.status);
  const titles = [];
  for (const film of await answer.json()) {
    if (/\b(winner|jury)\b/i.test(film.note)) titles.push({ kind: "movie", ids: { imdb: film.imdb }, name: film.name, year: film.year });
  }
  return { rows: [{ id: "winners", name: "Festival winners", titles }] };
}
`

func TestAFileIsAskedForItsRows(t *testing.T) {
	var asked []string
	fetch := func(_ context.Context, address string) (domain.Fetched, error) {
		asked = append(asked, address)
		return domain.Fetched{Status: 200, Body: []byte(`[
			{"imdb":"tt0000001","name":"A film that won","year":1931,"note":"winner of the main prize"},
			{"imdb":"tt0000002","name":"A film that did not","year":1932,"note":"in competition"},
			{"imdb":"tt0000003","name":"The jury's film","year":1933,"note":"Jury prize"}]`)}, nil
	}
	answer, err := boxes(t, patient).Rows(context.Background(), winners, day, fetch)
	if err != nil {
		t.Fatal(err)
	}
	want := `{"rows":[{"id":"winners","name":"Festival winners","titles":[` +
		`{"kind":"movie","ids":{"imdb":"tt0000001"},"name":"A film that won","year":1931},` +
		`{"kind":"movie","ids":{"imdb":"tt0000003"},"name":"The jury's film","year":1933}]}]}`
	if string(answer) != want {
		t.Errorf("the file answered\n%s\nand should have answered\n%s", answer, want)
	}
	// The day is the server's, said as the world's: no zone of the home.
	if len(asked) != 1 || asked[0] != "https://lists.example.org/films?year=2031" {
		t.Errorf("the server was asked to fetch %q", asked)
	}
}

// A file is a module, in each way the language has of exporting a function
// by its name; what it does at its top is done before rows is asked.
func TestAFileIsAModuleThatExportsRows(t *testing.T) {
	for name, c := range map[string]struct{ file, answer string }{
		"a function exported where it is written": {"export async function rows(ask) { return ask.date }", `"2031-05-18"`},
		"a name exported with its value":          {"export const rows = async (ask) => ask.date;", `"2031-05-18"`},
		"names exported at the end":               {"const year = (day) => day.slice(0, 4);\nfunction rows(ask) { return year(ask.date) }\nexport { rows };", `"2031"`},
		"something waited for at its top":         {"const before = await Promise.resolve(2);\nexport function rows() { return before + 1 }", "3"},
		"itself, asked for by its name":           {"export const one = 1;\nexport async function rows() { return Object.keys(await import('file')) }", `["one","rows"]`},
		"a name it leaves is nobody else's":       {"var left = 1;\nexport function rows() { return [typeof globalThis.left, typeof globalThis.rows, (function () { return this === undefined })()] }", `["undefined","undefined",true]`},
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			if answer, err := rows(t, c.file); err != nil || answer != c.answer {
				t.Errorf("the file answered %q and %v, and should have answered %s", answer, err, c.answer)
			}
		})
	}
}

func TestAFileIsToldTheDayAndNothingElse(t *testing.T) {
	answer, err := rows(t, `export function rows(ask, host) { return { ask, told: arguments.length, host: Object.keys(host), frozen: Object.isFrozen(host) } }`)
	if err != nil {
		t.Fatal(err)
	}
	if want := `{"ask":{"date":"2031-05-18"},"told":2,"host":["fetch"],"frozen":true}`; answer != want {
		t.Errorf("the file was told %s, and should have been told %s", answer, want)
	}
}

func TestAFileFindsTheLanguageAndNothingOfASystem(t *testing.T) {
	answer, err := rows(t, `export async function rows() {
  const there = [];
  for (const name of ["fetch", "require", "process", "std", "os", "console", "print", "setTimeout", "setInterval", "WebAssembly", "Atomics", "XMLHttpRequest", "scriptArgs", "navigator"]) {
    if (typeof globalThis[name] !== "undefined") there.push(name);
  }
  const loaded = [];
  for (const module of ["os", "std", "qjs:os", "qjs:std", "box", "/etc/hosts", "./file.js", "https://lists.example.org/code.js"]) {
    try { await import(module); loaded.push(module); } catch (error) {}
  }
  return { there, loaded };
}`)
	if err != nil {
		t.Fatal(err)
	}
	if want := `{"there":[],"loaded":[]}`; answer != want {
		t.Errorf("the file found %s around it, and should have found %s", answer, want)
	}
}

func TestWhatAFileSaysAsItFailsIsSaid(t *testing.T) {
	for name, c := range map[string]struct{ file, says string }{
		"text that is no JavaScript, with its line": {"export function rows() {\n  return {\n}", "SyntaxError"},
		"an error it throws, with where":            {"export function rows() {\n  throw new RangeError('no list today');\n}", "RangeError: no list today\n    at rows (file:2:"},
		"a promise it breaks":                       {"export const rows = async () => { await null; throw new Error('later') }", "Error: later"},
		"an error as its text is read":              {"throw new Error('at once')", "Error: at once"},
		"no function named rows":                    {"export const row = () => ({})", "the file exports no function named rows"},
		"a script's way, with nothing exported":     {"async function rows() {\n  return 1;\n}", "the file exports no function named rows: it is a module"},
		"a function exported by no name":            {"export default async function rows() { return 1 }", "the file exports no function named rows"},
		"rows exported, and no function":            {"export const rows = { rows: [] }", "the file exports no function named rows"},
		"an import written at its head":             {"import fs from 'fs';\nexport function rows() { return 1 }", "could not load module"},
		"an error at its top, with where":           {"const a = 1;\n\nthrow new RangeError('at the top');\nexport function rows() { return a }", "RangeError: at the top\n    at <anonymous> (file:3:"},
		"a fetch at its top, where there is none":   {"const got = await host.fetch('https://lists.example.org/');\nexport function rows() { return got }", "ReferenceError"},
		"a module that answers for its own asking":  {"export function then() {}\nexport function rows() { return 1 }", "it waits for nothing and has not answered"},
		"what a module may not write":               {"export function rows() { with (Math) { return PI } }", "SyntaxError"},
		"a promise nothing keeps":                   {"export function rows() { return new Promise(() => {}) }", "it waits for nothing and has not answered"},
		"an answer that is no JSON":                 {"export function rows() { return undefined }", "rows answered what cannot be written as JSON"},
		"an answer that cannot be written":          {"export function rows() { const a = {}; a.a = a; return a }", "TypeError"},
		"something thrown that is no error":         {"export function rows() { throw { toString() { throw 1 } } }", "it threw something that cannot be said as text"},
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			_, err := rows(t, c.file)
			if said := saidBy(t, err); !strings.Contains(said, c.says) {
				t.Errorf("the file said %q, and should have said %q", said, c.says)
			}
		})
	}
}

// What the file said is not in the error's own text: an error is logged by
// whoever meets it, and the file's words are not for a log.
func TestWhatAFileSaysIsNotInTheErrorsText(t *testing.T) {
	_, err := rows(t, `export function rows() { throw new Error("a line\nthat forges another") }`)
	if said := saidBy(t, err); !strings.Contains(said, "forges") {
		t.Fatalf("the file said %q", said)
	}
	if strings.Contains(err.Error(), "forges") || strings.Contains(fmt.Sprint(err), "\n") {
		t.Errorf("the error itself says the file's words: %q", err)
	}
}

func TestNothingOfOneAskIsThereAtTheNext(t *testing.T) {
	file := `globalThis.asked = (globalThis.asked || 0) + 1; export function rows() { return globalThis.asked }`
	for range 3 {
		if answer, err := rows(t, file); err != nil || answer != "1" {
			t.Fatalf("a file asked again answered %q, %v: it should find a box nobody was in", answer, err)
		}
	}
}

func TestAFileTooLargeIsHandedToNoBox(t *testing.T) {
	// The program named is no program: a child started would be an error
	// of another kind.
	none := box.New("/no/such/program", patient)
	_, err := none.Rows(context.Background(), strings.Repeat(" ", box.FrameMost+1), day, nothing(t))
	if !errors.Is(err, domain.ErrFileTooLarge) {
		t.Errorf("a file larger than a frame was answered %v", err)
	}
	// What Go says of a program that did not start names where the program
	// is: the error is the domain's own, and nothing of Go's is in it.
	if _, err := none.Rows(context.Background(), "1", day, nothing(t)); err != domain.ErrBoxFell {
		t.Errorf("a program that cannot be started was answered %v", err)
	}
}

func TestFourBoxesAtOnce(t *testing.T) {
	var now, most atomic.Int32
	fetch := func(context.Context, string) (domain.Fetched, error) {
		n := now.Add(1)
		for {
			seen := most.Load()
			if n <= seen || most.CompareAndSwap(seen, n) {
				break
			}
		}
		time.Sleep(300 * time.Millisecond)
		now.Add(-1)
		return domain.Fetched{Status: 204}, nil
	}
	all := boxes(t, patient)
	var asks sync.WaitGroup
	for range 3 * domain.BoxesAtOnce {
		asks.Go(func() {
			answer, err := all.Rows(context.Background(), `export async function rows(ask, host) { return (await host.fetch("https://lists.example.org/")).status }`, day, fetch)
			if err != nil || string(answer) != "204" {
				t.Errorf("a file among many answered %q, %v", answer, err)
			}
		})
	}
	asks.Wait()
	if most.Load() != domain.BoxesAtOnce {
		t.Errorf("%d boxes were there at once, and %d may be", most.Load(), domain.BoxesAtOnce)
	}
}

func TestAFileThatWaitsItsTurnLeavesWithWhoeverAsked(t *testing.T) {
	held := make(chan struct{})
	holding := make(chan struct{}, domain.BoxesAtOnce)
	fetch := func(ctx context.Context, _ string) (domain.Fetched, error) {
		holding <- struct{}{}
		<-held
		return domain.Fetched{Status: 200}, nil
	}
	all := boxes(t, patient)
	file := `export async function rows(ask, host) { await host.fetch("https://lists.example.org/"); return 1 }`
	var asks sync.WaitGroup
	for range domain.BoxesAtOnce {
		asks.Go(func() { _, _ = all.Rows(context.Background(), file, day, fetch) })
	}
	for range domain.BoxesAtOnce {
		<-holding
	}
	leaving, leave := context.WithTimeout(context.Background(), 100*time.Millisecond)
	defer leave()
	if _, err := all.Rows(leaving, file, day, nothing(t)); !errors.Is(err, context.DeadlineExceeded) {
		t.Errorf("a file with no place, whose asker left, was answered %v", err)
	}
	close(held)
	asks.Wait()
}

func TestWhoeverAskedLeavingEndsTheChild(t *testing.T) {
	leaving, leave := context.WithCancel(context.Background())
	began := time.Now()
	fetch := func(ctx context.Context, _ string) (domain.Fetched, error) {
		leave()
		<-ctx.Done()
		return domain.Fetched{}, ctx.Err()
	}
	_, err := boxes(t, patient).Rows(leaving, `export async function rows(ask, host) { await host.fetch("https://lists.example.org/"); return 1 }`, day, fetch)
	if !errors.Is(err, context.Canceled) {
		t.Errorf("an ask whose asker left was answered %v", err)
	}
	if took := time.Since(began); took > 10*time.Second {
		t.Errorf("the ask went on for %v after its asker left", took)
	}
}
