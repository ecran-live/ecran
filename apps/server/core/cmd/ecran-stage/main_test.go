package main

import (
	"encoding/json"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"testing"
	"time"
)

// The two programs a stage starts, built anew into a folder of the test's.
func built(t *testing.T) (server, standin string) {
	t.Helper()
	folder := t.TempDir()
	suffix := ""
	if runtime.GOOS == "windows" {
		suffix = ".exe"
	}
	for _, name := range []string{"ecran-server", "ecran-standin"} {
		// The server as a stage has it: its catalogue a stand-in.
		build := exec.Command("go", "build", "-tags", "stage", "-o", filepath.Join(folder, name+suffix), "ecran.live/server/cmd/"+name)
		if out, err := build.CombinedOutput(); err != nil {
			t.Fatalf("building %s: %v\n%s", name, err, out)
		}
	}
	return filepath.Join(folder, "ecran-server"+suffix), filepath.Join(folder, "ecran-standin"+suffix)
}

func get(t *testing.T, address string) (int, string) {
	t.Helper()
	client := http.Client{Timeout: 20 * time.Second}
	response, err := client.Get(address)
	if err != nil {
		t.Fatal(err)
	}
	defer response.Body.Close()
	body, _ := io.ReadAll(response.Body)
	return response.StatusCode, strings.TrimSpace(string(body))
}

// A stage is the real server with its owner made, on this machine
// alone: it says where it is, types a code as the owner would, keeps
// its film and its episodes where the server reads them, and ends with
// whoever started it.
func TestAStageIsAServerWithItsOwnerMadeThatEndsWithWhoeverStartedIt(t *testing.T) {
	server, standin := built(t)
	folder := t.TempDir()
	said, says := io.Pipe()
	holds, held := io.Pipe()
	ended := make(chan error, 1)
	go func() {
		ended <- run([]string{"-server", server, "-standin", standin, "-until-input-ends", folder}, holds, says)
	}()
	var at where
	first := make(chan error, 1)
	go func() { first <- json.NewDecoder(said).Decode(&at) }()
	select {
	case err := <-first:
		if err != nil {
			t.Fatal(err)
		}
	case err := <-ended:
		t.Fatalf("the stage ended before it said where it is: %v", err)
	case <-time.After(time.Minute):
		t.Fatal("the stage said nothing in a minute")
	}
	for _, address := range []string{at.Server, at.Control} {
		if !strings.HasPrefix(address, "127.0.0.1:") {
			t.Errorf("%s is not on this machine alone", address)
		}
	}
	if len(at.Password) < 20 {
		t.Errorf("the owner's password is %d characters", len(at.Password))
	}

	if status, body := get(t, "http://"+at.Server+"/v1/server"); status != http.StatusOK || !strings.Contains(body, `"product":"ecran"`) {
		t.Errorf("the server answered %d %s", status, body)
	}
	// The owner is there, and is the one who types: a code no device
	// showed reaches the server's own refusal, not its sign-in.
	if status, body := get(t, "http://"+at.Control+"/pair?code=12345678"); status != http.StatusOK || body != "400" {
		t.Errorf("a code nobody showed: %d %q, where the server's own 400 was expected", status, body)
	}
	// And opens the page that names who is kept, which a spec reads to
	// learn what a device told the server: nobody yet.
	if status, body := get(t, "http://"+at.Control+"/people"); status != http.StatusOK || !strings.Contains(body, "Nobody is kept yet.") {
		t.Errorf("the page that names who is kept: %d %q", status, body)
	}
	var changed []time.Time
	for _, file := range []string{
		filmName,
		filepath.Join(seriesFolder, "Season 01", firstEpisodeName),
		filepath.Join(seriesFolder, "Season 01", secondEpisodeName),
	} {
		is, err := os.Stat(filepath.Join(folder, "collection", file))
		if err != nil {
			t.Fatalf("%s is not where the server reads its collection: %v", file, err)
		}
		changed = append(changed, is.ModTime())
	}
	// The series is the collection's newest, so the first of its row at
	// every start: a spec plays what an app shows first.
	if !changed[0].Before(changed[1]) || !changed[1].Before(changed[2]) {
		t.Errorf("the film's file is of %v and the episodes' of %v and %v: the film is not the oldest, or the second episode not the newest",
			changed[0], changed[1], changed[2])
	}

	// Whoever started it goes: so does the stage, and the server with it.
	held.Close()
	select {
	case err := <-ended:
		if err != nil {
			t.Errorf("the stage ended with %v", err)
		}
	case <-time.After(30 * time.Second):
		t.Fatal("the stage did not end when its input closed")
	}
	client := http.Client{Timeout: 2 * time.Second}
	if response, err := client.Get("http://" + at.Server + "/v1/server"); err == nil {
		response.Body.Close()
		t.Error("the server still answers after its stage ended")
	}
}

func TestAStageAsksForOneFolder(t *testing.T) {
	if err := run(nil, strings.NewReader(""), io.Discard); err == nil || !strings.Contains(err.Error(), "a folder") {
		t.Errorf("no folder: %v", err)
	}
}
