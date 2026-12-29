//go:build unix

package folders_test

import (
	"errors"
	"os"
	"path/filepath"
	"syscall"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/domain"
)

// T: a file that is no regular file. A FIFO named as a film is not listed,
// and opening it neither waits nor opens it: an open that waits would hold
// a play, or a scan, until something wrote into it.
func TestAFIFONamedAsAFilmHoldsNothingUp(t *testing.T) {
	folder := t.TempDir()
	write(t, folder, "Film (1968).mkv", "film")
	for _, name := range []string{"fifo.mkv", "movie.nfo"} {
		if err := syscall.Mkfifo(filepath.Join(folder, name), 0o644); err != nil {
			t.Skipf("no FIFO here: %v", err)
		}
	}
	seen, err := folders.New().Walk(folder)
	if err != nil || len(seen) != 1 || seen[0].Path != "Film (1968).mkv" {
		t.Fatalf("%+v %v", seen, err)
	}
	done := make(chan error, 2)
	go func() {
		_, err := folders.New().Open(folder, "fifo.mkv")
		done <- err
	}()
	go func() {
		_, err := folders.New().Small(folder, "movie.nfo", 100)
		done <- err
	}()
	for range 2 {
		select {
		case err := <-done:
			if !errors.Is(err, domain.ErrNoSuchFile) {
				t.Fatalf("a FIFO was opened: %v", err)
			}
		case <-time.After(5 * time.Second):
			t.Fatal("opening a FIFO waited on it")
		}
	}
}

// Part of a folder that cannot be read is not files that went: the whole
// folder is unread, and keeps what was found before.
func TestAFolderPartlyUnreadableIsUnread(t *testing.T) {
	if os.Geteuid() == 0 {
		t.Skip("the system's own user reads every folder")
	}
	folder := t.TempDir()
	write(t, folder, "Film (1968).mkv", "film")
	write(t, folder, "Locked/Other (1970).mkv", "film")
	locked := filepath.Join(folder, "Locked")
	if err := os.Chmod(locked, 0); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { os.Chmod(locked, 0o755) })
	if _, err := folders.New().Walk(folder); !errors.Is(err, domain.ErrFolderUnread) {
		t.Fatalf("%v", err)
	}
}

// A FIFO named where a folder is asked for is found to be none, and holds
// nothing up: an open that waits would hold the owner's page for good.
func TestAFIFONamedAsAFolderIsNoneAndHoldsNothingUp(t *testing.T) {
	home := t.TempDir()
	fifo := filepath.Join(home, "a folder")
	if err := syscall.Mkfifo(fifo, 0o644); err != nil {
		t.Skipf("no FIFO here: %v", err)
	}
	done := make(chan error, 1)
	go func() {
		_, err := folders.NewPlaces(home).Below(fifo)
		done <- err
	}()
	select {
	case err := <-done:
		if !errors.Is(err, domain.ErrFolderNotThere) {
			t.Fatalf("%v", err)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("a FIFO held the list up")
	}
	if listed, err := folders.NewPlaces(home).Below(home); err != nil || len(listed.Names) != 0 {
		t.Fatalf("a FIFO is listed as a folder: %+v %v", listed, err)
	}
}

// A folder the server is not let into is said to be none, not listed empty.
func TestAFolderTheServerIsNotLetIntoIsNotListed(t *testing.T) {
	if os.Getuid() == 0 {
		t.Skip("whoever runs this is let into everything")
	}
	home := t.TempDir()
	closed := filepath.Join(home, "closed")
	os.MkdirAll(filepath.Join(closed, "inside"), 0o755)
	os.Chmod(closed, 0)
	defer os.Chmod(closed, 0o755)
	if _, err := folders.NewPlaces(home).Below(closed); !errors.Is(err, domain.ErrFolderNotThere) {
		t.Fatalf("%v", err)
	}
}
