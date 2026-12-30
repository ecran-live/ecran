package main

import (
	"bytes"
	"context"
	"errors"
	"io"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/records"
)

func env(values map[string]string) func(string) string {
	return func(name string) string { return values[name] }
}

// safe is a writer the server and the test may use at once.
type safe struct {
	mu  sync.Mutex
	buf bytes.Buffer
}

func (s *safe) Write(p []byte) (int, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.buf.Write(p)
}

func (s *safe) String() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.buf.String()
}

// started runs the server until the test ends, and gives its address and
// what it wrote.
func started(t *testing.T, dir string) (string, *safe) {
	t.Helper()
	return startedWith(t, map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0"})
}

// startedWith is the server told these variables.
func startedWith(t *testing.T, values map[string]string) (string, *safe) {
	t.Helper()
	ctx, stop := context.WithCancel(context.Background())
	out := &safe{}
	address := make(chan net.Addr, 1)
	ended := make(chan error, 1)
	go func() {
		ended <- run(ctx, env(values), out, func(a net.Addr) { address <- a })
	}()
	t.Cleanup(func() {
		stop()
		select {
		case err := <-ended:
			if err != nil && !errors.Is(err, http.ErrServerClosed) {
				t.Errorf("the server ended with: %v", err)
			}
		case <-time.After(10 * time.Second):
			t.Error("the server did not end")
		}
	})
	select {
	case a := <-address:
		return a.String(), out
	case err := <-ended:
		t.Fatalf("the server did not start: %v", err)
	case <-time.After(10 * time.Second):
		t.Fatal("the server did not start")
	}
	return "", nil
}

func TestTheServerIsToldWhereItsRecordsAre(t *testing.T) {
	err := run(context.Background(), env(nil), io.Discard, nil)
	if err == nil || !strings.Contains(err.Error(), "ECRAN_DATA_DIR") {
		t.Fatalf("%v", err)
	}
}

// T1: a server that cannot find the folder it keeps its records in refuses
// to start, and does not make the folder.
func TestTheServerRefusesToStartWithoutItsFolder(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "not-mounted")
	err := run(context.Background(), env(map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0"}), io.Discard, nil)
	if !errors.Is(err, records.ErrNoFolder) {
		t.Fatalf("%v", err)
	}
	if _, statErr := os.Stat(dir); !errors.Is(statErr, os.ErrNotExist) {
		t.Fatal("the folder was made")
	}
}

func TestTheServerRefusesToStartOnRecordsItCannotRead(t *testing.T) {
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "records.json"), []byte("{"), 0o600)
	err := run(context.Background(), env(map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0"}), io.Discard, nil)
	if !errors.Is(err, records.ErrUnreadable) {
		t.Fatalf("%v", err)
	}
}

func TestTheServerRefusesOriginsItCannotRead(t *testing.T) {
	err := run(context.Background(), env(map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_ORIGINS": "ecran.example.com"}), io.Discard, nil)
	if err == nil || !strings.Contains(err.Error(), "ECRAN_ORIGINS") {
		t.Fatalf("%v", err)
	}
}

// A name given with https:// is reached through a proxy, and the server takes
// nobody for that proxy that it was not told of: without one named it does
// not start.
func TestTheServerRefusesAnHTTPSNameWithoutItsProxy(t *testing.T) {
	with := func(values map[string]string) error {
		values["ECRAN_DATA_DIR"], values["ECRAN_LISTEN"] = t.TempDir(), "127.0.0.1:0"
		ctx, cancel := context.WithCancel(context.Background())
		cancel()
		return run(ctx, env(values), io.Discard, nil)
	}
	for name, values := range map[string]map[string]string{
		"an https name alone":    {"ECRAN_ORIGINS": "https://ecran.example.com"},
		"one among plain ones":   {"ECRAN_ORIGINS": "http://nas.example.net:32726,https://ecran.example.com"},
		"a proxy that is a name": {"ECRAN_ORIGINS": "https://ecran.example.com", "ECRAN_PROXY": "caddy"},
		"every address a proxy":  {"ECRAN_ORIGINS": "https://ecran.example.com", "ECRAN_PROXY": "0.0.0.0/0"},
	} {
		if err := with(values); err == nil || !strings.Contains(err.Error(), "ECRAN_PROXY") {
			t.Errorf("%s: %v", name, err)
		}
	}
	if err := with(map[string]string{"ECRAN_OWNER_FROM": "everywhere"}); err == nil || !strings.Contains(err.Error(), "ECRAN_OWNER_FROM") {
		t.Errorf("the owner's pages from a word that is not the one: %v", err)
	}
	// The pages in plain HTTP are let through by one word, and a server told
	// another does not start: it would otherwise run as its operator did
	// not mean it to.
	for _, word := range []string{"on", "off", "anywhere", "Home", "192.168.0.0/16"} {
		if err := with(map[string]string{"ECRAN_PLAIN_PAGES": word}); err == nil || !strings.Contains(err.Error(), "ECRAN_PLAIN_PAGES") {
			t.Errorf("the pages in plain HTTP by the word %q: %v", word, err)
		}
	}
	for name, values := range map[string]map[string]string{
		"nothing":                 {},
		"a plain name":            {"ECRAN_ORIGINS": "http://nas.example.net:32726"},
		"an https name, a proxy":  {"ECRAN_ORIGINS": "https://ecran.example.com", "ECRAN_PROXY": "127.0.0.1"},
		"a network, a tailnet":    {"ECRAN_ORIGINS": "https://ecran.example.com", "ECRAN_PROXY": "172.18.0.0/16, ::1", "ECRAN_OWNER_FROM": "100.64.0.0/10"},
		"the owner from anywhere": {"ECRAN_OWNER_FROM": "anywhere"},
		"the pages in plain HTTP": {"ECRAN_PLAIN_PAGES": "home"},
	} {
		if err := with(values); err != nil {
			t.Errorf("%s: %v", name, err)
		}
	}
}

// An empty folder is a first start: the word is written once, where whoever
// started the server reads it, and the page asks for it.
func TestAnEmptyFolderIsAFirstStart(t *testing.T) {
	address, out := started(t, t.TempDir())
	written := out.String()
	if !strings.Contains(written, "no owner yet") || strings.Count(written, "\n    ") != 1 {
		t.Fatalf("what the server wrote: %s", written)
	}
	answer, err := http.Get("http://" + address + "/")
	if err != nil {
		t.Fatal(err)
	}
	defer answer.Body.Close()
	page, _ := io.ReadAll(answer.Body)
	if !strings.Contains(string(page), "Make this server yours") {
		t.Fatalf("the page: %.200s", page)
	}
	// The word is nowhere in what the server answers.
	word := strings.TrimSpace(strings.Split(strings.SplitN(written, "\n    ", 2)[1], "\n")[0])
	if len(word) < 32 || strings.Contains(string(page), word) {
		t.Fatalf("the word %q", word)
	}
}

// The whole of it, with the real hash: the word from the log makes the
// owner, and the server started again on the same folder writes no word and
// takes the owner's password.
func TestFromTheWordToTheOwnerAndAStartAgain(t *testing.T) {
	dir := t.TempDir()
	ctx, stop := context.WithCancel(context.Background())
	out := &safe{}
	address := make(chan net.Addr, 1)
	ended := make(chan error, 1)
	go func() {
		ended <- run(ctx, env(map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0"}), out, func(a net.Addr) { address <- a })
	}()
	base := "http://" + (<-address).String()
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])

	post := func(base, path, form string) *http.Response {
		t.Helper()
		request, _ := http.NewRequest(http.MethodPost, base+path, strings.NewReader(form))
		request.Header.Set("Content-Type", "application/x-www-form-urlencoded")
		request.Header.Set("Origin", base)
		answer, err := http.DefaultTransport.RoundTrip(request)
		if err != nil {
			t.Fatal(err)
		}
		answer.Body.Close()
		return answer
	}
	const pass = "a+long+enough+password"
	if answer := post(base, "/claim", "word="+word+"&password="+pass+"&again="+pass); answer.StatusCode != http.StatusSeeOther {
		t.Fatalf("the claim: %d", answer.StatusCode)
	}
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !strings.Contains(string(kept), "$argon2id$v=19$m=19456,t=2,p=1$") || strings.Contains(string(kept), "enough") {
		t.Fatalf("the records: %s", kept)
	}
	stop()
	if err := <-ended; err != nil && !errors.Is(err, http.ErrServerClosed) {
		t.Fatalf("the server ended with: %v", err)
	}

	again, out2 := started(t, dir)
	if strings.Contains(out2.String(), "no owner yet") {
		t.Fatalf("a server with an owner wrote a word: %s", out2.String())
	}
	if answer := post("http://"+again, "/claim", "word="+word+"&password="+pass+"&again="+pass); answer.StatusCode != http.StatusConflict {
		t.Fatalf("the old word on the server started again: %d", answer.StatusCode)
	}
	if answer := post("http://"+again, "/sign-in", "password=not+the+password"); answer.StatusCode != http.StatusForbidden {
		t.Fatalf("a wrong password: %d", answer.StatusCode)
	}
	time.Sleep(1100 * time.Millisecond) // the wait after one wrong password
	if answer := post("http://"+again, "/sign-in", "password="+pass); answer.StatusCode != http.StatusSeeOther {
		t.Fatalf("the owner's password: %d", answer.StatusCode)
	}
}
