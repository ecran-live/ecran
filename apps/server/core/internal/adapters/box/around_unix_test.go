//go:build unix

package box_test

import (
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"syscall"
	"testing"

	"ecran.live/server/internal/adapters/box"
)

// Where a system lists a process's descriptors nowhere, they are gone through
// by their numbers, and a child is given as little.
func TestAChildIsGivenNothingWhereNothingIsListed(t *testing.T) {
	box.ByNumberAlone(t)
	held := holding(t)
	answer, err := standIn(t, "look", nothing(t))
	if err != nil {
		t.Fatal(err)
	}
	var found struct{ Open []descriptor }
	if err := json.Unmarshal(answer, &found); err != nil {
		t.Fatal(err)
	}
	held.notIn(t, found.Open)
}

// descriptor is one open descriptor of a process, as the system says it is.
type descriptor struct {
	Number int
	Kind   string
	// At is where the system says it leads, where the system says so.
	At string
	// Device and File name a file, where it is one.
	Device, File uint64
	// Null is the device that takes everything and gives nothing.
	Null bool
}

// open is every descriptor this process has, looked at without opening one.
func open() []descriptor {
	var null syscall.Stat_t
	_ = syscall.Stat(os.DevNull, &null)
	var all []descriptor
	for number := range 256 {
		var is syscall.Stat_t
		if syscall.Fstat(number, &is) != nil {
			continue
		}
		kind, device := "of no kind", false
		switch is.Mode & syscall.S_IFMT {
		case syscall.S_IFIFO:
			kind = "a pipe"
		case syscall.S_IFSOCK:
			kind = "a socket"
		case syscall.S_IFREG:
			kind = "a file"
			if ofItsGroup(number) {
				kind = "a file of its group's"
			}
		case syscall.S_IFDIR:
			kind = "a folder"
		case syscall.S_IFCHR:
			kind, device = "a device", true
		case syscall.S_IFBLK:
			kind = "a disk"
		case syscall.S_IFLNK:
			kind = "a link"
		}
		at, _ := os.Readlink("/proc/self/fd/" + strconv.Itoa(number))
		all = append(all, descriptor{
			Number: number, Kind: kind, At: at, Device: uint64(is.Dev), File: uint64(is.Ino),
			Null: device && uint64(is.Rdev) == uint64(null.Rdev),
		})
	}
	return all
}

// held is what the server's side holds open while a child is started: a
// socket that listens, a connection, a file and a pipe, and one descriptor
// as whoever started a server may leave it there, which Go did not open and
// so does not close in a child by itself.
type held struct {
	device, file uint64
}

func holding(t *testing.T) held {
	t.Helper()
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { listener.Close() })
	connection, err := net.Dial("tcp", listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { connection.Close() })
	file, err := os.Create(filepath.Join(t.TempDir(), "records.json"))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { file.Close() })
	read, write, err := os.Pipe()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { read.Close(); write.Close() })
	// A copy of a descriptor is made without Go's mark, as one the program
	// was started with is.
	left, err := syscall.Dup(int(file.Fd()))
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { syscall.Close(left) })
	var is syscall.Stat_t
	if err := syscall.Fstat(int(file.Fd()), &is); err != nil {
		t.Fatal(err)
	}
	return held{device: uint64(is.Dev), file: uint64(is.Ino)}
}

// notIn fails the test unless a child's descriptors are the two ends of its
// pipe, the device that takes everything, and what Go's runtime opens for
// itself.
func (h held) notIn(t *testing.T, child []descriptor) {
	t.Helper()
	if len(child) < 3 {
		t.Fatalf("the child said it has these descriptors: %+v", child)
	}
	runtimes, groups := 0, 0
	for _, d := range child {
		switch {
		case d.Number == 0 || d.Number == 1:
			if d.Kind != "a pipe" {
				t.Errorf("the child's descriptor %d is %s, and should be a pipe", d.Number, d.Kind)
			}
		case d.Number == 2:
			if !d.Null {
				t.Errorf("what the child writes as it falls goes to %s, and should go nowhere", d.Kind)
			}
		// What Go's runtime opens for itself, to wait on what it reads:
		// on Linux two things of no kind, elsewhere a queue the system
		// says is a pipe.
		case runtime.GOOS == "linux" && d.Kind == "of no kind", runtime.GOOS != "linux" && d.Kind == "a pipe":
			runtimes++
		// And on Linux what says how much of the processors the child's
		// group of processes may use: Go's runtime opens it as a program
		// starts and keeps it, one file or two by the system's age. It is
		// the system's and the child's own, and no file of the server's.
		case d.Kind == "a file of its group's":
			groups++
		default:
			what := d.Kind
			if d.At != "" {
				what += " at " + d.At
			}
			t.Errorf("the child has descriptor %d, %s: nothing gave it one", d.Number, what)
		}
		if d.Kind == "a file" && d.Device == h.device && d.File == h.file {
			t.Errorf("the child has the server's own file, as its descriptor %d", d.Number)
		}
	}
	if runtimes > 2 || groups > 2 {
		t.Errorf("the child has %d descriptors beyond its three that may be the runtime's own, and %d of its group's: %+v", runtimes, groups, child)
	}
}
