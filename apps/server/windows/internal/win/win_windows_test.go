//go:build windows

package win

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"testing"
	"time"
	"unsafe"
)

// The tests' own program, started again by a test, is what a test says it
// is: one that waits, or one that puts itself into a job and starts two that
// wait, one of them outside the job.
func TestMain(m *testing.M) {
	switch os.Getenv("ECRAN_TEST_IS") {
	case "one that waits":
		time.Sleep(time.Minute)
		os.Exit(0)
	case "one in a job":
		os.Exit(inAJob())
	}
	os.Exit(m.Run())
}

// inAJob is the app as a test has it: in a job, with a program it started
// as it starts the server, and one it started as it starts a setup. It says
// the two programs' numbers and ends, which ends the job.
func inAJob() int {
	if err := DieTogether(); err != nil {
		fmt.Println("no job:", err)
		return 3
	}
	self, err := os.Executable()
	if err != nil {
		return 3
	}
	waits := func(flags uint32) *exec.Cmd {
		cmd := exec.Command(self)
		cmd.Env = append(os.Environ(), "ECRAN_TEST_IS=one that waits")
		cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: CreateNoWindow | flags}
		return cmd
	}
	within, apart := waits(0), waits(CreateBreakawayFromJob)
	if err := within.Start(); err != nil {
		fmt.Println("the one within:", err)
		return 3
	}
	if err := apart.Start(); err != nil {
		fmt.Println("the one apart:", err)
		return 3
	}
	fmt.Println(within.Process.Pid, apart.Process.Pid)
	return 0
}

// runs says whether a program of that number is there and has not ended.
func runs(pid int) bool {
	const synchronize, stillThere = 0x00100000, 0x102
	handle, err := syscall.OpenProcess(synchronize, false, uint32(pid))
	if err != nil {
		return false
	}
	defer syscall.CloseHandle(handle)
	state, _ := syscall.WaitForSingleObject(handle, 0)
	return state == stillThere
}

// A job ends everything the app started when the app is over, and not what
// it started outside the job: the server goes with the app, and the setup
// of a newer version, which ends the app, goes on.
func TestWhatIsStartedApartOutlivesTheJob(t *testing.T) {
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	app := exec.Command(self)
	app.Env = append(os.Environ(), "ECRAN_TEST_IS=one in a job")
	said, err := app.Output()
	numbers := strings.Fields(string(said))
	if err != nil || len(numbers) != 2 {
		t.Fatalf("the one in a job: %v, %q", err, said)
	}
	within, _ := strconv.Atoi(numbers[0])
	apart, _ := strconv.Atoi(numbers[1])
	if within == 0 || apart == 0 {
		t.Fatalf("%q", said)
	}
	t.Cleanup(func() {
		if process, err := os.FindProcess(apart); err == nil {
			process.Kill()
		}
	})
	// The app is over: what it started within its job is ended with it.
	for until := time.Now().Add(15 * time.Second); runs(within); time.Sleep(100 * time.Millisecond) {
		if time.Now().After(until) {
			t.Fatal("a program started within the job outlived it")
		}
	}
	if !runs(apart) {
		t.Fatal("a program started apart was ended with the job")
	}
}

// These run where Windows is: on the CI's machines, and on nobody's own.
// Each writes under a name of its own, and takes it away.

func TestTheRegistryIsWrittenReadAndTakenAway(t *testing.T) {
	path := fmt.Sprintf(`Software\Ecran Server test %d`, os.Getpid())
	t.Cleanup(func() { DeleteKey(path) })
	if _, there := Text(path, "a text"); there {
		t.Fatal("a value is there before it was written")
	}
	if err := SetText(path, "a text", `"C:\Program Files\x y.exe" word`); err != nil {
		t.Fatal(err)
	}
	if err := SetNumber(path+`\under`, "a number", 28227); err != nil {
		t.Fatal(err)
	}
	if text, there := Text(path, "a text"); !there || text != `"C:\Program Files\x y.exe" word` {
		t.Fatalf("read back: %q, %v", text, there)
	}
	if n, there := Number(path+`\under`, "a number"); !there || n != 28227 {
		t.Fatalf("read back: %d, %v", n, there)
	}
	// A text is no number, and a number no text.
	if _, there := Number(path, "a text"); there {
		t.Fatal("a text was read as a number")
	}
	if err := DeleteValue(path, "a text"); err != nil {
		t.Fatal(err)
	}
	if _, there := Text(path, "a text"); there {
		t.Fatal("a value that was taken out is there")
	}
	if err := DeleteValue(path, "a text"); err != nil {
		t.Fatalf("a value that is out already: %v", err)
	}
	// A key goes with all under it, and one that is gone is gone.
	if err := DeleteKey(path); err != nil {
		t.Fatal(err)
	}
	if _, there := Number(path+`\under`, "a number"); there {
		t.Fatal("a key that was taken out still holds its values")
	}
	if err := DeleteKey(path); err != nil {
		t.Fatalf("a key that is out already: %v", err)
	}
}

func TestTheSystemsFolderIsWindowsOwnWord(t *testing.T) {
	// A variable that names another folder is not believed.
	t.Setenv("SystemRoot", `C:\somewhere else`)
	t.Setenv("windir", `C:\somewhere else`)
	system, err := SystemDirectory()
	if err != nil {
		t.Fatal(err)
	}
	for _, tool := range []string{"netsh.exe", "cmd.exe", "PING.EXE"} {
		if info, err := os.Stat(filepath.Join(system, tool)); err != nil || !info.Mode().IsRegular() {
			t.Fatalf("%s is not in %s: %v", tool, system, err)
		}
	}
}

func TestOneProgramHoldsAName(t *testing.T) {
	name := fmt.Sprintf(`Local\ecran-server-test-%d`, os.Getpid())
	if Runs(name) {
		t.Fatal("a name nobody took is held")
	}
	if !OnlyOne(name) {
		t.Fatal("the first to take a name is not the only one")
	}
	if !Runs(name) || OnlyOne(name) {
		t.Fatal("a name that is held can be taken again")
	}
}

func TestAStartMenusLineIsWritten(t *testing.T) {
	at := filepath.Join(t.TempDir(), "Ecran Server test.lnk")
	self, _ := os.Executable()
	if err := Shortcut(at, self, "a test's own line"); err != nil {
		t.Fatal(err)
	}
	written, err := os.ReadFile(at)
	// What Windows' shell writes begins with the length of its head, 76,
	// and its own number for such a file.
	if err != nil || len(written) < 76 || written[0] != 0x4C || written[4] != 0x01 || written[5] != 0x14 || written[6] != 0x02 {
		t.Fatalf("the line: %d bytes, %v", len(written), err)
	}
}

// stretch takes so much of a stack that a goroutine which began on a small
// one has its stack moved.
//
//go:noinline
func stretch(n int) byte {
	var pad [512]byte
	pad[n%len(pad)] = byte(n)
	if n == 0 {
		return pad[0]
	}
	return stretch(n-1) + pad[n%len(pad)]
}

// The object is the test's own. Its one method has Go move the stack it was
// called on, and then has Windows write a one where the method was told to:
// an address handed on as a bare number names, by then, a place that nothing
// reads, and what was to be written stays as it was.
func TestAMethodWritesWhereItWasTold(t *testing.T) {
	copyMemory := kernel32.NewProc("RtlMoveMemory")
	writes := syscall.NewCallback(func(this, at uintptr) uintptr {
		stretch(2000)
		one := uintptr(1)
		copyMemory.Call(at, uintptr(unsafe.Pointer(&one)), unsafe.Sizeof(one))
		return 0
	})
	methods := [1]uintptr{writes}
	its := unsafe.Pointer(&methods)
	object := unsafe.Pointer(&its)
	// A goroutine of its own begins on the smallest stack.
	told := make(chan uintptr)
	go func() {
		var written uintptr
		if err := method(object, 0, uintptr(unsafe.Pointer(&written))); err != nil {
			t.Error(err)
		}
		told <- written
	}()
	if written := <-told; written != 1 {
		t.Fatalf("what the method was to write reads %d: Windows wrote where the stack was", written)
	}
}

func TestAMarkIsAddedWhereThereIsATray(t *testing.T) {
	if Find("Shell_TrayWnd") == 0 {
		t.Skip("this machine shows no taskbar: there is no tray to add a mark to")
	}
	window, err := NewWindow(fmt.Sprintf("ecran-server-test-%d", os.Getpid()), func(hwnd syscall.Handle, msg uint32, w, l uintptr) uintptr {
		return Default(hwnd, msg, w, l)
	})
	if err != nil {
		t.Fatal(err)
	}
	defer Destroy(window.Handle)
	if window.TrayMadeAnew == 0 {
		t.Fatal("Windows named no message for a tray made anew")
	}
	if err := AddMark(window.Handle, WMApp+1, "Ecran Server, a test"); err != nil {
		t.Fatal(err)
	}
	RemoveMark(window.Handle)
	// The window is found by its class by another of the app, and no
	// longer once it is gone.
	if Find(fmt.Sprintf("ecran-server-test-%d", os.Getpid())) != window.Handle {
		t.Fatal("the window is not found by its class")
	}
}

func TestThisProgramIsPutIntoAJob(t *testing.T) {
	// The test's own program, with every child of it: the tests of the
	// server as a child (internal/child) hold what the job is for on the
	// CI's machines, where a release's setup is installed and ended.
	if os.Getenv("ECRAN_TEST_JOB") == "" {
		t.Skip("a job ends everything this program started when it ends: run by itself")
	}
	if err := DieTogether(); err != nil {
		t.Fatal(err)
	}
}
