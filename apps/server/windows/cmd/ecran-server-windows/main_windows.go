//go:build windows

// The app that starts Ecran's server on Windows, and its own setup: one
// program. Opened from the folder it is installed into, it is a mark in the
// tray that starts the server beside it; opened from anywhere else, it asks
// whether to install itself, and does (docs/spec/on-windows.md).
//
// This file is the wiring and decides nothing: what a line of the server's
// means, how the server stands, what the menu says and what an install
// writes are the package piece; Windows' own calls are the package win.
package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sync"
	"syscall"
	"time"

	"ecran.live/server-windows/internal/child"
	"ecran.live/server-windows/internal/inside"
	"ecran.live/server-windows/internal/piece"
	"ecran.live/server-windows/internal/win"
)

const (
	// class names the app's window, by which another of it finds the one
	// that runs; held names the one that runs to Windows.
	class    = piece.Identifier
	held     = `Local\` + piece.Identifier
	callback = win.WMApp + 1
	// asked is how long an administrator has to answer.
	asked = 2 * time.Minute
	// leaving is how long the one that runs is given to end.
	leaving = 25 * time.Second
)

func main() {
	word := ""
	if len(os.Args) > 1 {
		word = os.Args[1]
	}
	self, err := os.Executable()
	if err != nil {
		os.Exit(1)
	}
	// As an administrator the app does one thing, and takes no word for it
	// from whoever started it: the firewall is told of the server that
	// stands beside this very program.
	switch word {
	case piece.WordRule:
		os.Exit(firewall(self, true))
	case piece.WordUnrule:
		os.Exit(firewall(self, false))
	}
	places, known := piece.PlacesOf(os.Getenv("LOCALAPPDATA"), os.Getenv("APPDATA"))
	if !known {
		win.Tell(piece.Name, "Windows did not say where your own programs are kept, so Ecran Server can be neither installed nor run.")
		os.Exit(1)
	}
	installed := piece.SameFile(self, places.Piece)
	switch {
	case word == piece.WordUninstall && installed:
		os.Exit(uninstall(places))
	case word == piece.WordInstall && !installed:
		os.Exit(install(places, self, false))
	case word != "":
		os.Exit(2)
	case installed:
		run(places)
	default:
		os.Exit(install(places, self, true))
	}
}

// firewall is the app as an administrator: every rule that names the server
// beside it is taken out, and, to let devices in, one is added.
func firewall(self string, let bool) int {
	server := filepath.Join(filepath.Dir(self), piece.ServerName)
	if info, err := os.Stat(server); err != nil || !info.Mode().IsRegular() {
		return 3
	}
	system, err := win.SystemDirectory()
	if err != nil {
		return 3
	}
	tool := filepath.Join(system, "netsh.exe")
	tell := func(args []string) error {
		cmd := exec.Command(tool, append([]string{"advfirewall", "firewall"}, args...)...)
		cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: win.CreateNoWindow}
		return cmd.Run()
	}
	out, in := piece.Rule(server)
	for _, args := range out {
		// Where no rule names the program the tool says so as a failure.
		tell(args)
	}
	if !let {
		return 0
	}
	if tell(in) != nil {
		return 1
	}
	return 0
}

// install installs the app for the person who opened it: its two programs
// into that person's own folder, a line in the Start menu and one in the
// system's list of what is installed, opened at sign-in; and, on one
// administrator's word, the firewall's rule. With nobody to ask, it asks and
// tells nothing in a window.
func install(places piece.Places, self string, ask bool) int {
	tell := func(text string) {
		if ask {
			win.Tell(piece.Name, text)
		}
	}
	if len(inside.Server) == 0 {
		tell("This build of Ecran Server has no server inside it, and installs nothing. A release's setup has one.")
		return 1
	}
	older, again := win.Text(piece.ListKey, "DisplayVersion")
	if ask {
		question := "Install Ecran Server " + piece.Version + " for you on this PC?"
		if again {
			question = "Install Ecran Server " + piece.Version + " for you on this PC, in place of version " + older + "?"
		}
		if !win.Ask(piece.Name, question+"\n\nIt starts when you sign in to Windows and runs while you are signed in. Nothing is installed for anybody else.") {
			return 0
		}
	}
	// Windows writes over no program that runs: the one that runs is ended
	// first, and its server with it.
	if !ended() {
		tell("Ecran Server is running and did not end. Quit it from its mark in the tray, and open the setup again.")
		return 1
	}
	failed := func(err error) int {
		tell("Ecran Server could not be installed: " + err.Error())
		return 1
	}
	for _, folder := range []string{places.Programs, places.Records} {
		if err := os.MkdirAll(folder, 0o700); err != nil {
			return failed(err)
		}
	}
	if err := copyFile(self, places.Piece); err != nil {
		return failed(err)
	}
	if err := os.WriteFile(places.Server, inside.Server, 0o755); err != nil {
		return failed(err)
	}
	text, numbers := piece.Listed(places, piece.Version, len(inside.Server))
	for _, value := range text {
		if err := win.SetText(piece.ListKey, value[0], value[1]); err != nil {
			return failed(err)
		}
	}
	for _, value := range numbers {
		if err := win.SetNumber(piece.ListKey, value[0].(string), value[1].(uint32)); err != nil {
			return failed(err)
		}
	}
	// Whoever switched "Open at sign-in" off keeps it off through a newer
	// version.
	if !again {
		if err := win.SetText(piece.RunKey, piece.Name, piece.AtSignIn(places)); err != nil {
			return failed(err)
		}
	}
	// The Start menu's line is a help, and its failing fails nothing.
	os.MkdirAll(filepath.Dir(places.Shortcut), 0o700)
	win.Shortcut(places.Shortcut, places.Piece, "Starts Ecran's server and shows how it stands")

	// The firewall's rule before the server first listens: Windows then
	// asks nothing and writes no rule of its own against the server.
	let := true
	if n, _ := win.Number(piece.ListKey, piece.RuleKept); n != 1 {
		let = reach(places)
	}
	said := "Ecran Server is installed.\n\nIts mark is in the tray, at the right end of the taskbar. Windows keeps a new mark behind the small arrow there."
	if !again {
		said += "\n\nYour browser opens next, to make this server yours."
	}
	if !let {
		said += "\n\nNo administrator let Windows' firewall be told of the server, so the devices of your home may not find it. \"Let devices reach this server\", in the mark's menu, asks again."
	}
	tell(said)
	if err := exec.Command(places.Piece).Start(); err != nil {
		return failed(err)
	}
	return 0
}

// reach asks an administrator for the firewall's rule, and keeps that it
// was let.
func reach(places piece.Places) bool {
	code, err := win.AsAdministrator(places.Piece, piece.WordRule, asked)
	if err != nil || code != 0 {
		return false
	}
	win.SetNumber(piece.ListKey, piece.RuleKept, 1)
	return true
}

// ended asks the app that runs to end, and says whether none runs now.
func ended() bool {
	if running := win.Find(class); running != 0 {
		win.Post(running, win.WMClose, 0, 0)
	}
	for until := time.Now().Add(leaving); win.Runs(held); time.Sleep(100 * time.Millisecond) {
		if time.Now().After(until) {
			return false
		}
	}
	return true
}

func copyFile(from, to string) error {
	if piece.SameFile(from, to) {
		return nil
	}
	bytes, err := os.ReadFile(from)
	if err != nil {
		return err
	}
	return os.WriteFile(to, bytes, 0o755)
}

// uninstall takes away what install made, and leaves the records: it is
// what the system's list of what is installed runs.
func uninstall(places piece.Places) int {
	if !ended() {
		return 1
	}
	win.DeleteValue(piece.RunKey, piece.Name)
	os.Remove(places.Shortcut)
	if n, _ := win.Number(piece.ListKey, piece.RuleKept); n == 1 {
		win.AsAdministrator(places.Piece, piece.WordUnrule, asked)
	}
	win.DeleteKey(piece.ListKey)
	system, err := win.SystemDirectory()
	if err != nil {
		return 1
	}
	if line, ok := piece.Removal(system, places); ok {
		shell := exec.Command(filepath.Join(system, "cmd.exe"))
		shell.Dir = system
		shell.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: win.CreateNoWindow, CmdLine: line}
		shell.Start()
	}
	return 0
}

// app is the mark in the tray and the server under it.
type app struct {
	places piece.Places
	window win.Window
	server *child.Server

	mu       sync.Mutex
	standing piece.Standing
	written  *piece.Written
	here     string
	// word is a first start's word, from the line that has it to the line
	// that says where the server is opened: then it is in the address
	// handed to the browser, and here no more.
	word string
	// installing is that the setup of a newer version was started: it ends
	// this app, and is not started a second time.
	installing bool
}

func run(places piece.Places) {
	// A window's messages come to the thread that made it.
	runtime.LockOSThread()
	// One app, one server: a second one opened beside the first ends
	// itself before it looks.
	if !win.OnlyOne(held) {
		return
	}
	together := win.DieTogether()
	a := &app{places: places, here: piece.Here, written: piece.NewWritten(places.Log)}
	a.server = child.New(places.Server, piece.Environment(places.Records, os.Getenv("USERPROFILE")), child.Patience)
	a.server.Heard, a.server.Over = a.heard, a.over
	window, err := win.NewWindow(class, a.message)
	if err != nil {
		win.Tell(piece.Name, "Ecran Server could not start: "+err.Error())
		os.Exit(1)
	}
	a.window = window
	// Where the tray is not there yet, the mark is added when it is.
	win.AddMark(window.Handle, callback, piece.Name)
	if err := os.MkdirAll(places.Records, 0o700); err != nil {
		a.mu.Lock()
		a.standing.Heard(piece.Said{Kind: piece.Refused, Text: "the folder for its records could not be made"})
		a.standing.Over(false)
		a.mu.Unlock()
	} else {
		a.start()
		if together != nil {
			a.mu.Lock()
			a.written.KeepText("Ecran Server: should this app be ended by force, its server runs on (" + together.Error() + ")")
			a.mu.Unlock()
		}
	}
	win.Loop()
	a.server.Stop()
	a.mu.Lock()
	a.written.Close()
	a.mu.Unlock()
}

// message is given everything Windows tells the app's window.
func (a *app) message(hwnd syscall.Handle, msg uint32, w, l uintptr) uintptr {
	switch {
	case msg == callback && (uint32(l) == win.WMRButtonUp || uint32(l) == win.WMLButtonUp):
		a.menu()
		return 0
	case msg == win.WMClose:
		win.Destroy(hwnd)
		return 0
	case msg == win.WMEndSession && w != 0:
		// The person signs out, or the machine goes down.
		a.server.Stop()
		return 0
	case msg == win.WMDestroy:
		win.RemoveMark(hwnd)
		win.Quit()
		return 0
	case msg != 0 && msg == a.window.TrayMadeAnew:
		win.AddMark(hwnd, callback, piece.Name)
		return 0
	}
	return win.Default(hwnd, msg, w, l)
}

func (a *app) start() {
	a.mu.Lock()
	if a.server.Runs() {
		a.mu.Unlock()
		return
	}
	a.written.Begin()
	a.word, a.here = "", piece.Here
	a.standing.Started()
	a.mu.Unlock()
	if err := a.server.Start(); err != nil {
		a.mu.Lock()
		a.standing.Heard(piece.Said{Kind: piece.Refused, Text: "the app could not start the server that is beside it"})
		a.standing.Over(false)
		a.mu.Unlock()
	}
}

func (a *app) heard(line piece.Line) {
	a.mu.Lock()
	a.written.Keep(line)
	open, install := "", ""
	switch line.Said.Kind {
	case piece.Install:
		// The owner's word at the server's page, passed on: only of the
		// version the server said it fetched, since this start.
		if line.Said.Text == a.standing.Fetched {
			install = line.Said.Text
		}
	case piece.Word:
		a.word = line.Said.Text
	case piece.OpensAt:
		a.here = line.Said.Text
		if a.word != "" {
			open = piece.PageWithWord(a.here, a.word)
			a.word = ""
		}
	}
	a.standing.Heard(line.Said)
	a.mu.Unlock()
	if open != "" {
		win.Open(open)
	}
	if install != "" {
		// Asked at the page, where it was said what an install ends.
		go a.install(install, false)
	}
}

// install installs the newer version the server fetched: its setup is
// started with the word that installs with nobody asked, outside the job
// this app's programs end in, since the setup ends this app and goes on.
// The setup is the file in the folder this app named, under the name this
// app wrote, and of what the server said only a version newer than this
// app's own: the server held the file to the project's signed list before
// it said so.
func (a *app) install(version string, ask bool) {
	say := func(text string) {
		if ask {
			win.Tell(piece.Name, text)
			return
		}
		a.mu.Lock()
		a.written.KeepText("Ecran Server: " + text)
		a.mu.Unlock()
	}
	setup, known := piece.Setup(a.places, version, piece.Version, runtime.GOARCH)
	if known {
		info, err := os.Stat(setup)
		known = err == nil && info.Mode().IsRegular()
	}
	if !known {
		say("Version " + version + " is not there to install: the server's page says how it stands.")
		return
	}
	if ask && !win.Ask(piece.Name, "Install Ecran Server "+version+" now?\n\nThe server stops for a moment and starts again as the newer version. Whatever plays from it now is cut.") {
		return
	}
	a.mu.Lock()
	if a.installing {
		a.mu.Unlock()
		return
	}
	a.installing = true
	a.mu.Unlock()
	if err := startApart(setup, piece.WordInstall); err != nil {
		a.mu.Lock()
		a.installing = false
		a.mu.Unlock()
		say("Version " + version + " could not be installed: its setup did not start.")
	}
}

// startApart starts a program with one word, outside the job this app is
// in: what is started so is not ended with the app. Where Windows does not
// let a program out of a job, it is started in it, and says so by ending
// with the app.
func startApart(program, word string) error {
	apart := exec.Command(program, word)
	apart.SysProcAttr = &syscall.SysProcAttr{CreationFlags: win.CreateBreakawayFromJob}
	if err := apart.Start(); err == nil {
		return nil
	}
	return exec.Command(program, word).Start()
}

func (a *app) over(stopped bool) {
	a.mu.Lock()
	a.standing.Over(stopped)
	a.mu.Unlock()
}

// menu is built anew each time it is opened, from how the server stands
// then.
func (a *app) menu() {
	a.mu.Lock()
	_, a.standing.AtSignIn = win.Text(piece.RunKey, piece.Name)
	face, here := piece.Face(a.standing), a.here
	a.mu.Unlock()
	lines := make([]win.MenuLine, len(face))
	for i, item := range face {
		lines[i] = win.MenuLine{Title: item.Title, Says: item.Does == piece.Says && !item.Between, Checked: item.Checked, Between: item.Between}
	}
	chosen := win.Menu(a.window.Handle, lines)
	if chosen < 0 || chosen >= len(face) {
		return
	}
	switch face[chosen].Does {
	case piece.OpenPage:
		win.Open(here)
	case piece.OpenVersion:
		win.Open(piece.Page(here, "server"))
	case piece.InstallNewer:
		a.mu.Lock()
		version := a.standing.Fetched
		a.mu.Unlock()
		go a.install(version, true)
	case piece.Start:
		go a.start()
	case piece.Stop:
		go a.server.Stop()
	case piece.TurnAtSignIn:
		if face[chosen].Checked {
			win.DeleteValue(piece.RunKey, piece.Name)
		} else {
			win.SetText(piece.RunKey, piece.Name, piece.AtSignIn(a.places))
		}
	case piece.Reach:
		go func() {
			if reach(a.places) {
				win.Tell(piece.Name, "Windows' firewall now lets the devices of your home reach this server.")
			} else {
				win.Tell(piece.Name, "Windows' firewall was not told of the server: no administrator let it.")
			}
		}()
	case piece.ShowWritten:
		win.Open(a.places.Log)
	case piece.Quit:
		win.Post(a.window.Handle, win.WMClose, 0, 0)
	}
}
