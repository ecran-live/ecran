package piece

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestWhatTheServerWroteIsKeptWithoutItsWord(t *testing.T) {
	file := filepath.Join(t.TempDir(), "server.log")
	written := NewWritten(file)
	written.Begin()
	for _, line := range read(said(t, "first-start.txt")) {
		written.Keep(line)
	}
	written.Close()
	kept, err := os.ReadFile(file)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(kept), "ABCD") || !strings.Contains(string(kept), WordWritten) || !strings.Contains(string(kept), "This server has no owner yet") {
		t.Fatalf("kept:\n%s", kept)
	}
}

func TestTheKeptLinesDoNotGrowWithoutEndAndBeginAnew(t *testing.T) {
	file := filepath.Join(t.TempDir(), "server.log")
	written := NewWritten(file)
	written.Begin()
	line := strings.Repeat("z", 1023)
	for i := 0; i < 2000; i++ {
		written.KeepText(line)
	}
	written.Close()
	kept, _ := os.ReadFile(file)
	if len(kept) > WrittenMost+len(writtenFull) || strings.Count(string(kept), writtenFull) != 1 {
		t.Fatalf("%d bytes kept", len(kept))
	}
	written.Begin()
	written.KeepText("a new start")
	written.Close()
	if kept, _ := os.ReadFile(file); string(kept) != "a new start\n" {
		t.Fatalf("after a new start: %q", kept)
	}
	// Before a start, and after the file was let go, nothing is kept and
	// nothing fails.
	NewWritten(filepath.Join(t.TempDir(), "none", "server.log")).KeepText("nowhere")
}
