package web

import (
	"embed"
	"errors"
	"html/template"
	"mime"
	"net"
	"net/http"
	"net/netip"
	"strconv"
	"time"
	"unicode"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's pages: forms the server draws itself, with one style sheet
// and no script. What is drawn on them (the brand's mark and word, the
// icons) is in the page's own text: the policy lets a page fetch nothing.

//go:embed templates/*.html static/style.css
var files embed.FS

// brief is what an owner copies to an assistant to have a file plugin
// written: what a file is, what it may do and what it answers, with a file
// that works. Every number, name and example in it is held to the server by
// the tests.
//
//go:embed brief.md
var brief string

var pages = func() map[string]*template.Template {
	all := map[string]*template.Template{}
	for _, name := range []string{"claim", "closed", "sign-in", "home", "confirm", "password", "devices", "pair", "plugins", "plugins-on", "file", "file-approve", "collection", "folder-add", "catalogue", "server", "guests", "guests-new", "guest", "people", "invite", "invite-over", "plain"} {
		all[name] = template.Must(template.New(name).Funcs(said).ParseFS(files, "templates/layout.html", "templates/marks.html", "templates/guest-form.html", "templates/"+name+".html"))
	}
	return all
}()

// said is how a page says a time: as a person says it, where the server is
// (domain.SaidDay), around the moment as a machine reads it. A page hands
// in the moment it is drawn at. What is written is the domain's words and a
// time's own digits, and nothing of anybody's.
var said = template.FuncMap{
	// at is a moment with its hour, and on its day alone.
	"at": func(now, moment time.Time) template.HTML {
		return timeOf(moment.UTC().Format(time.RFC3339), domain.SaidMoment(moment, now))
	},
	"on": func(now, moment time.Time) template.HTML {
		return timeOf(moment.UTC().Format(time.RFC3339), domain.SaidDay(moment, now))
	},
	// onDay is a day that is kept as a day where the server is: a guest's
	// last, and the day a device was last used.
	"onDay": func(now time.Time, day string) template.HTML {
		return timeOf(day, domain.SaidKeptDay(day, now))
	},
	// runs is what a device runs, as its owner calls it; a word the pages
	// do not know is said as the device said it.
	"runs": func(platform string) string {
		if name, known := platforms[platform]; known {
			return name
		}
		return platform
	},
	// kind is the drawing for what a device runs: a screen, a thing held in
	// a hand, or a computer.
	"kind": func(platform string) string {
		switch platform {
		case "ios", "android":
			return "hand"
		case "macos", "desktop", "web":
			return "computer"
		}
		return "screen"
	},
}

func timeOf(machine, person string) template.HTML {
	return template.HTML(`<time datetime="` + template.HTMLEscapeString(machine) + `">` + template.HTMLEscapeString(person) + `</time>`)
}

// platforms are the words a device says for what it runs, each as a person
// calls it.
var platforms = map[string]string{
	"tvos": "Apple TV", "ios": "iPhone or iPad", "macos": "Mac",
	"android": "Android", "androidtv": "Android TV",
	"web": "A browser", "desktop": "A computer",
	"tizen": "Samsung TV", "webos": "LG TV",
}

// ways says, for each page that is drawn with the ways round the owner's
// pages beside it, which of them it stands under. A page that is not here
// is drawn alone: the first start, the sign-in, what a guest's link opens,
// which carries no address of the server's but its own, and what a browser
// that asks in plain HTTP from another machine is shown.
var ways = map[string]string{
	"home":         "overview",
	"devices":      "devices",
	"pair":         "devices",
	"guests":       "guests",
	"guests-new":   "guests",
	"guest":        "guests",
	"people":       "people",
	"collection":   "collection",
	"folder-add":   "collection",
	"catalogue":    "catalogue",
	"plugins":      "plugins",
	"plugins-on":   "plugins",
	"file":         "plugins",
	"file-approve": "plugins",
	"server":       "server",
	"password":     "password",
	"confirm":      "",
}

// view is what a page is drawn from.
type view struct {
	Title string
	Error string
	// Ways says that the page is drawn with the ways round the owner's
	// pages beside it, and At which of them it stands under.
	Ways bool
	At   string
	// Now is the moment the page is drawn at: a time on it is said as it is
	// said at that moment, where the server is.
	Now time.Time
	// Shell is the server as every page of its owner's says it beside the
	// ways: its name, and whether it is found. Empty where nobody is signed
	// in.
	Shell shellView
	// Word is a first start's word that came with the page's address, or
	// was typed and refused with something else: written into the field.
	Word string
	// Handed says that the word in the field came with the page's address,
	// and was typed by nobody: the page says so only where it is so.
	Handed bool
	// Clear says that the page crosses a network in plain HTTP, which only
	// a server whose operator said so answers: the page says it.
	Clear bool
	// Local is where a browser on the server's own machine opens it, as
	// the page that is shown in the pages' place says it; or nothing.
	Local   string
	Then    string
	Version string
	Since   time.Time
	Minutes int
	MinPass int

	// Devices are the paired devices, on the page that lists them.
	Devices []domain.Device
	// Groups are the devices under whose they are, on the same page.
	Groups []deviceGroup
	// Pairing is where the code that was typed last stands ("stands",
	// "paired", "unanswered", or nothing), and Paired the device it paired.
	Pairing string
	Paired  domain.Device
	// Refresh, when not zero, has the browser ask for the page again after
	// so many seconds: the pages have no script to do it with.
	Refresh    int
	CodeDigits int
	Answers    int
	MaxDevices int

	// Plugins are the plugins, on the page that lists them; Offers the named
	// ones, each asked what it is, on the page that turns one on.
	Plugins []acts.PluginState
	Offers  []acts.PluginOffer

	// Files are the file plugins, on the page that lists the plugins, and
	// FilesOn whether whoever runs the server lets it take any. Shown is a
	// pasted file as it is shown before it is approved; Pasted the text of
	// one that was refused, for the box it was pasted into.
	Files   []fileView
	FilesOn bool
	Shown   acts.FileShown
	Pasted  string
	// Brief is the text an assistant is given to write a file from, and Back
	// what is pasted back to whoever wrote a file that was refused.
	Brief     string
	Back      string
	FileKiB   int
	FilesMost int

	// Guests are the guests, where they are listed or chosen from; Guest the
	// one whose page it is; GuestNames each one's name by their id.
	Guests     []guestView
	Guest      guestView
	GuestNames map[string]string
	GuestForm  guestForm
	// AnyGuest: there is a guest whose a device could be.
	AnyGuest bool
	// People are the profiles under whose they are, on the page that lists
	// who is kept, and ProfilesMost how many a home or a guest has.
	People       []peopleGroup
	ProfilesMost int
	// Links are the addresses of a link that was made this moment, and
	// Linkable whether one can be made.
	Links    []string
	Linkable bool
	// ServerName and Address are which server a guest's link opens, and
	// where it is.
	ServerName string
	Address    string

	// Collection is the collection, on its page.
	Collection acts.CollectionState
	// Walked is a step of the walk through the machine's folders, on the
	// page that adds one; WalkWhy why the folder it stands in cannot be
	// added as things stand; Typed the path that was typed and refused;
	// NoList says that the list is not shown, the password given too long
	// ago.
	Walked      acts.Walked
	WalkWhy     string
	Typed       string
	NoList      bool
	FoldersMost int
	// Catalogue is the catalogue, on its page, and KeyMost the most a key
	// of its source's is.
	Catalogue catalogueView
	KeyMost   int
	// Self is the server, on its own page: its name, how it is found, where
	// it keeps its records, its version. NotFound, on the home page, says
	// that devices do not find it now, Newer that its owner is told of a
	// newer version of the server, and Unsafe that the one it runs has a
	// fault of security.
	Self     selfView
	NotFound bool
	Newer    bool
	Unsafe   bool
	NameMost int
	// Overview is the server at a glance, on the first page.
	Overview overviewView
	// Wide says that the page is laid out in columns, across the screen;
	// a page of sentences and forms keeps to a line that is read with ease.
	Wide bool
}

// shellView is the server's name and, in one word, how devices find it:
// "found", "hindered", "alone", "off" or "trying"; and Asks, for each way,
// how many things behind it ask for the owner.
type shellView struct {
	Name    string
	Finding string
	Asks    map[string]int
}

// draw draws a page. A page with the ways beside it says the server's name
// and whether it is found under the wordmark: what the act answers whoever
// is signed in, and nothing where it refuses.
func (s *Server) draw(w http.ResponseWriter, c *call, status int, name string, v view) {
	v.Now = s.clock.Now()
	v.Version = domain.Version
	v.MinPass = domain.PasswordMinCharacters
	v.Minutes = int(domain.FirstStartLife.Minutes())
	v.CodeDigits = domain.CodeDigits
	v.Answers = domain.TypedCodeAnswers
	v.MaxDevices = domain.MaxDevices
	v.FileKiB = domain.FileTextMost >> 10
	v.FilesMost = domain.FilePluginsMost
	v.FoldersMost = domain.MaxCollectionFolders
	v.NameMost = domain.ServerNameMostBytes
	v.KeyMost = domain.CatalogueKeyMost
	v.At, v.Ways = ways[name]
	v.Clear = c != nil && c.clear
	if v.Ways && c != nil {
		if state, err := s.self.State(c.token); err == nil {
			v.Shell = shellOf(state)
			v.Shell.Asks = s.asksOf(c, state)
		}
	}
	v.Wide = name == "home" || name == "pair"
	w.Header().Set("Content-Type", "text/html; charset=utf-8")
	w.WriteHeader(status)
	if err := pages[name].ExecuteTemplate(w, "layout", v); err != nil {
		s.report("drawing the page %q: %v", name, err)
	}
}

func shellOf(state acts.ServerState) shellView {
	shell := shellView{Name: state.Name, Finding: "trying"}
	switch finding := state.Finding; {
	case finding.Alone:
		shell.Finding = "alone"
	case finding.Off:
		shell.Finding = "off"
	case finding.Found():
		shell.Finding = "found"
	case finding.Hindered():
		shell.Finding = "hindered"
	}
	return shell
}

// asksOf counts, for each way, what behind it asks for the owner: what the
// first page says in a line each, so that it is seen from every page. Each
// is what an act answered whoever is signed in; "more" is what a phone's
// width puts behind its last way.
func (s *Server) asksOf(c *call, state acts.ServerState) map[string]int {
	asks := map[string]int{}
	if state.Finding.Hindered() {
		asks["server"]++
	}
	if state.Updates.Tells() {
		asks["server"]++
	}
	if collection, err := s.collection.State(c.token); err == nil {
		asks["collection"] = len(collection.Unknown) + collection.More
	}
	if plugins, err := s.plugins.All(c.token); err == nil {
		for _, plugin := range plugins {
			if plugin.On != nil && plugin.Failed != nil {
				asks["plugins"]++
			}
		}
	}
	if s.files.On() {
		if files, err := s.files.All(c.token); err == nil {
			for _, file := range files {
				if !file.Shadowed && file.Asked.Why != nil {
					asks["plugins"]++
				}
			}
		}
	}
	if s.catalogue.NeedsAKey() {
		asks["catalogue"] = 1
	}
	asks["more"] = asks["plugins"] + asks["server"] + asks["catalogue"]
	return asks
}

// drawNotInTheClear answers a browser that asked for a page of the owner's
// in plain HTTP from another machine: one page, the same whatever was asked
// for and whatever the server holds, which says the ways in that are
// encrypted. Nothing the request carries was read, and the page says nothing
// of the server but where a browser on its own machine opens it.
func (s *Server) drawNotInTheClear(w http.ResponseWriter, r *http.Request) {
	s.draw(w, nil, http.StatusForbidden, "plain", view{Title: "This is an Ecran server", Local: localOf(r)})
}

// localOf is where a browser on the server's own machine opens it: by the
// port the request's connection came in on, which is the server's own to
// know, and by nothing the request says.
func localOf(r *http.Request) string {
	listens, _ := r.Context().Value(http.LocalAddrContextKey).(net.Addr)
	if listens == nil {
		return ""
	}
	at, err := netip.ParseAddrPort(listens.String())
	if err != nil {
		return ""
	}
	return "http://localhost:" + strconv.Itoa(int(at.Port())) + "/"
}

// home is the one address of the page: what it shows is where the server
// stands with its owner and with whoever asks.
func (s *Server) home(w http.ResponseWriter, r *http.Request, c *call) {
	// A first start's word may come with the address: whatever started the
	// server hands it to the browser so. It fills the field and is tried by
	// nothing until the form is sent.
	s.drawHome(w, http.StatusOK, c, "", r.URL.Query().Get("word"), true)
}

// drawHome draws what the one address shows. word is read only where the
// server has no owner and a word is still taken; handed, that it came with
// the address, only where there is then a word to show.
func (s *Server) drawHome(w http.ResponseWriter, status int, c *call, problem, word string, handed bool) {
	switch s.owner.State() {
	case acts.Unclaimed:
		shown := domain.WordToShow(word)
		s.draw(w, c, status, "claim", view{Title: "Make this server yours", Error: problem, Word: shown, Handed: handed && shown != ""})
	case acts.Closed:
		s.draw(w, c, status, "closed", view{Title: "Start the server again", Error: problem})
	default:
		if _, signedIn := s.owner.Who(c.token); signedIn {
			state, _ := s.self.State(c.token)
			s.draw(w, c, status, "home", view{Title: "Overview", Error: problem, Since: c.session.Since, Overview: s.overviewOf(c, state), NotFound: state.Finding.Hindered(), Newer: state.Updates.Tells(), Unsafe: state.Updates.Unsafe()})
		} else {
			s.draw(w, c, status, "sign-in", view{Title: "Sign in", Error: problem})
		}
	}
}

func (s *Server) style(w http.ResponseWriter, r *http.Request, _ *call) {
	w.Header().Set("Content-Type", "text/css; charset=utf-8")
	http.ServeFileFS(w, r, files, "static/style.css")
}

func (s *Server) claim(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	token, err := s.owner.Claim(r.PostForm.Get("word"), r.PostForm.Get("password"), r.PostForm.Get("again"))
	if err != nil {
		// The word stays in the field: where it came with the address,
		// whoever is at the page has nowhere to read it again. Whether it
		// came so the form itself says, since nothing else remembers: it
		// chooses between two sentences of the page, and nothing more.
		status, text := s.explain(w, err)
		s.drawHome(w, status, c, text, r.PostForm.Get("word"), r.PostForm.Get("handed") == "1")
		return
	}
	s.signIn(w, r, token)
	http.Redirect(w, r, "/", http.StatusSeeOther)
}

func (s *Server) signInForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	token, err := s.owner.SignIn(r.PostForm.Get("password"), c.from)
	if err != nil {
		s.problem(w, c, err)
		return
	}
	s.signIn(w, r, token)
	http.Redirect(w, r, "/", http.StatusSeeOther)
}

func (s *Server) signOutForm(w http.ResponseWriter, r *http.Request, c *call) {
	s.owner.SignOut(c.token)
	s.signOut(w, r)
	http.Redirect(w, r, "/", http.StatusSeeOther)
}

func (s *Server) confirmPage(w http.ResponseWriter, r *http.Request, c *call) {
	s.draw(w, c, http.StatusOK, "confirm", view{Title: "Your password again", Then: s.then(r.URL.Query().Get("then"))})
}

func (s *Server) confirmForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	then := s.then(r.PostForm.Get("then"))
	if err := s.owner.Confirm(c.token, r.PostForm.Get("password"), c.from); err != nil {
		status, text := s.explain(w, err)
		s.draw(w, c, status, "confirm", view{Title: "Your password again", Error: text, Then: then})
		return
	}
	http.Redirect(w, r, then, http.StatusSeeOther)
}

func (s *Server) passwordPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.draw(w, c, http.StatusOK, "password", view{Title: "Another password"})
}

func (s *Server) passwordForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.owner.ChangePassword(c.token, r.PostForm.Get("password"), r.PostForm.Get("again")); err != nil {
		status, text := s.explain(w, err)
		s.draw(w, c, status, "password", view{Title: "Another password", Error: text})
		return
	}
	http.Redirect(w, r, "/", http.StatusSeeOther)
}

// then is where the page goes once the password was given again: one of
// the server's own pages that ask for it, and nowhere else.
func (s *Server) then(asked string) string {
	for _, route := range s.Routes() {
		if route.Door == TheOwnerJustAsked && route.Method == http.MethodGet && route.at(asked) {
			return asked
		}
	}
	return "/"
}

// form reads a form, and answers itself when there is none to read.
func (s *Server) form(w http.ResponseWriter, r *http.Request) bool {
	kind, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if kind != "application/x-www-form-urlencoded" {
		fail(w, r, http.StatusUnsupportedMediaType, "refused", "That is not a form of this server's.")
		return false
	}
	if err := r.ParseForm(); err != nil {
		var tooLarge *http.MaxBytesError
		if errors.As(err, &tooLarge) {
			fail(w, r, http.StatusRequestEntityTooLarge, "refused", "That is more than a form of this server's holds.")
		} else {
			fail(w, r, http.StatusBadRequest, "refused", "That form cannot be read.")
		}
		return false
	}
	return true
}

// problem draws the page the server stands at, with what went wrong.
func (s *Server) problem(w http.ResponseWriter, c *call, err error) {
	status, text := s.explain(w, err)
	s.drawHome(w, status, c, text, "", false)
}

// explain turns what an act answered into a status and a sentence.
func (s *Server) explain(w http.ResponseWriter, err error) (int, string) {
	var tooSoon *domain.TooSoon
	switch {
	case errors.As(err, &tooSoon):
		w.Header().Set("Retry-After", strconv.Itoa(int(tooSoon.Wait.Seconds())+1))
		return http.StatusTooManyRequests, sentence(err)
	case errors.Is(err, domain.ErrWrongWord), errors.Is(err, domain.ErrWrongPassword),
		errors.Is(err, domain.ErrFirstStartClosed), errors.Is(err, domain.ErrNotSignedIn),
		errors.Is(err, domain.ErrAskAgain), errors.Is(err, domain.ErrGuestOver):
		return http.StatusForbidden, sentence(err)
	case errors.Is(err, domain.ErrPasswordTooShort), errors.Is(err, domain.ErrPasswordTooLong),
		errors.Is(err, domain.ErrPasswordsDiffer), errors.Is(err, domain.ErrNotACode),
		errors.Is(err, domain.ErrNotAGuestName), errors.Is(err, domain.ErrNotALastDay), errors.Is(err, domain.ErrSeesNothing),
		errors.Is(err, domain.ErrNotSaidWhose):
		return http.StatusBadRequest, sentence(err)
	// What is wrong with a pasted file, each in a sentence that says what a
	// file is: to be pasted back to whoever wrote it.
	case errors.Is(err, domain.ErrNotAFileText), errors.Is(err, domain.ErrFileTextTooLarge),
		errors.Is(err, domain.ErrReplySetIn), errors.Is(err, domain.ErrReplyCut), errors.Is(err, domain.ErrReplyHasTwo), errors.Is(err, domain.ErrReplyHides), errors.Is(err, domain.ErrReplyEndsTwice),
		errors.Is(err, domain.ErrNoManifest), errors.Is(err, domain.ErrManifestOpen), errors.Is(err, domain.ErrManifestLine),
		errors.Is(err, domain.ErrManifestNotPlain), errors.Is(err, domain.ErrManifestEscapes), errors.Is(err, domain.ErrManifestTwice), errors.Is(err, domain.ErrManifestNotJSON),
		errors.Is(err, domain.ErrManifestMembers), errors.Is(err, domain.ErrManifestVersion), errors.Is(err, domain.ErrManifestKinds),
		errors.Is(err, domain.ErrManifestHosts), errors.Is(err, domain.ErrNotAPluginName), errors.Is(err, domain.ErrCollectionsName):
		return http.StatusBadRequest, sentence(err)
	case errors.Is(err, domain.ErrNotACatalogueKey), errors.Is(err, domain.ErrCatalogueKeyRefused):
		return http.StatusBadRequest, sentence(err)
	case errors.Is(err, domain.ErrCatalogueOff):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrNotAnUpdateChoice):
		return http.StatusBadRequest, sentence(err)
	case errors.Is(err, domain.ErrUpdatesRuled), errors.Is(err, domain.ErrUpdatesNoRelease), errors.Is(err, domain.ErrNoInstaller),
		errors.Is(err, domain.ErrNothingFetched), errors.Is(err, domain.ErrNothingToFetch), errors.Is(err, domain.ErrUpdateFileOther):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrFilePluginsOff), errors.Is(err, domain.ErrTooManyFiles), errors.Is(err, domain.ErrRecordsFull),
		errors.Is(err, domain.ErrFileNameTaken), errors.Is(err, domain.ErrPluginNameKept), errors.Is(err, domain.ErrNotTheFileShown):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrNoSuchFilePlugin):
		return http.StatusNotFound, sentence(err)
	case errors.Is(err, domain.ErrFileAskCut):
		w.Header().Set("Retry-After", "60")
		return http.StatusServiceUnavailable, sentence(err)
	case errors.Is(err, domain.ErrOwnerExists), errors.Is(err, domain.ErrNoOwner),
		errors.Is(err, domain.ErrTooManyDevices), errors.Is(err, domain.ErrTooManyGuests),
		errors.Is(err, domain.ErrAnotherPairing), errors.Is(err, domain.ErrNoLinkName):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrNoSuchDevice), errors.Is(err, domain.ErrNoSuchPlugin),
		errors.Is(err, domain.ErrNoSuchFile), errors.Is(err, domain.ErrNoSuchMatch),
		errors.Is(err, domain.ErrNoSuchGuest), errors.Is(err, domain.ErrInvitationOver),
		errors.Is(err, domain.ErrNoSuchProfile):
		return http.StatusNotFound, sentence(err)
	case errors.Is(err, domain.ErrNotAnID), errors.Is(err, domain.ErrNotAFolder), errors.Is(err, domain.ErrNotAServerName):
		return http.StatusBadRequest, sentence(err)
	case errors.Is(err, domain.ErrFolderNotThere), errors.Is(err, domain.ErrNoSuchFolder):
		return http.StatusNotFound, sentence(err)
	case errors.Is(err, domain.ErrFolderNamed), errors.Is(err, domain.ErrFolderNested), errors.Is(err, domain.ErrTooManyFolders),
		errors.Is(err, domain.ErrFolderIsRecords), errors.Is(err, domain.ErrFoldersRuled), errors.Is(err, domain.ErrNameRuled):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrTooManyMatches):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrTooManyPlugins):
		return http.StatusConflict, sentence(err)
	case errors.Is(err, domain.ErrPluginAnswersNothing), errors.Is(err, domain.ErrPluginSilent),
		errors.Is(err, domain.ErrPluginSlow), errors.Is(err, domain.ErrPluginWrong),
		errors.Is(err, domain.ErrPluginBusy), errors.Is(err, domain.ErrNotOnThisMachine):
		return http.StatusBadGateway, sentence(err)
	}
	s.report("an act failed: %v", err)
	return http.StatusInternalServerError, "The server could not do that. Its log says why."
}

// sentence writes an error's words as a sentence.
func sentence(err error) string { return asSentence(err.Error()) }

// asSentence writes words of the server's own as a sentence.
func asSentence(words string) string {
	text := []rune(words)
	if len(text) == 0 {
		return ""
	}
	text[0] = unicode.ToUpper(text[0])
	return string(text) + "."
}
