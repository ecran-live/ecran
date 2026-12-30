package web_test

import (
	"context"
	"crypto/tls"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/serverkey"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/standin"
	"ecran.live/server/internal/web"
)

const (
	password = "a long enough password"
	// The server as a browser on the home's network reaches it.
	host = "192.0.2.10:32726"
	own  = "http://" + host
	// Where the operator's proxy connects from, a browser or a device on the
	// home's network, and somebody on the internet.
	proxyAt = "10.0.0.80"
	atHome  = "192.168.0.20"
	// onTheMachine is where a browser on the server's own machine asks from.
	onTheMachine = "127.0.0.1"
	// proxyHere is where a proxy on the server's own machine connects from:
	// the operator named two, that one and the one on another machine.
	proxyHere = "127.0.0.2"
	stranger  = "203.0.113.7"
)

// bench is a server over a real records file, a clock the test moves and a
// hasher that is fast.
type bench struct {
	t       *testing.T
	dir     string
	clock   *doubles.Clock
	hasher  *doubles.Hasher
	owner   *acts.Owner
	plugins *acts.Plugins
	playing *acts.Playing
	// files are the file plugins, over a box and an internet that are not
	// there.
	files *acts.Files
	// people are the profiles' acts, for a test that moves the clock and
	// has what stayed its time taken out.
	people *acts.Profiles
	// watched is where the profiles' films and episodes stand, for a test
	// that has what stayed its time taken out.
	watched  *acts.Standings
	box      *doubles.Box
	internet *doubles.Internet
	// catalogue is the catalogue's acts, over a source that asks nobody and
	// counts what it is asked.
	catalogue *acts.Catalogue
	source    *doubles.Source
	// collection is the folders named, read when a test reads them; home
	// where the owner's walk through the machine's folders begins, a folder
	// that a test makes.
	collection *acts.Collection
	home       string
	// self is the server's own acts, and network what it is told of being
	// found and what it was called there.
	self    *acts.Server
	network *doubles.Announcing
	kept    *records.File
	// logMu and logLines are what the server wrote into its log.
	logMu    sync.Mutex
	logLines []string
	server   *web.Server
	handler  http.Handler
	word     string
	// encrypted are the names the proxy passes requests on under.
	encrypted []string
}

// start is a server on a folder. It opens a first start when the folder has
// no owner, as the program does.
func start(t *testing.T, dir, origins string) *bench {
	t.Helper()
	return startWith(t, dir, origins, nil, plugins.DefaultTimes, web.DefaultLimits)
}

// startWith is a server on a folder with plugins named, asked within times.
func startWith(t *testing.T, dir, origins string, named []domain.NamedPlugin, times plugins.Times, limits web.Limits) *bench {
	t.Helper()
	return startPlaying(t, dir, origins, named, times, plugins.DefaultPlayTimes, limits)
}

// startPlaying is the same, with its plays given their times.
func startPlaying(t *testing.T, dir, origins string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits) *bench {
	t.Helper()
	return startCollecting(t, dir, origins, named, times, playTimes, limits, nil)
}

// startCollecting is the same, with the collection's folders named.
func startCollecting(t *testing.T, dir, origins string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string) *bench {
	t.Helper()
	return startReached(t, dir, origins, "", named, times, playTimes, limits, collection)
}

// startReached is the same, its owner's pages answered from ownerFrom beside
// the home. The proxy is always named, as the program asks for it.
func startReached(t *testing.T, dir, origins, ownerFrom string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string) *bench {
	t.Helper()
	return startFiled(t, dir, origins, ownerFrom, named, times, playTimes, limits, collection, true)
}

// startFiled is the same, taking file plugins or with them switched off.
func startFiled(t *testing.T, dir, origins, ownerFrom string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string, files bool) *bench {
	t.Helper()
	return startCalled(t, dir, origins, ownerFrom, named, times, playTimes, limits, collection, files, "Ecran upstairs")
}

// startCalled is the same, called what whoever started it said; with no
// name said, the server's name is its owner's to give at the page.
func startCalled(t *testing.T, dir, origins, ownerFrom string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string, files bool, name string) *bench {
	t.Helper()
	return startCatalogued(t, dir, origins, ownerFrom, named, times, playTimes, limits, collection, files, name, true)
}

// startCatalogued is the same, with the catalogue left on or switched off.
func startCatalogued(t *testing.T, dir, origins, ownerFrom string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string, files bool, name string, catalogueOn bool) *bench {
	t.Helper()
	return startInPlain(t, dir, origins, ownerFrom, named, times, playTimes, limits, collection, files, name, catalogueOn, "")
}

// startInPlain is the same, told what ECRAN_PLAIN_PAGES says: whether the
// owner's pages are answered in plain HTTP to another machine.
func startInPlain(t *testing.T, dir, origins, ownerFrom string, named []domain.NamedPlugin, times plugins.Times, playTimes plugins.PlayTimes,
	limits web.Limits, collection []string, files bool, name string, catalogueOn bool, plainPages string) *bench {
	t.Helper()
	callers, err := web.ParseCallers(proxyAt+", "+proxyHere, ownerFrom, plainPages)
	if err != nil {
		t.Fatal(err)
	}
	kept, err := records.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { kept.Close() })
	b := &bench{t: t, dir: dir, clock: doubles.NewClock(), hasher: &doubles.Hasher{}}
	var first *domain.FirstStart
	if _, owned := kept.Owner(); !owned {
		first, b.word, err = domain.NewFirstStart(system.Random{}, b.clock.Now())
		if err != nil {
			t.Fatal(err)
		}
	}
	parsed, err := web.ParseOrigins(origins)
	if err != nil {
		t.Fatal(err)
	}
	b.encrypted = parsed.Encrypted()
	b.owner = acts.NewOwner(kept, b.hasher, b.clock, system.Random{}, first)
	b.kept = kept
	b.playing = acts.NewPlaying(b.clock)
	guests := acts.NewGuests(b.owner, kept, kept, b.clock, system.Random{}, b.playing)
	pairing := acts.NewPairing(b.owner, kept, guests, kept, serverkey.Maker{}, b.clock, system.Random{})
	secrets := secret.New(kept, system.Random{}, b.clock)
	// Beside the records' folder, not in it, and as the disk spells it.
	if b.home, err = filepath.EvalSymlinks(t.TempDir()); err != nil {
		t.Fatal(err)
	}
	b.collection = acts.NewCollection(b.owner, acts.FoldersFrom{Variable: collection, Kept: kept, Places: folders.NewPlaces(b.home), Records: dir, Ready: secrets.Ready},
		folders.New(), kept, b.clock, b.logged)
	if b.collection.Named() {
		if err := secrets.Ready(); err != nil {
			t.Fatal(err)
		}
	}
	b.plugins = acts.NewPlugins(b.owner, named, kept, plugins.New(times, domain.Version), secrets, b.clock, b.logged, b.playing, b.collection, guests)
	plays := acts.NewPlays(b.plugins, kept, plugins.NewPlayer(playTimes, domain.Version), b.playing)
	b.box, b.internet = &doubles.Box{}, &doubles.Internet{}
	b.files = acts.NewFiles(files, b.owner, kept, kept, named, plugins.Files{}, b.box, b.internet, b.clock, b.logged)
	guests.SeeFiles(kept)
	b.plugins.ShowFiles(b.files)
	b.network = &doubles.Announcing{Now: domain.Finding{Name: "Ecran upstairs", Port: 32726, Networks: []domain.FoundOn{
		{Network: "en0", Addresses: []netip.Addr{netip.MustParseAddr("192.0.2.10")}, Announced: true},
	}}}
	b.self = acts.NewServer(b.owner, kept, b.clock, name, dir)
	b.self.AnnouncedBy(b.network)
	b.watched = acts.NewStandings(b.owner, kept, kept.People(), kept, guests, b.clock, system.Random{}, b.logged)
	guests.TakeAlong(b.watched)
	b.people = acts.NewProfiles(b.owner, kept, guests, b.watched, b.clock)
	b.source = &doubles.Source{Behind: standin.Catalogue{}}
	b.catalogue = acts.NewCatalogue(catalogueOn, b.owner, guests, kept, b.source, kept.Catalogue(), b.clock, b.logged)
	b.catalogue.HeldBy(b.collection)
	b.server = web.New(b.self, b.owner, pairing, acts.NewDevices(b.owner, kept, guests, b.clock, b.playing), guests, b.people, b.watched, b.plugins, b.files, plays, b.collection, b.catalogue, acts.NewNext(b.watched, b.catalogue, b.clock), parsed, callers, limits,
		b.clock, b.logged)
	b.handler = b.server.Handler()
	return b
}

// logged is the server's log: kept for a test to read, and told the test.
func (b *bench) logged(format string, args ...any) {
	line := fmt.Sprintf(format, args...)
	b.logMu.Lock()
	b.logLines = append(b.logLines, line)
	b.logMu.Unlock()
	b.t.Log(line)
}

// logText is all the server wrote into its log so far.
func (b *bench) logText() string {
	b.logMu.Lock()
	defer b.logMu.Unlock()
	return strings.Join(b.logLines, "\n")
}

func unclaimed(t *testing.T) *bench {
	return start(t, t.TempDir(), "")
}

// owned is a server with its owner, and the cookie of the browser that
// made it theirs.
func owned(t *testing.T) (*bench, *http.Cookie) {
	t.Helper()
	return ownedAt(t, "")
}

// ownedAt is the same, reached by the names given too.
func ownedAt(t *testing.T, origins string) (*bench, *http.Cookie) {
	t.Helper()
	b := start(t, t.TempDir(), origins)
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", answer.Code, answer.Body)
	}
	return b, cookieOf(t, answer)
}

// ask is one request. By default it is what a browser on the server's own
// machine sends from the server's own page, or, of the contract's, what a
// device at home sends.
type ask struct {
	method  string
	path    string
	host    string
	form    url.Values
	body    string
	headers map[string]string
	cookie  *http.Cookie
	plain   bool // an app's question sent over plain HTTP
	// encrypted asks for a page over the server's own TLS, as an app that
	// shows the server's pages does.
	encrypted bool
	bare      bool // send neither Sec-Fetch-Site nor a Content-Type of its own
	noHost    bool // send no Host at all
	// lines are headers sent on several lines each.
	lines map[string][]string
	// from is the address of who asks. Unless said: this machine for a page,
	// which another machine is not shown in plain HTTP, and somebody at home
	// for what is the contract's or comes through the proxy.
	from string
	// straight sends a request under an https:// name to the server itself,
	// and not through the proxy as such a request comes.
	straight bool
}

func (b *bench) do(a ask) *httptest.ResponseRecorder {
	b.t.Helper()
	var body io.Reader
	if a.form != nil {
		body = strings.NewReader(a.form.Encode())
	} else if a.body != "" {
		body = strings.NewReader(a.body)
	}
	r := httptest.NewRequest(a.method, a.path, body)
	r.Host = host
	if a.host != "" {
		r.Host = a.host
	}
	if a.noHost {
		r.Host = ""
	}
	// Under a name given with https:// a request comes through the proxy,
	// which says where it came from; any other comes from there itself.
	passed := slices.Contains(b.encrypted, "https://"+strings.ToLower(r.Host)) && !a.straight
	from := atHome
	if !strings.HasPrefix(a.path, "/v1/") && !passed {
		from = onTheMachine
	}
	if a.from != "" {
		from = a.from
	}
	r.RemoteAddr = netip.AddrPortFrom(netip.MustParseAddr(from), 50000).String()
	// The connection came in where the server listens, which is its own to
	// know.
	r = r.WithContext(context.WithValue(r.Context(), http.LocalAddrContextKey, net.Addr(net.TCPAddrFromAddrPort(netip.MustParseAddrPort(host)))))
	if passed {
		r.RemoteAddr = proxyAt + ":50000"
		r.Header.Set("X-Forwarded-For", from)
	}
	if a.method != http.MethodGet && !a.bare {
		r.Header.Set("Sec-Fetch-Site", "same-origin")
		r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	}
	for name, value := range a.headers {
		r.Header.Set(name, value)
	}
	for name, values := range a.lines {
		for _, value := range values {
			r.Header.Add(name, value)
		}
	}
	if a.cookie != nil {
		r.AddCookie(a.cookie)
	}
	// A device speaks to its server encrypted; what it asks before it is
	// paired goes either way.
	if strings.HasPrefix(a.path, "/v1/") && !a.plain || a.encrypted {
		r.TLS = &tls.ConnectionState{Version: tls.VersionTLS13}
	}
	w := httptest.NewRecorder()
	b.handler.ServeHTTP(w, r)
	return w
}

func (b *bench) get(path string, cookie *http.Cookie) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.do(ask{method: http.MethodGet, path: path, cookie: cookie})
}

func (b *bench) post(path string, form url.Values) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.do(ask{method: http.MethodPost, path: path, form: form})
}

func (b *bench) postAs(path string, form url.Values, cookie *http.Cookie) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.do(ask{method: http.MethodPost, path: path, form: form, cookie: cookie})
}

// recordsFile is the records as they are on the disk.
func (b *bench) recordsFile() string {
	data, err := os.ReadFile(filepath.Join(b.dir, "records.json"))
	if err != nil && !os.IsNotExist(err) {
		b.t.Fatal(err)
	}
	return string(data)
}

// signedInEncrypted is the owner's sign-in as a browser holds it that signed
// in over the server's own TLS, which an app that shows the server's pages
// does: the cookie's other name.
func (b *bench) signedInEncrypted() *http.Cookie {
	b.t.Helper()
	answer := b.do(ask{method: http.MethodPost, path: "/sign-in", encrypted: true, form: url.Values{"password": {password}}})
	if answer.Code != http.StatusSeeOther {
		b.t.Fatalf("signing in encrypted: %d %s", answer.Code, answer.Body)
	}
	return cookieOf(b.t, answer)
}

func cookieOf(t *testing.T, answer *httptest.ResponseRecorder) *http.Cookie {
	t.Helper()
	cookies := answer.Result().Cookies()
	if len(cookies) != 1 {
		t.Fatalf("%d cookies were set", len(cookies))
	}
	return cookies[0]
}

func title(answer *httptest.ResponseRecorder) string {
	body := answer.Body.String()
	from := strings.Index(body, "<h1>")
	to := strings.Index(body, "</h1>")
	if from < 0 || to < from {
		return ""
	}
	return body[from+4 : to]
}
