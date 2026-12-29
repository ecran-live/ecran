// The program ecran-stage: a server to try an app against, for an app's
// end-to-end spec, for the tests that hold an app's ways to a server
// against one, and for a look by hand. It starts the real server, with
// records of its own in a folder that is thrown away, a catalogue that is a
// stand-in where the server was built for a stage (-tags stage: made-up
// words and drawn pictures, and nobody asked) and none otherwise, and a collection of
// one made-up film and two made-up episodes (test pictures, a tick of
// sound a second), and the stand-in plugin
// beside it; makes the server's owner; turns the plugin on; and from
// then on types a pairing's code for whoever asks it to, as the owner
// would at the server's own page.
//
//	ecran-stage [-server ecran-server] [-standin ecran-standin] [-until-input-ends] [-no-owner] <a folder>
//
// The two programs are looked for beside this one unless they are named.
// Everything listens on this machine alone, on ports the system gives,
// so that a stage announces nothing and two stages do not meet. Its
// first line says where it is, as JSON:
//
//	{"server":"127.0.0.1:50123","control":"127.0.0.1:50125","password":"…"}
//
// The password is the owner's, made anew at each start, for whoever
// wants to sign in at the server's page. The controls are GETs of the
// second address:
//
//	/pair?code=12345678    the owner types a device's code; the answer is the server's status
//	/people                the owner opens the page that names who is kept; the answer is that page
//	/end                   the stage ends
//
// With -no-owner it makes no owner and turns nothing on: the server is
// left at its first start, for whoever tries an app's way of making a
// server theirs. Its first line then says the first start's word in the
// password's place, which is taken for the server's own ten minutes, and
// the one control is /end:
//
//	{"server":"127.0.0.1:50123","control":"127.0.0.1:50125","word":"…"}
//
// It ends when it is told to, when the server ends, on an interrupt,
// and with -until-input-ends when its input closes: a spec that starts
// it holds that pipe, and the stage goes when the spec does. Whatever
// ends it, it takes the two programs with it.
//
// No part of the server, and in no release.
package main

import (
	"bufio"
	"context"
	"crypto/rand"
	_ "embed"
	"encoding/base32"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/cookiejar"
	"net/url"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"sync/atomic"
	"syscall"
	"time"
)

// The film of the stage's collection: a test picture that counts its
// seconds, three minutes of it, with a tick to be heard at each. It is
// that long so that an app has a middle of it to leave it in: a film
// left in its first half minute or its last minute is not taken up
// again. It has a whole picture every two seconds, as a file that is
// watched has: a player's jump lands on one, so that a jump of ten
// seconds in it is ten to twelve.
// The server knows a file by the IMDb id in its name, and this
// one is given the name of a film that is out of copyright.
//
//go:embed film.mkv
var film []byte

const filmName = "Night of the Living Dead (1968) [tt0063350].mkv"

// The two episodes of the stage's collection, the first and the second
// of a series' first season: a test picture each in a colour of its own,
// two minutes of it, with a tick a second at a pitch of its own. Each
// names its parts in chapters as a file from a disc does, so that an app
// has an intro to go past and credits to offer the next episode in:
//
//	0:00 Cold open    0:05 Intro    0:25 Episode    1:40 Credits
//
// The server knows an episode by `S01E01` in its file's name under a
// folder that carries its series' id, and these are given the name of a
// series that is told as one out of copyright, and that a catalogue
// lists with its episodes.
//
//go:embed episode-1.mkv
var firstEpisode []byte

//go:embed episode-2.mkv
var secondEpisode []byte

const (
	seriesFolder      = "Sherlock Holmes (1954) [tt0046642]"
	firstEpisodeName  = "Sherlock Holmes - S01E01.mkv"
	secondEpisodeName = "Sherlock Holmes - S01E02.mkv"
)

// What a server built for a stage says as it starts: its catalogue is a
// stand-in that asks nobody. A stage gives a key only to a server that said
// so: a server as it is released would ask the internet with it, and a
// stage's server, which was given no key, asks nobody.
const standsIn = "the catalogue of this build is a stand-in"

// catalogueKey is the key a stage gives the stand-in catalogue: a made-up
// word, which the stand-in takes as it takes any.
const catalogueKey = "a-made-up-catalogue-key-0123456789"

// What the server says once, at a first start: the word that makes its owner.
var firstWord = regexp.MustCompile(`\b(?:[A-Z2-7]{4}-){7}[A-Z2-7]{4}\b`)

func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "ecran-stage:", err)
		os.Exit(1)
	}
}

// Where a stage is, as its first line says it.
type where struct {
	Server  string `json:"server"`
	Control string `json:"control"`
	// Password is the owner's, where the stage made one.
	Password string `json:"password,omitempty"`
	// Word is the first start's, where the stage made no owner.
	Word string `json:"word,omitempty"`
}

func run(args []string, input io.Reader, output io.Writer) error {
	flags := flag.NewFlagSet("ecran-stage", flag.ContinueOnError)
	server := flags.String("server", beside("ecran-server"), "the server's program")
	standin := flags.String("standin", beside("ecran-standin"), "the stand-in plugin's program")
	untilInputEnds := flags.Bool("until-input-ends", false, "end when the input closes")
	noOwner := flags.Bool("no-owner", false, "make no owner: the server is left at its first start, and the first line says its word")
	if err := flags.Parse(args); err != nil {
		return err
	}
	if flags.NArg() != 1 {
		return errors.New("one argument: a folder for the stage's records, which is thrown away after")
	}
	folder, err := filepath.Abs(flags.Arg(0))
	if err != nil {
		return err
	}
	season := filepath.Join(folder, "collection", seriesFolder, "Season 01")
	for _, part := range []string{filepath.Join(folder, "data"), filepath.Join(folder, "keys"), season} {
		if err := os.MkdirAll(part, 0o700); err != nil {
			return err
		}
	}
	// A stage begins at a first start, whatever the folder held before.
	if err := empty(filepath.Join(folder, "data")); err != nil {
		return err
	}
	// The collection's row has the title with the newest file first, and
	// a spec plays what an app shows first: the series is the newest at
	// every start, by the hour each file is given, the film's a minute
	// before the episodes'.
	written := time.Now()
	for _, file := range []struct {
		name    string
		bytes   []byte
		changed time.Time
	}{
		{filepath.Join(folder, "collection", filmName), film, written.Add(-2 * time.Minute)},
		{filepath.Join(season, firstEpisodeName), firstEpisode, written.Add(-time.Minute)},
		{filepath.Join(season, secondEpisodeName), secondEpisode, written},
	} {
		if err := os.WriteFile(file.name, file.bytes, 0o600); err != nil {
			return err
		}
		if err := os.Chtimes(file.name, file.changed, file.changed); err != nil {
			return err
		}
	}
	keyFile := filepath.Join(folder, "keys", "media")
	if err := os.WriteFile(keyFile, []byte("a-key-for-the-stage-and-nothing-else\n"), 0o600); err != nil {
		return err
	}
	password, err := made()
	if err != nil {
		return err
	}
	ports, err := free(3)
	if err != nil {
		return err
	}
	at := where{Server: ports[0], Control: ports[2], Password: password}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	ctx, end := context.WithCancel(ctx)
	defer end()

	plugin := exec.CommandContext(ctx, *standin, "-key-file", keyFile, "-listen", ports[1])
	plugin.Stderr = io.Discard
	if err := plugin.Start(); err != nil {
		return fmt.Errorf("the stand-in plugin: %w", err)
	}
	defer wait(plugin)

	program := exec.CommandContext(ctx, *server)
	// The server is told what a stage is, and nothing it was itself started with.
	program.Env = []string{
		"ECRAN_DATA_DIR=" + filepath.Join(folder, "data"),
		"ECRAN_LISTEN=" + at.Server,
		"ECRAN_COLLECTION=" + filepath.Join(folder, "collection"),
		"ECRAN_PLUGINS=media=http://" + ports[1],
		"ECRAN_PLUGIN_KEYS=" + filepath.Join(folder, "keys"),
		"ECRAN_NAME=Ecran on a stage",
		"ECRAN_ANNOUNCE=off",
		"ECRAN_UPDATES=off",
	}
	if runtime.GOOS == "windows" {
		// Windows starts no program that is told nothing of the system.
		program.Env = append(program.Env, "SystemRoot="+os.Getenv("SystemRoot"))
	}
	said, err := program.StdoutPipe()
	if err != nil {
		return err
	}
	program.Stderr = program.Stdout
	if err := program.Start(); err != nil {
		return fmt.Errorf("the server: %w", err)
	}
	defer wait(program)
	ended := make(chan error, 1)
	words := make(chan string, 1)
	var standIn atomic.Bool
	go func() {
		lines := bufio.NewScanner(said)
		var last string
		for lines.Scan() {
			last = lines.Text()
			if strings.Contains(last, standsIn) {
				standIn.Store(true)
			}
			if word := firstWord.FindString(last); word != "" {
				select {
				case words <- word:
				default:
				}
			}
		}
		ended <- fmt.Errorf("the server ended: %s", last)
	}()

	var word string
	select {
	case word = <-words:
	case err := <-ended:
		return err
	case <-time.After(30 * time.Second):
		return errors.New("the server said no first start's word in half a minute")
	case <-ctx.Done():
		return nil
	}

	listener, err := net.Listen("tcp", at.Control)
	if err != nil {
		return err
	}
	controls := http.NewServeMux()
	if *noOwner {
		at.Password, at.Word = "", word
	} else if err := owned(controls, at, word, standIn.Load); err != nil {
		listener.Close()
		return err
	}
	controls.HandleFunc("GET /end", func(w http.ResponseWriter, _ *http.Request) {
		fmt.Fprintln(w, "so")
		end()
	})
	control := &http.Server{Handler: controls, ReadHeaderTimeout: 5 * time.Second}
	go func() { _ = control.Serve(listener) }() // it ends with the stage
	defer control.Close()

	if err := json.NewEncoder(output).Encode(at); err != nil {
		return err
	}
	if *untilInputEnds {
		go func() {
			_, _ = io.Copy(io.Discard, input) // any end of it is the end
			end()
		}()
	}
	select {
	case err := <-ended:
		return err
	case <-ctx.Done():
		return nil
	}
}

// owned makes the server's owner with the first start's word, turns the
// plugin on, gives a stand-in catalogue its key, and adds the controls
// that are the owner's doing.
func owned(controls *http.ServeMux, at where, word string, standIn func() bool) error {
	password := at.Password
	owner, err := newOwner(at.Server, password)
	if err != nil {
		return err
	}
	if status, err := owner.form("/claim", url.Values{"word": {word}, "password": {password}, "again": {password}}); err != nil || status != http.StatusSeeOther {
		return fmt.Errorf("making the owner: status %d, %v", status, err)
	}
	if status, err := owner.sure("/plugins/on?name=media", "/plugins/on", url.Values{"name": {"media"}}); err != nil || status != http.StatusSeeOther {
		return fmt.Errorf("turning the plugin on: status %d, %v", status, err)
	}
	if standIn() {
		if status, err := owner.form("/catalogue/key", url.Values{"key": {catalogueKey}, "password": {password}}); err != nil || status != http.StatusSeeOther {
			return fmt.Errorf("giving the stand-in catalogue a key: status %d, %v", status, err)
		}
	}

	controls.HandleFunc("GET /pair", func(w http.ResponseWriter, r *http.Request) {
		status, err := owner.sure("/devices/pair", "/devices/pair", url.Values{"code": {r.URL.Query().Get("code")}, "guest": {"mine"}})
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadGateway)
			return
		}
		fmt.Fprintln(w, status)
	})
	controls.HandleFunc("GET /people", func(w http.ResponseWriter, _ *http.Request) {
		page, err := owner.page("/people")
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadGateway)
			return
		}
		fmt.Fprint(w, page)
	})
	return nil
}

// The owner at the server's own page, as a browser on this machine is:
// the cookie kept, the page's own origin said, no redirect followed.
type owner struct {
	client   *http.Client
	origin   string
	password string
}

func newOwner(server, password string) (*owner, error) {
	jar, err := cookiejar.New(nil)
	if err != nil {
		return nil, err
	}
	client := &http.Client{Jar: jar, Timeout: 20 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error {
		return http.ErrUseLastResponse
	}}
	return &owner{client: client, origin: "http://" + server, password: password}, nil
}

// A form of the page's, sent: the server's status.
func (o *owner) form(path string, fields url.Values) (int, error) {
	request, err := http.NewRequest(http.MethodPost, o.origin+path, strings.NewReader(fields.Encode()))
	if err != nil {
		return 0, err
	}
	request.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	request.Header.Set("Origin", o.origin)
	response, err := o.client.Do(request)
	if err != nil {
		return 0, err
	}
	defer response.Body.Close()
	_, _ = io.Copy(io.Discard, response.Body) // only its status is read
	return response.StatusCode, nil
}

// A form behind the door that asks for the password a moment before:
// the password given for where the form is, then the form.
// page is a page of the server's as its signed-in owner is shown it.
func (o *owner) page(path string) (string, error) {
	response, err := o.client.Get(o.origin + path)
	if err != nil {
		return "", err
	}
	defer response.Body.Close()
	body, err := io.ReadAll(io.LimitReader(response.Body, 1<<20))
	if err != nil {
		return "", err
	}
	if response.StatusCode != http.StatusOK {
		return "", fmt.Errorf("the server's page %s: status %d", path, response.StatusCode)
	}
	return string(body), nil
}

func (o *owner) sure(then, path string, fields url.Values) (int, error) {
	if _, err := o.form("/confirm", url.Values{"password": {o.password}, "then": {then}}); err != nil {
		return 0, err
	}
	return o.form(path, fields)
}

// A program by its name, beside this one.
func beside(name string) string {
	if runtime.GOOS == "windows" {
		name += ".exe"
	}
	self, err := os.Executable()
	if err != nil {
		return name
	}
	return filepath.Join(filepath.Dir(self), name)
}

// Addresses of this machine alone that nothing listens on now.
func free(count int) ([]string, error) {
	var found []string
	var held []net.Listener
	defer func() {
		for _, listener := range held {
			listener.Close()
		}
	}()
	for range count {
		listener, err := net.Listen("tcp", "127.0.0.1:0")
		if err != nil {
			return nil, err
		}
		held = append(held, listener)
		found = append(found, listener.Addr().String())
	}
	return found, nil
}

// A password nobody chose: 130 bits, in letters and digits.
func made() (string, error) {
	random := make([]byte, 16)
	if _, err := rand.Read(random); err != nil {
		return "", err
	}
	return strings.ToLower(base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(random)), nil
}

// A folder's own files, gone: not what is under a folder in it.
func empty(folder string) error {
	entries, err := os.ReadDir(folder)
	if err != nil {
		return err
	}
	for _, entry := range entries {
		if entry.IsDir() {
			continue
		}
		if err := os.Remove(filepath.Join(folder, entry.Name())); err != nil {
			return err
		}
	}
	return nil
}

// A program this one started is ended with it, and waited for.
func wait(program *exec.Cmd) {
	if program.Process != nil {
		_ = program.Process.Kill() // it may be gone already
	}
	_ = program.Wait() // however it went
}
