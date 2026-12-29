package main

import (
	"bytes"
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

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/doubles"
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

// send is an app's message to the server, and what it was answered.
func send[Answer any](t *testing.T, address string, message any) (int, Answer) {
	t.Helper()
	var answer Answer
	body, err := json.Marshal(message)
	if err != nil {
		t.Fatal(err)
	}
	client := http.Client{Timeout: 20 * time.Second}
	response, err := client.Post(address, "application/json", bytes.NewReader(body))
	if err != nil {
		t.Fatal(err)
	}
	defer response.Body.Close()
	if response.StatusCode == http.StatusOK {
		if err := json.NewDecoder(response.Body).Decode(&answer); err != nil {
			t.Fatal(err)
		}
	}
	return response.StatusCode, answer
}

// With -no-owner a stage is the real server left at its first start: it
// says the word, and an app that was typed the word is paired by it over
// the server's own routes, while nobody is made the owner.
func TestAStageWithNoOwnerIsLeftAtItsFirstStart(t *testing.T) {
	server, standin := built(t)
	holds, held := io.Pipe()
	said, says := io.Pipe()
	ended := make(chan error, 1)
	go func() {
		ended <- run([]string{"-server", server, "-standin", standin, "-until-input-ends", "-no-owner", t.TempDir()}, holds, says)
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
	if at.Password != "" || !firstWord.MatchString(at.Word) {
		t.Fatalf("a stage with no owner said a password of %d characters and a word of %d", len(at.Password), len(at.Word))
	}
	stands := func() string {
		t.Helper()
		status, body := get(t, "http://"+at.Server+"/v1/first-start")
		if status != http.StatusOK {
			t.Fatalf("where the first start stands: %d %s", status, body)
		}
		return body
	}
	if got := stands(); got != `{"state":"open"}` {
		t.Fatalf("before anything: %s", got)
	}
	// The controls that are an owner's doing are not there.
	if status, _ := get(t, "http://"+at.Control+"/pair?code=12345678"); status != http.StatusNotFound {
		t.Errorf("typing a code with no owner: %d", status)
	}

	device := doubles.NewDeviceWithWord(at.Word)
	status, answered := send[contract.PairingAnswer](t, "http://"+at.Server+"/v1/first-start", contract.PairingAsk{Session: device.Session, Message: device.Asked})
	if status != http.StatusOK || !device.Hear(answered.Message, answered.Proof) {
		t.Fatalf("asking with the word: %d, and the server's proof was not the one due", status)
	}
	introduction, _ := json.Marshal(contract.Introduction{Name: "The laptop", Platform: "macos"})
	status, done := send[contract.PairingDone](t, "http://"+at.Server+"/v1/first-start/proof", contract.PairingProof{
		Session: device.Session, Proof: device.Shared.DeviceProof(), Sealed: device.Shared.SealByDevice(introduction),
	})
	if status != http.StatusOK {
		t.Fatalf("the proof: %d", status)
	}
	opened, err := device.Shared.OpenFromServer(done.Sealed)
	var handover contract.Handover
	if err != nil || json.Unmarshal(opened, &handover) != nil || len(handover.Server.Key) == 0 || handover.Credential == "" {
		t.Fatalf("what was handed over: %v", err)
	}
	// A device, and no owner: the page still asks for the word.
	if got := stands(); got != `{"state":"open"}` {
		t.Fatalf("after the proof: %s", got)
	}
	if _, page := get(t, "http://"+at.Server+"/"); !strings.Contains(page, "Make this server yours") {
		t.Error("the server's page no longer asks for the word")
	}

	held.Close()
	select {
	case err := <-ended:
		if err != nil {
			t.Errorf("the stage ended with %v", err)
		}
	case <-time.After(30 * time.Second):
		t.Fatal("the stage did not end when its input closed")
	}
}
