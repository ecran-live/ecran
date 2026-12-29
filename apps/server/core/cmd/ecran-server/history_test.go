package main

import (
	"context"
	"encoding/hex"
	"errors"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// With the program as it runs: a play is a line of its profile's history,
// written when it begins; what the play moves after that is held, and
// written when the server ends, so that a server that is stopped loses
// nothing of how far a play went.
func TestWhatAPlayMovedOfItsLineIsWrittenWhenTheServerEnds(t *testing.T) {
	dir := t.TempDir()
	ctx, stop := context.WithCancel(context.Background())
	defer stop()
	out := &safe{}
	listening := make(chan net.Addr, 1)
	ended := make(chan error, 1)
	go func() {
		ended <- run(ctx, env(map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0"}), out, func(a net.Addr) { listening <- a })
	}()
	var address string
	select {
	case a := <-listening:
		address = a.String()
	case err := <-ended:
		t.Fatalf("the server did not start: %v", err)
	case <-time.After(10 * time.Second):
		t.Fatal("the server did not start")
	}
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass,
		map[string]string{"Origin": "http://" + address})
	if claimed.StatusCode != http.StatusSeeOther || len(claimed.Cookies()) != 1 {
		t.Fatalf("the claim: %d", claimed.StatusCode)
	}
	device := pairOver(t, address, claimed.Cookies()[0].Name+"="+claimed.Cookies()[0].Value, "48291357", "The television")
	bearer := map[string]string{"Authorization": "Bearer " + device.Credential}
	if kept, body := send(t, http.MethodPut, address, "/v1/profiles/everyone", "application/json", `{"id":"everyone","name":"Everyone","colour":0}`, bearer); kept.StatusCode != http.StatusNoContent {
		t.Fatalf("the profile: %d %s", kept.StatusCode, body)
	}
	plays := func(position string) {
		t.Helper()
		place := `{"places":[{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"left","position":` + position + `,"duration":5760,"ago":0,"here":true}]}`
		if told, body := send(t, http.MethodPost, address, "/v1/profiles/everyone/places", "application/json", place, bearer); told.StatusCode != http.StatusNoContent {
			t.Fatalf("the play at %s: %d %s", position, told.StatusCode, body)
		}
	}
	file := filepath.Join(dir, "people", "home", hex.EncodeToString([]byte("everyone"))+".history.json")
	plays("100")
	if written, err := os.ReadFile(file); err != nil || !strings.Contains(string(written), `"position": 100`) {
		t.Fatalf("a line that began: %s %v", written, err)
	}
	// The play goes on: its line is told as it is now, and not written yet.
	time.Sleep(5 * time.Millisecond)
	plays("130")
	if _, told := send(t, http.MethodGet, address, "/v1/profiles/everyone/history", "", "", bearer); !strings.Contains(string(told), `"position":130`) || !strings.Contains(string(told), `"name":"The television"`) {
		t.Fatalf("the history, while the play goes on: %s", told)
	}
	if written, _ := os.ReadFile(file); !strings.Contains(string(written), `"position": 100`) {
		t.Fatalf("a play that goes on was written for its second word: %s", written)
	}
	stop()
	select {
	case err := <-ended:
		if err != nil && !errors.Is(err, http.ErrServerClosed) {
			t.Fatalf("the server ended with: %v", err)
		}
	case <-time.After(10 * time.Second):
		t.Fatal("the server did not end")
	}
	written, _ := os.ReadFile(file)
	if !strings.Contains(string(written), `"position": 130`) || strings.Count(string(written), `"imdb"`) != 1 {
		t.Fatalf("after the server ended: %s", written)
	}
	// Nothing of it is in the server's log.
	if log := out.String(); strings.Contains(log, "tt0063350") || strings.Contains(log, "/history") {
		t.Fatalf("the log says what was played: %s", log)
	}
}
