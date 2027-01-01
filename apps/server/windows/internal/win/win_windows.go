//go:build windows

// Package win is Windows' own calls, each written by hand on Go's standard
// library: the app asks for no module. Every library named here is one
// Windows always loads from its own folder, whatever stands beside the
// program.
package win

import (
	"errors"
	"fmt"
	"runtime"
	"syscall"
	"time"
	"unsafe"
)

var (
	user32   = syscall.NewLazyDLL("user32.dll")
	shell32  = syscall.NewLazyDLL("shell32.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")
	advapi32 = syscall.NewLazyDLL("advapi32.dll")
	ole32    = syscall.NewLazyDLL("ole32.dll")

	registerClassEx     = user32.NewProc("RegisterClassExW")
	createWindowEx      = user32.NewProc("CreateWindowExW")
	defWindowProc       = user32.NewProc("DefWindowProcW")
	destroyWindow       = user32.NewProc("DestroyWindow")
	getMessage          = user32.NewProc("GetMessageW")
	translateMessage    = user32.NewProc("TranslateMessage")
	dispatchMessage     = user32.NewProc("DispatchMessageW")
	postQuitMessage     = user32.NewProc("PostQuitMessage")
	postMessage         = user32.NewProc("PostMessageW")
	findWindow          = user32.NewProc("FindWindowW")
	loadIcon            = user32.NewProc("LoadIconW")
	loadImage           = user32.NewProc("LoadImageW")
	getSystemMetrics    = user32.NewProc("GetSystemMetrics")
	createPopupMenu     = user32.NewProc("CreatePopupMenu")
	appendMenu          = user32.NewProc("AppendMenuW")
	trackPopupMenu      = user32.NewProc("TrackPopupMenu")
	destroyMenu         = user32.NewProc("DestroyMenu")
	setForegroundWindow = user32.NewProc("SetForegroundWindow")
	getCursorPos        = user32.NewProc("GetCursorPos")
	messageBox          = user32.NewProc("MessageBoxW")
	registerWindowMsg   = user32.NewProc("RegisterWindowMessageW")
	shellNotifyIcon     = shell32.NewProc("Shell_NotifyIconW")
	shellExecute        = shell32.NewProc("ShellExecuteW")
	shellExecuteEx      = shell32.NewProc("ShellExecuteExW")
	getModuleHandle     = kernel32.NewProc("GetModuleHandleW")
	getSystemDirectory  = kernel32.NewProc("GetSystemDirectoryW")
	createMutex         = kernel32.NewProc("CreateMutexW")
	openMutex           = kernel32.NewProc("OpenMutexW")
	createJobObject     = kernel32.NewProc("CreateJobObjectW")
	setInformationJob   = kernel32.NewProc("SetInformationJobObject")
	assignProcessToJob  = kernel32.NewProc("AssignProcessToJobObject")
	attachConsole       = kernel32.NewProc("AttachConsole")
	freeConsole         = kernel32.NewProc("FreeConsole")
	generateCtrlEvent   = kernel32.NewProc("GenerateConsoleCtrlEvent")
	getExitCodeProcess  = kernel32.NewProc("GetExitCodeProcess")
	regCreateKeyEx      = advapi32.NewProc("RegCreateKeyExW")
	regSetValueEx       = advapi32.NewProc("RegSetValueExW")
	regDeleteValue      = advapi32.NewProc("RegDeleteValueW")
	regDeleteTree       = advapi32.NewProc("RegDeleteTreeW")
	regDeleteKey        = advapi32.NewProc("RegDeleteKeyW")
	coInitializeEx      = ole32.NewProc("CoInitializeEx")
	coUninitialize      = ole32.NewProc("CoUninitialize")
	coCreateInstance    = ole32.NewProc("CoCreateInstance")
)

// The messages and numbers of Windows' that the app names.
const (
	WMDestroy    = 0x0002
	WMClose      = 0x0010
	WMEndSession = 0x0016
	WMLButtonUp  = 0x0202
	WMRButtonUp  = 0x0205
	WMApp        = 0x8000

	CreateNoWindow        = 0x08000000
	CreateNewProcessGroup = 0x00000200
	// CreateBreakawayFromJob starts a program outside the job of the one
	// that starts it, where that job lets its programs do so.
	CreateBreakawayFromJob = 0x01000000

	nimAdd    = 0
	nimDelete = 2
	nifMsg    = 1
	nifIcon   = 2
	nifTip    = 4

	hkeyCurrentUser = 0x80000001
	keyRead         = 0x20019
	keyWrite        = 0x20006
	regSZ           = 1
	regDWORD        = 4

	errAlreadyExists = syscall.Errno(183)
	errAccessDenied  = syscall.Errno(5)
	errCancelled     = syscall.Errno(1223)
	errNotFound      = syscall.Errno(2)
)

func utf16(s string) *uint16 {
	p, err := syscall.UTF16PtrFromString(s)
	if err != nil {
		// A text with a nought in it: none of the app's own has one.
		p, _ = syscall.UTF16PtrFromString("")
	}
	return p
}

// failed is a call's answer as an error: nothing where it answered, the
// system's own word where it did not.
func failed(what string, r uintptr, err error) error {
	if r != 0 {
		return nil
	}
	return fmt.Errorf("%s: %w", what, err)
}

// SystemDirectory is the folder Windows' own programs are in, by Windows'
// own word and not by a variable anybody could have set.
func SystemDirectory() (string, error) {
	var name [syscall.MAX_PATH]uint16
	n, _, err := getSystemDirectory.Call(uintptr(unsafe.Pointer(&name[0])), uintptr(len(name)))
	if n == 0 || n >= uintptr(len(name)) {
		return "", fmt.Errorf("the system's folder: %w", err)
	}
	return syscall.UTF16ToString(name[:n]), nil
}

// OnlyOne says whether this is the one program that holds the name.
func OnlyOne(name string) bool {
	_, _, err := createMutex.Call(0, 0, uintptr(unsafe.Pointer(utf16(name))))
	return err != errAlreadyExists
}

// Runs says whether a program holds the name now.
func Runs(name string) bool {
	const synchronize = 0x00100000
	h, _, _ := openMutex.Call(synchronize, 0, uintptr(unsafe.Pointer(utf16(name))))
	if h == 0 {
		return false
	}
	syscall.CloseHandle(syscall.Handle(h))
	return true
}

type jobLimits struct {
	perProcessUserTime uint64
	perJobUserTime     uint64
	limitFlags         uint32
	minWorkingSet      uintptr
	maxWorkingSet      uintptr
	activeProcesses    uint32
	affinity           uintptr
	priorityClass      uint32
	schedulingClass    uint32
	io                 [6]uint64
	processMemory      uintptr
	jobMemory          uintptr
	peakProcessMemory  uintptr
	peakJobMemory      uintptr
}

// DieTogether puts this program into a job that Windows ends whole when the
// program is over: whatever it started ends with it, however it ends. So no
// server is left behind by an app that was ended by force.
//
// A program that is started with CreateBreakawayFromJob is outside the job,
// and outlives it: the setup of a newer version, which ends the app that
// started it and has to go on after.
func DieTogether() error {
	job, _, err := createJobObject.Call(0, 0)
	if job == 0 {
		return fmt.Errorf("the job: %w", err)
	}
	// Ended when the job's last handle closes (0x2000); and a program may
	// be started outside it by whoever says so as it starts one (0x800).
	limits := jobLimits{limitFlags: 0x2000 | 0x0800}
	if r, _, err := setInformationJob.Call(job, 9, uintptr(unsafe.Pointer(&limits)), unsafe.Sizeof(limits)); r == 0 {
		return fmt.Errorf("the job's limit: %w", err)
	}
	self, _ := syscall.GetCurrentProcess()
	r, _, err := assignProcessToJob.Call(job, uintptr(self))
	return failed("into the job", r, err)
}

// Break sends a child what a terminal sends for Ctrl+Break, which a program
// written in Go reads as a request to end. The child was started in a group
// of its own, with a console nobody sees; this program borrows that console
// for the moment, since Windows sends such a thing only through one. A
// program that has a console of its own lets it go first, and takes its
// parent's again after.
func Break(pid int) error {
	const parents = ^uintptr(0)
	had := false
	r, _, err := attachConsole.Call(uintptr(pid))
	if r == 0 && err == errAccessDenied {
		had = true
		freeConsole.Call()
		r, _, err = attachConsole.Call(uintptr(pid))
	}
	if r == 0 {
		if had {
			attachConsole.Call(parents)
		}
		return fmt.Errorf("the child's console: %w", err)
	}
	r, _, err = generateCtrlEvent.Call(1, uintptr(pid))
	freeConsole.Call()
	if had {
		attachConsole.Call(parents)
	}
	return failed("Ctrl+Break", r, err)
}

type wndClassEx struct {
	size       uint32
	style      uint32
	wndProc    uintptr
	clsExtra   int32
	wndExtra   int32
	instance   syscall.Handle
	icon       syscall.Handle
	cursor     syscall.Handle
	background syscall.Handle
	menuName   *uint16
	className  *uint16
	iconSm     syscall.Handle
}

type point struct{ x, y int32 }

type message struct {
	hwnd    syscall.Handle
	message uint32
	wParam  uintptr
	lParam  uintptr
	time    uint32
	pt      point
	private uint32
}

type notifyIconData struct {
	size            uint32
	hwnd            syscall.Handle
	id              uint32
	flags           uint32
	callbackMessage uint32
	icon            syscall.Handle
	tip             [128]uint16
	state           uint32
	stateMask       uint32
	info            [256]uint16
	version         uint32
	infoTitle       [64]uint16
	infoFlags       uint32
	guid            [16]byte
	balloonIcon     syscall.Handle
}

// Window is a window nobody sees, which the tray's mark sends its messages
// to.
type Window struct {
	Handle syscall.Handle
	// TrayMadeAnew is the message Windows' shell sends every window when its
	// tray is made anew: a mark is then added again.
	TrayMadeAnew uint32
}

// NewWindow makes the window. proc is given every message; what it does not
// answer it hands to Default.
func NewWindow(class string, proc func(hwnd syscall.Handle, msg uint32, w, l uintptr) uintptr) (Window, error) {
	instance, _, _ := getModuleHandle.Call(0)
	name := utf16(class)
	wc := wndClassEx{wndProc: syscall.NewCallback(proc), instance: syscall.Handle(instance), className: name}
	wc.size = uint32(unsafe.Sizeof(wc))
	if r, _, err := registerClassEx.Call(uintptr(unsafe.Pointer(&wc))); r == 0 {
		return Window{}, fmt.Errorf("the window's class: %w", err)
	}
	h, _, err := createWindowEx.Call(0, uintptr(unsafe.Pointer(name)), uintptr(unsafe.Pointer(name)), 0, 0, 0, 0, 0, 0, 0, instance, 0)
	if h == 0 {
		return Window{}, fmt.Errorf("the window: %w", err)
	}
	anew, _, _ := registerWindowMsg.Call(uintptr(unsafe.Pointer(utf16("TaskbarCreated"))))
	return Window{Handle: syscall.Handle(h), TrayMadeAnew: uint32(anew)}, nil
}

// Default is Windows' own answer to a message.
func Default(hwnd syscall.Handle, msg uint32, w, l uintptr) uintptr {
	r, _, _ := defWindowProc.Call(uintptr(hwnd), uintptr(msg), w, l)
	return r
}

// Loop hands the thread's messages on until Quit.
func Loop() {
	var m message
	for {
		r, _, _ := getMessage.Call(uintptr(unsafe.Pointer(&m)), 0, 0, 0)
		if int32(r) <= 0 {
			return
		}
		translateMessage.Call(uintptr(unsafe.Pointer(&m)))
		dispatchMessage.Call(uintptr(unsafe.Pointer(&m)))
	}
}

// Quit ends Loop.
func Quit() { postQuitMessage.Call(0) }

// Destroy takes a window away.
func Destroy(hwnd syscall.Handle) { destroyWindow.Call(uintptr(hwnd)) }

// Post leaves a message for a window, of this program or of another.
func Post(hwnd syscall.Handle, msg uint32, w, l uintptr) error {
	r, _, err := postMessage.Call(uintptr(hwnd), uintptr(msg), w, l)
	return failed("a message", r, err)
}

// Find is the window of that class, of whichever program made it, or none.
func Find(class string) syscall.Handle {
	h, _, _ := findWindow.Call(uintptr(unsafe.Pointer(utf16(class))), 0)
	return syscall.Handle(h)
}

// icon is the program's own picture, at the size a tray's mark has: the one
// the build linked in. A program built without it shows Windows' own picture
// of a program.
func icon() syscall.Handle {
	const smallWidth, smallHeight, imageIcon = 49, 50, 1
	instance, _, _ := getModuleHandle.Call(0)
	width, _, _ := getSystemMetrics.Call(smallWidth)
	height, _, _ := getSystemMetrics.Call(smallHeight)
	if h, _, _ := loadImage.Call(instance, 1, imageIcon, width, height, 0); h != 0 {
		return syscall.Handle(h)
	}
	h, _, _ := loadIcon.Call(0, 32512)
	return syscall.Handle(h)
}

func mark(hwnd syscall.Handle, callback uint32, tip string) notifyIconData {
	d := notifyIconData{hwnd: hwnd, id: 1, flags: nifMsg | nifIcon | nifTip, callbackMessage: callback, icon: icon()}
	d.size = uint32(unsafe.Sizeof(d))
	said := syscall.StringToUTF16(tip)
	if len(said) > len(d.tip) {
		said = append(said[:len(d.tip)-1], 0)
	}
	copy(d.tip[:], said)
	return d
}

// AddMark puts the app's mark into the tray; what is done to it is sent to
// the window as the callback's message.
func AddMark(hwnd syscall.Handle, callback uint32, tip string) error {
	d := mark(hwnd, callback, tip)
	r, _, err := shellNotifyIcon.Call(nimAdd, uintptr(unsafe.Pointer(&d)))
	return failed("the tray's mark", r, err)
}

// RemoveMark takes the mark out of the tray.
func RemoveMark(hwnd syscall.Handle) {
	d := mark(hwnd, 0, "")
	shellNotifyIcon.Call(nimDelete, uintptr(unsafe.Pointer(&d)))
}

// MenuLine is a line of the mark's menu.
type MenuLine struct {
	Title   string
	Says    bool // a line that says something and cannot be chosen
	Checked bool
	Between bool // a line between two groups
}

// Menu shows the menu at the pointer and gives the place of the chosen line
// among the lines, or -1 where none was chosen.
func Menu(hwnd syscall.Handle, lines []MenuLine) int {
	menu, _, _ := createPopupMenu.Call()
	if menu == 0 {
		return -1
	}
	defer destroyMenu.Call(menu)
	const greyed, checked, between = 0x1, 0x8, 0x800
	for i, line := range lines {
		var flags uintptr
		if line.Between {
			flags = between
		}
		if line.Says {
			flags |= greyed
		}
		if line.Checked {
			flags |= checked
		}
		appendMenu.Call(menu, flags, uintptr(i+1), uintptr(unsafe.Pointer(utf16(line.Title))))
	}
	var at point
	getCursorPos.Call(uintptr(unsafe.Pointer(&at)))
	// Without this a menu of a window nobody sees does not go away when
	// its person clicks elsewhere.
	setForegroundWindow.Call(uintptr(hwnd))
	const returnChosen, rightButton = 0x0100, 0x0002
	chosen, _, _ := trackPopupMenu.Call(menu, returnChosen|rightButton, uintptr(at.x), uintptr(at.y), 0, uintptr(hwnd), 0)
	return int(chosen) - 1
}

// Ask is a question in Windows' plainest window, and whether it was
// answered yes.
func Ask(title, text string) bool {
	const yesNo, question, yes = 0x4, 0x20, 6
	r, _, _ := messageBox.Call(0, uintptr(unsafe.Pointer(utf16(text))), uintptr(unsafe.Pointer(utf16(title))), yesNo|question)
	return r == yes
}

// Tell says something in the same window, and waits until it was read.
func Tell(title, text string) {
	const information = 0x40
	messageBox.Call(0, uintptr(unsafe.Pointer(utf16(text))), uintptr(unsafe.Pointer(utf16(title))), information)
}

// Open hands a thing to Windows to open as its person would: an address to
// the browser, a file to what reads it.
func Open(what string) error {
	const shown = 1
	r, _, err := shellExecute.Call(0, uintptr(unsafe.Pointer(utf16("open"))), uintptr(unsafe.Pointer(utf16(what))), 0, 0, shown)
	if r > 32 {
		return nil
	}
	return fmt.Errorf("to open: %w", err)
}

type shellExecuteInfo struct {
	size       uint32
	mask       uint32
	hwnd       syscall.Handle
	verb       *uint16
	file       *uint16
	parameters *uint16
	directory  *uint16
	show       int32
	instApp    syscall.Handle
	idList     uintptr
	class      *uint16
	keyClass   syscall.Handle
	hotKey     uint32
	icon       syscall.Handle
	process    syscall.Handle
}

// ErrNotLet is that no administrator let the program run: the question was
// answered no, or nobody on the machine could answer it.
var ErrNotLet = errors.New("no administrator let it")

// AsAdministrator runs a program with one word, as an administrator, which
// Windows asks its person for; it waits until the program is over and gives
// what it ended with.
func AsAdministrator(program, word string, wait time.Duration) (int, error) {
	const keepProcess, noWindowOfItsOwn, hidden = 0x40, 0x8000, 0
	info := shellExecuteInfo{mask: keepProcess | noWindowOfItsOwn, verb: utf16("runas"), file: utf16(program), parameters: utf16(word), show: hidden}
	info.size = uint32(unsafe.Sizeof(info))
	if r, _, err := shellExecuteEx.Call(uintptr(unsafe.Pointer(&info))); r == 0 {
		if err == errCancelled {
			return 0, ErrNotLet
		}
		return 0, fmt.Errorf("as an administrator: %w", err)
	}
	if info.process == 0 {
		return 0, errors.New("as an administrator: Windows named no program")
	}
	defer syscall.CloseHandle(info.process)
	if event, err := syscall.WaitForSingleObject(info.process, uint32(wait.Milliseconds())); err != nil || event != syscall.WAIT_OBJECT_0 {
		return 0, errors.New("as an administrator: it did not end in its time")
	}
	var code uint32
	if r, _, err := getExitCodeProcess.Call(uintptr(info.process), uintptr(unsafe.Pointer(&code))); r == 0 {
		return 0, fmt.Errorf("as an administrator: %w", err)
	}
	return int(code), nil
}

// Elevated says whether this program runs with an administrator's rights.
func Elevated() bool {
	token, err := syscall.OpenCurrentProcessToken()
	if err != nil {
		return false
	}
	defer token.Close()
	var elevation, n uint32
	const tokenElevation = 20
	if err := syscall.GetTokenInformation(token, tokenElevation, (*byte)(unsafe.Pointer(&elevation)), 4, &n); err != nil {
		return false
	}
	return elevation != 0
}

// The registry, the person's own half of it and no other: an install writes
// nothing that is anybody else's.

func key(path string) (syscall.Handle, error) {
	var h syscall.Handle
	r, _, _ := regCreateKeyEx.Call(hkeyCurrentUser, uintptr(unsafe.Pointer(utf16(path))), 0, 0, 0, keyWrite, 0, uintptr(unsafe.Pointer(&h)), 0)
	if r != 0 {
		return 0, syscall.Errno(r)
	}
	return h, nil
}

// SetText writes a value of text.
func SetText(path, name, value string) error {
	h, err := key(path)
	if err != nil {
		return err
	}
	defer syscall.RegCloseKey(h)
	data := syscall.StringToUTF16(value)
	if r, _, _ := regSetValueEx.Call(uintptr(h), uintptr(unsafe.Pointer(utf16(name))), 0, regSZ, uintptr(unsafe.Pointer(&data[0])), uintptr(len(data)*2)); r != 0 {
		return syscall.Errno(r)
	}
	return nil
}

// SetNumber writes a value that is a number.
func SetNumber(path, name string, value uint32) error {
	h, err := key(path)
	if err != nil {
		return err
	}
	defer syscall.RegCloseKey(h)
	if r, _, _ := regSetValueEx.Call(uintptr(h), uintptr(unsafe.Pointer(utf16(name))), 0, regDWORD, uintptr(unsafe.Pointer(&value)), 4); r != 0 {
		return syscall.Errno(r)
	}
	return nil
}

// Text reads a value of text, and says whether it is there.
func Text(path, name string) (string, bool) {
	var h syscall.Handle
	if err := syscall.RegOpenKeyEx(hkeyCurrentUser, utf16(path), 0, keyRead, &h); err != nil {
		return "", false
	}
	defer syscall.RegCloseKey(h)
	var kind, size uint32
	data := make([]uint16, 1024)
	size = uint32(len(data) * 2)
	if err := syscall.RegQueryValueEx(h, utf16(name), nil, &kind, (*byte)(unsafe.Pointer(&data[0])), &size); err != nil || kind != regSZ {
		return "", false
	}
	return syscall.UTF16ToString(data[:size/2]), true
}

// Number reads a value that is a number, and says whether it is there.
func Number(path, name string) (uint32, bool) {
	var h syscall.Handle
	if err := syscall.RegOpenKeyEx(hkeyCurrentUser, utf16(path), 0, keyRead, &h); err != nil {
		return 0, false
	}
	defer syscall.RegCloseKey(h)
	var kind, value uint32
	size := uint32(4)
	if err := syscall.RegQueryValueEx(h, utf16(name), nil, &kind, (*byte)(unsafe.Pointer(&value)), &size); err != nil || kind != regDWORD {
		return 0, false
	}
	return value, true
}

// DeleteValue takes one value out; one that is not there is out already.
func DeleteValue(path, name string) error {
	h, err := key(path)
	if err != nil {
		return err
	}
	defer syscall.RegCloseKey(h)
	if r, _, _ := regDeleteValue.Call(uintptr(h), uintptr(unsafe.Pointer(utf16(name)))); r != 0 && syscall.Errno(r) != errNotFound {
		return syscall.Errno(r)
	}
	return nil
}

// DeleteKey takes a key out, with all under it; one that is not there is
// out already.
func DeleteKey(path string) error {
	name := uintptr(unsafe.Pointer(utf16(path)))
	if r, _, _ := regDeleteTree.Call(hkeyCurrentUser, name); r != 0 && syscall.Errno(r) != errNotFound {
		return syscall.Errno(r)
	}
	if r, _, _ := regDeleteKey.Call(hkeyCurrentUser, name); r != 0 && syscall.Errno(r) != errNotFound {
		return syscall.Errno(r)
	}
	return nil
}

type guid struct {
	a    uint32
	b, c uint16
	d    [8]byte
}

var (
	classShellLink = guid{0x00021401, 0, 0, [8]byte{0xC0, 0, 0, 0, 0, 0, 0, 0x46}}
	shellLinkW     = guid{0x000214F9, 0, 0, [8]byte{0xC0, 0, 0, 0, 0, 0, 0, 0x46}}
	persistFile    = guid{0x0000010B, 0, 0, [8]byte{0xC0, 0, 0, 0, 0, 0, 0, 0x46}}
)

// method calls the nth method of an object of Windows' own, as the object's
// table of them has it.
//
// An argument may be an address written as a number, and Go keeps nothing
// where it is for a number's sake: a goroutine's stack is moved when it
// grows, and what an address named is then somewhere else, so that Windows
// writes where nothing reads. The line below has the compiler keep what such
// an argument names off the stack, and alive, for the length of the call, as
// Go's own calls of a system do.
//
//go:uintptrescapes
func method(object unsafe.Pointer, n int, args ...uintptr) error {
	table := *(*unsafe.Pointer)(object)
	call := *(*uintptr)(unsafe.Add(table, uintptr(n)*unsafe.Sizeof(uintptr(0))))
	if r, _, _ := syscall.SyscallN(call, append([]uintptr{uintptr(object)}, args...)...); int32(r) < 0 {
		return fmt.Errorf("Windows' answer %#x", uint32(r))
	}
	return nil
}

// Shortcut writes a line of the Start menu: a file that names a program,
// which Windows' shell writes in its own form.
func Shortcut(at, program, says string) error {
	// The numbers are the places of the methods in the shell's own tables
	// (IUnknown, IShellLinkW, IPersistFile).
	const queryInterface, release, save, setDescription, setPath = 0, 2, 6, 7, 20
	const apartment, inProcess = 0x2, 0x1
	// The shell's objects belong to the thread that asked for them.
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	if r, _, _ := coInitializeEx.Call(0, apartment); int32(r) < 0 {
		return fmt.Errorf("the shell's objects: Windows' answer %#x", uint32(r))
	}
	defer coUninitialize.Call()
	var link, file unsafe.Pointer
	if r, _, _ := coCreateInstance.Call(uintptr(unsafe.Pointer(&classShellLink)), 0, inProcess, uintptr(unsafe.Pointer(&shellLinkW)), uintptr(unsafe.Pointer(&link))); int32(r) < 0 || link == nil {
		return fmt.Errorf("a shortcut: Windows' answer %#x", uint32(r))
	}
	defer method(link, release)
	if err := method(link, setPath, uintptr(unsafe.Pointer(utf16(program)))); err != nil {
		return err
	}
	if err := method(link, setDescription, uintptr(unsafe.Pointer(utf16(says)))); err != nil {
		return err
	}
	if err := method(link, queryInterface, uintptr(unsafe.Pointer(&persistFile)), uintptr(unsafe.Pointer(&file))); err != nil || file == nil {
		return fmt.Errorf("a shortcut's file: %v", err)
	}
	defer method(file, release)
	return method(file, save, uintptr(unsafe.Pointer(utf16(at))), 1)
}
