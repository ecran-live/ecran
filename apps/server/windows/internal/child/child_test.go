package child

import (
	"fmt"
	"os"
	"os/signal"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server-windows/internal/piece"
)

// The stand-in for the server is this test's own program, started again with
// a word in its environment: what it then does is one of a server's ways.
const standsIn = "ECRAN_TEST_STANDS_IN"

func TestMain(m *testing.M) {
	switch os.Getenv(standsIn) {
	case "":
		os.Exit(m.Run())
	case "listens":
		asked := make(chan os.Signal, 1)
		signal.Notify(asked, os.Interrupt)
		fmt.Println("2026/01/31 12:00:00 ecran-server 0.1.0 listens on [::]:32726")
		fmt.Println("told: " + strings.Join(names(), " "))
		select {
		case <-asked:
			fmt.Println("asked to end")
			os.Exit(0)
		case <-time.After(90 * time.Second):
			os.Exit(7)
		}
	case "refuses":
		fmt.Fprintln(os.Stderr, "ecran-server: another server is using the records' folder")
		os.Exit(1)
	case "deaf":
		signal.Ignore(os.Interrupt)
		fmt.Println("2026/01/31 12:00:00 ecran-server 0.1.0 listens on [::]:32726")
		time.Sleep(90 * time.Second)
	}
	os.Exit(9)
}

// names are the variables the stand-in was started with, its own word aside.
func names() []string {
	var all []string
	for _, v := range os.Environ() {
		name := strings.SplitN(v, "=", 2)[0]
		// Windows keeps a variable of its own for each drive, Go gives a
		// child the system's root there, and Windows itself names the
		// processor to a program on some: none of them is the app's word.
		if name != standsIn && name != "" && !strings.EqualFold(name, "SYSTEMROOT") && !strings.EqualFold(name, "PROCESSOR_ARCHITECTURE") {
			all = append(all, name)
		}
	}
	return all
}

type heard struct {
	mu    sync.Mutex
	lines []piece.Line
	over  chan bool
}

func started(t *testing.T, way string, patience time.Duration) (*Server, *heard) {
	t.Helper()
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	h := &heard{over: make(chan bool, 1)}
	server := New(self, []string{standsIn + "=" + way, "ECRAN_DATA_DIR=records"}, patience)
	server.Heard = func(line piece.Line) {
		h.mu.Lock()
		h.lines = append(h.lines, line)
		h.mu.Unlock()
	}
	server.Over = func(stopped bool) { h.over <- stopped }
	if err := server.Start(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(server.Stop)
	return server, h
}

func (h *heard) wait(t *testing.T, kind piece.Kind) {
	t.Helper()
	for until := time.Now().Add(20 * time.Second); time.Now().Before(until); time.Sleep(10 * time.Millisecond) {
		h.mu.Lock()
		for _, line := range h.lines {
			if line.Said.Kind == kind {
				h.mu.Unlock()
				return
			}
		}
		h.mu.Unlock()
	}
	t.Fatalf("the server did not say it within its time; heard: %+v", h.lines)
}

func (h *heard) written() string {
	h.mu.Lock()
	defer h.mu.Unlock()
	var all []string
	for _, line := range h.lines {
		all = append(all, line.Written)
	}
	return strings.Join(all, "\n")
}

func TestTheServerIsHeardAndEndsWhenItIsAsked(t *testing.T) {
	server, h := started(t, "listens", Patience)
	h.wait(t, piece.Listens)
	if !server.Runs() {
		t.Fatal("a server that listens is said not to run")
	}
	began := time.Now()
	server.Stop()
	if took := time.Since(began); took > Patience/2 {
		t.Fatalf("a server that ends when asked took %v: it was ended by force, or not asked", took)
	}
	select {
	case stopped := <-h.over:
		if !stopped {
			t.Fatal("a server the app stopped is said to have ended by itself")
		}
	case <-time.After(5 * time.Second):
		t.Fatal("that the server is over was not said")
	}
	// It ended because it was asked, and said so before it went: nothing
	// it wrote was lost.
	if !strings.Contains(h.written(), "asked to end") {
		t.Fatalf("heard:\n%s", h.written())
	}
	if server.Runs() {
		t.Fatal("a server that is over is said to run")
	}
}

func TestTheServerIsToldWhatItIsGivenAndNothingOfTheApps(t *testing.T) {
	t.Setenv("ECRAN_NAME", "a name the app itself was started with")
	t.Setenv("ECRAN_LISTEN", "0.0.0.0:1")
	_, h := started(t, "listens", Patience)
	h.wait(t, piece.Listens)
	for until := time.Now().Add(10 * time.Second); !strings.Contains(h.written(), "told: ") && time.Now().Before(until); {
		time.Sleep(10 * time.Millisecond)
	}
	var told string
	for _, line := range strings.Split(h.written(), "\n") {
		if rest, ok := strings.CutPrefix(line, "told: "); ok {
			told = rest
		}
	}
	if told != "ECRAN_DATA_DIR" {
		t.Fatalf("the server was told: %q", told)
	}
}

func TestWhyAServerDidNotStartIsHeardBeforeItIsOver(t *testing.T) {
	_, h := started(t, "refuses", Patience)
	select {
	case stopped := <-h.over:
		if stopped {
			t.Fatal("a server that ended by itself is said to have been stopped")
		}
	case <-time.After(20 * time.Second):
		t.Fatal("that the server is over was not said")
	}
	// Over is said after the last line: the reason is there by then.
	h.mu.Lock()
	defer h.mu.Unlock()
	if len(h.lines) != 1 || h.lines[0].Said != (piece.Said{Kind: piece.Refused, Text: "another server is using the records' folder"}) {
		t.Fatalf("heard when it was over: %+v", h.lines)
	}
}

func TestAServerThatDoesNotEndIsEnded(t *testing.T) {
	server, h := started(t, "deaf", 300*time.Millisecond)
	h.wait(t, piece.Listens)
	began := time.Now()
	server.Stop()
	if took := time.Since(began); took > 20*time.Second {
		t.Fatalf("it took %v", took)
	}
	select {
	case <-h.over:
	case <-time.After(5 * time.Second):
		t.Fatal("a server that would not end is still there")
	}
	if server.Runs() {
		t.Fatal("it is said to run")
	}
}

func TestAServerIsStartedOnceAndAgainAfterItIsOver(t *testing.T) {
	server, h := started(t, "listens", Patience)
	h.wait(t, piece.Listens)
	if err := server.Start(); err != nil {
		t.Fatal(err)
	}
	// A second one, were it started, has said that it listens by now.
	time.Sleep(time.Second)
	server.Stop()
	<-h.over
	h.mu.Lock()
	listens := 0
	for _, line := range h.lines {
		if line.Said.Kind == piece.Listens {
			listens++
		}
	}
	h.lines = nil
	h.mu.Unlock()
	if listens != 1 {
		t.Fatalf("started while it ran, the server was started %d times", listens)
	}
	if err := server.Start(); err != nil {
		t.Fatal(err)
	}
	h.wait(t, piece.Listens)
	server.Stop()
	if stopped := <-h.over; !stopped {
		t.Fatal("the second server is said to have ended by itself")
	}
	// A program that is not there is an error, and no server.
	gone := New(os.DevNull+"-no-such-program", nil, Patience)
	if err := gone.Start(); err == nil || gone.Runs() {
		t.Fatal("a server that is not there was started")
	}
	gone.Stop()
}
