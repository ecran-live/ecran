package main

import (
	"io"
	"log"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"
)

// A caller that begins a handshake and leaves is written nowhere: not in
// the server's log, and not in the program's own output past it, where Go's
// HTTP server writes when it is given no log.
func TestACallerThatLeftIsInNoLineOfTheProgram(t *testing.T) {
	past := &safe{}
	before := log.Writer()
	log.SetOutput(past)
	t.Cleanup(func() { log.SetOutput(before) })

	address, out := started(t, t.TempDir())

	leaving, err := net.Dial("tcp", address)
	if err != nil {
		t.Fatal(err)
	}
	who := leaving.LocalAddr().String()
	if _, err := leaving.Write([]byte{0x16, 0x03, 0x01, 0x00, 0x40, 0x01}); err != nil {
		t.Fatal(err)
	}
	leaving.Close()

	// The server goes on answering, and has had the time to write.
	answer, err := http.Get("http://" + address + "/v1/server")
	if err != nil {
		t.Fatal(err)
	}
	io.Copy(io.Discard, answer.Body)
	answer.Body.Close()
	if answer.StatusCode != http.StatusOK {
		t.Fatalf("the server answered %d", answer.StatusCode)
	}
	time.Sleep(300 * time.Millisecond)

	for where, wrote := range map[string]string{"the server's log": out.String(), "the program's own output": past.String()} {
		if strings.Contains(wrote, "handshake") || strings.Contains(wrote, who) {
			t.Errorf("%s has the caller that left: %q", where, wrote)
		}
	}
}
