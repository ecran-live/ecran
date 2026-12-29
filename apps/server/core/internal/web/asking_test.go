package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/http/httptest"
	"net/url"
	"reflect"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
	"ecran.live/server/internal/web"
)

const pluginKey = "a key the server and the stand-in share, long enough"

// confined is the page's sentence that says what a plugin is (T8).
const confined = "A plugin is a program on your machine. It can do what any program there can, and it is told every title this server's people open."

// standins are stand-in plugins on the loopback, named in this order.
func standins(t *testing.T, names ...string) ([]domain.NamedPlugin, map[string]*standin.Standin) {
	t.Helper()
	var named []domain.NamedPlugin
	stands := map[string]*standin.Standin{}
	for _, name := range names {
		stand := standin.New(pluginKey)
		server := httptest.NewServer(stand)
		t.Cleanup(server.Close)
		stands[name] = stand
		named = append(named, domain.NamedPlugin{Name: name, Address: server.URL, Key: pluginKey})
	}
	return named, stands
}

// asking is a server with its owner, stand-ins named and turned on, and a
// paired device's credential.
type asking struct {
	*bench
	cookie     *http.Cookie
	stands     map[string]*standin.Standin
	credential string
}

func withAsking(t *testing.T, limits web.Limits, names ...string) *asking {
	t.Helper()
	named, stands := standins(t, names...)
	return ready(t, startWith(t, t.TempDir(), "", named, plugins.DefaultTimes, limits), stands, names...)
}

// ready is a server made its owner's, its stand-ins turned on and a device
// paired.
func ready(t *testing.T, b *bench, stands map[string]*standin.Standin, names ...string) *asking {
	t.Helper()
	claimed := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	a := &asking{bench: b, cookie: cookieOf(t, claimed), stands: stands}
	for _, name := range names {
		if answer := b.postAs("/plugins/on", url.Values{"name": {name}}, a.cookie); answer.Code != http.StatusSeeOther {
			t.Fatalf("turning %s on: %d %s", name, answer.Code, answer.Body)
		}
	}
	a.credential = b.paired(a.cookie, code, "The television").Credential
	return a
}

var aFilm = contract.VersionsAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}}}

func (a *asking) versions(credential string) *httptest.ResponseRecorder {
	a.t.Helper()
	return a.app(http.MethodPost, "/v1/versions", aFilm, credential)
}

// Every kind a device and a plugin are told is the contract's: the server's
// types read the good examples whole and write them out the same, what the
// server answers has an example's shape, and so has what it asks a plugin.
func TestADevicesQuestionsAreTheContracts(t *testing.T) {
	held[contract.VersionsAsk](t, "versions-ask")
	versions := held[contract.Versions](t, "versions")
	held[contract.Reference](t, "reference")
	skips := held[contract.Skip](t, "skip")
	rows := held[contract.Rows](t, "rows")
	failures := held[contract.Failure](t, "failure")
	held[contract.PluginAbout](t, "plugin")
	versionsAsks := held[contract.PluginVersionsAsk](t, "plugin-versions-ask")
	held[contract.PluginVersions](t, "plugin-versions")
	playAsks := held[contract.PluginPlayAsk](t, "plugin-play-ask")
	rowsAsks := held[contract.PluginRowsAsk](t, "plugin-rows-ask")
	held[contract.PluginRows](t, "plugin-rows")
	has := func(shapes []any, body []byte) bool {
		var value any
		if err := json.Unmarshal(body, &value); err != nil {
			t.Fatalf("%s: %v", body, err)
		}
		return slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}

	a := withAsking(t, web.DefaultLimits, "media")
	answer := a.versions(a.credential)
	if answer.Code != http.StatusOK || !has(versions, answer.Body.Bytes()) {
		t.Fatalf("versions: %d %s", answer.Code, answer.Body)
	}
	play := read[contract.Versions](t, answer).Versions[0].Play
	if answer := a.app(http.MethodPost, "/v1/skip", contract.Reference{Play: play}, a.credential); answer.Code != http.StatusOK || !has(skips, answer.Body.Bytes()) {
		t.Fatalf("skip: %d %s", answer.Code, answer.Body)
	}
	if answer := a.app(http.MethodPost, "/v1/started", contract.Reference{Play: play}, a.credential); answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
		t.Fatalf("started: %d %s", answer.Code, answer.Body)
	}
	if answer := a.app(http.MethodGet, "/v1/rows", nil, a.credential); answer.Code != http.StatusOK || !has(rows, answer.Body.Bytes()) {
		t.Fatalf("rows: %d %s", answer.Code, answer.Body)
	}
	for _, heard := range a.stands["media"].Heard() {
		want := map[string][]any{"/v1/versions": versionsAsks, "/v1/skip": playAsks, "/v1/started": playAsks, "/v1/rows": rowsAsks}[heard.Path]
		if want != nil && !has(want, heard.Body) {
			t.Errorf("the plugin was asked %s: %s", heard.Path, heard.Body)
		}
	}
	a.stands["media"].Behave(standin.Fails, 0, "")
	if answer := a.versions(a.credential); !has(failures, answer.Body.Bytes()) {
		t.Fatalf("a failure: %s", answer.Body)
	}
}

// The examples a device must not send are refused, and the good ones taken.
func TestTheBadExamplesAreNotTaken(t *testing.T) {
	a := withAsking(t, web.DefaultLimits, "media")
	for _, name := range examples(t, "versions-ask", "good") {
		var ask contract.VersionsAsk
		readJSON(t, name, &ask)
		if answer := a.app(http.MethodPost, "/v1/versions", ask, a.credential); answer.Code != http.StatusOK {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	for _, name := range examples(t, "versions-ask", "bad") {
		data, _ := json.Marshal(mustRead(t, name))
		answer := a.do(ask{method: http.MethodPost, path: "/v1/versions", body: string(data), bare: true,
			headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}})
		if answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	for _, name := range examples(t, "reference", "bad") {
		data, _ := json.Marshal(mustRead(t, name))
		answer := a.do(ask{method: http.MethodPost, path: "/v1/skip", body: string(data), bare: true,
			headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}})
		if answer.Code != http.StatusBadRequest && answer.Code != http.StatusForbidden || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if heard := a.stands["media"].Heard(); len(heard) != 4 {
		t.Fatalf("the plugin was asked %d times", len(heard))
	}
}

func mustRead(t *testing.T, name string) any {
	t.Helper()
	var value any
	if err := readJSON(t, name, &value); err != nil {
		t.Fatal(err)
	}
	return value
}

func TestADevicesQuestionsAskForItsCredential(t *testing.T) {
	a := withAsking(t, web.DefaultLimits, "media")
	for _, route := range []struct{ method, path string }{
		{http.MethodPost, "/v1/versions"}, {http.MethodPost, "/v1/skip"}, {http.MethodPost, "/v1/started"}, {http.MethodGet, "/v1/rows"},
	} {
		var message any
		if route.method == http.MethodPost {
			message = aFilm
		}
		for name, credential := range map[string]string{"none": "", "a made-up one": "YS1tYWRlLXVwLWRldmljZQ.YSBtYWRlLXVwIHNlY3JldCwgb2Ygbm8gZGV2aWNlLi4"} {
			if answer := a.app(route.method, route.path, message, credential); answer.Code != http.StatusUnauthorized || word(t, answer) != contract.NotPaired {
				t.Errorf("%s %s with %s: %d", route.method, route.path, name, answer.Code)
			}
		}
		withCookie := a.do(ask{method: route.method, path: route.path, cookie: a.cookie, bare: true, body: `{}`, headers: map[string]string{"Content-Type": "application/json"}})
		if withCookie.Code != http.StatusUnauthorized {
			t.Errorf("%s %s with the owner's sign-in: %d", route.method, route.path, withCookie.Code)
		}
	}
	for _, heard := range a.stands["media"].Heard() {
		if heard.Path != "/v1/plugin" {
			t.Fatalf("the plugin was asked %s", heard.Path)
		}
	}
}

// T8: the page that turns a plugin on says it cannot be confined, and asks
// for the password again.
func TestThePageSaysAPluginCannotBeConfined(t *testing.T) {
	named, stands := standins(t, "media")
	b := startWith(t, t.TempDir(), "", named, plugins.DefaultTimes, web.DefaultLimits)
	cookie := cookieOf(t, b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}}))
	stands["media"].Behave(standin.Lies, 0, "")
	page := b.get("/plugins/on", cookie)
	if page.Code != http.StatusOK || !strings.Contains(page.Body.String(), confined) {
		t.Fatalf("%d %s", page.Code, page.Body)
	}
	// What the plugin says it is, is drawn as text.
	if body := page.Body.String(); strings.Contains(body, "<b>plugin</b>") || !strings.Contains(body, "The stand-in &lt;b&gt;plugin&lt;/b&gt;") {
		t.Fatalf("the plugin's name: %s", body)
	}
	if answer := b.postAs("/plugins/on", url.Values{"name": {"media"}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("turning it on: %d", answer.Code)
	}
	if list := b.get("/plugins", cookie); !strings.Contains(list.Body.String(), "versions, skip, started, rows") {
		t.Fatalf("the list: %s", list.Body)
	}
	b.clock.Advance(domain.AskedLife + time.Second)
	if answer := b.get("/plugins/on", cookie); answer.Code != http.StatusSeeOther || !strings.HasPrefix(answer.Header().Get("Location"), "/confirm?then=%2Fplugins%2Fon") {
		t.Fatalf("the page after ten minutes: %d %s", answer.Code, answer.Header().Get("Location"))
	}
	before := b.recordsFile()
	if answer := b.postAs("/plugins/on", url.Values{"name": {"media"}}, cookie); answer.Code != http.StatusForbidden || b.recordsFile() != before {
		t.Fatalf("turning on after ten minutes: %d", answer.Code)
	}
	// Taking one out narrows the server: a sign-in is enough.
	if answer := b.postAs("/plugins/take-out", url.Values{"name": {"media"}}, cookie); answer.Code != http.StatusSeeOther || strings.Contains(b.recordsFile(), `"media"`) {
		t.Fatalf("taking it out: %d", answer.Code)
	}
}

// A device is told a word of the contract's when a plugin is slow, wrong or
// gone, never the plugin's own text; and where one of two did not answer,
// that the answer is partial.
func TestADeviceIsToldAWordNeverThePluginsText(t *testing.T) {
	a := withAsking(t, web.DefaultLimits, "media", "lists")
	whole := read[contract.Versions](t, a.versions(a.credential))
	if whole.Partial || len(whole.Versions) != 4 {
		t.Fatalf("%+v", whole)
	}
	a.stands["lists"].Behave(standin.Fails, 0, "")
	partial := read[contract.Versions](t, a.versions(a.credential))
	if !partial.Partial || len(partial.Versions) != 2 {
		t.Fatalf("%+v", partial)
	}
	a.stands["media"].Behave(standin.WrongKind, 0, "")
	answer := a.versions(a.credential)
	if answer.Code != http.StatusServiceUnavailable || answer.Body.String() != `{"error":{"word":"unavailable"}}` {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	a.stands["media"].Behave(standin.Lies, 0, "")
	a.stands["lists"].Behave(standin.Honest, 0, "")
	lies := a.versions(a.credential)
	if body := lies.Body.String(); strings.Contains(body, "198.51.100.7") || strings.Contains(body, "elsewhere") || strings.Contains(body, "stolen") ||
		strings.Contains(body, "/play/") || !strings.Contains(body, `"label":"<script>alert(1)</script> Stand-in"`) {
		t.Fatalf("%s", body)
	}
}

// T10: a version's reference is the device's it was handed to, for a day;
// another device's, a forged one or an old one is refused.
func TestAVersionsReferenceIsTheDevicesAlone(t *testing.T) {
	a := withAsking(t, web.DefaultLimits, "media")
	other := a.paired(a.cookie, otherCode, "The laptop").Credential
	play := read[contract.Versions](t, a.versions(a.credential)).Versions[0].Play
	for name, try := range map[string]struct {
		play       contract.Bytes
		credential string
	}{
		"another device's":  {play, other},
		"a byte changed":    {append(contract.Bytes{play[0] ^ 1}, play[1:]...), a.credential},
		"another's, sealed": {read[contract.Versions](t, a.versions(other)).Versions[0].Play, a.credential},
	} {
		for _, path := range []string{"/v1/skip", "/v1/started"} {
			if answer := a.app(http.MethodPost, path, contract.Reference{Play: try.play}, try.credential); answer.Code != http.StatusForbidden || word(t, answer) != contract.Refused {
				t.Errorf("%s at %s: %d %s", name, path, answer.Code, answer.Body)
			}
		}
	}
	a.clock.Advance(domain.ReferenceLife)
	if answer := a.app(http.MethodPost, "/v1/skip", contract.Reference{Play: play}, a.credential); answer.Code != http.StatusGone || word(t, answer) != contract.Ended {
		t.Fatalf("a day after: %d %s", answer.Code, answer.Body)
	}
	for _, heard := range a.stands["media"].Heard() {
		if heard.Path != "/v1/plugin" && heard.Path != "/v1/versions" {
			t.Fatalf("the plugin was asked %s", heard.Path)
		}
	}
}

// Nothing of what a device asks, or of what a plugin answers, is kept: the
// day a device was used is all its requests leave.
func TestNothingOfAQuestionIsKept(t *testing.T) {
	a := withAsking(t, web.DefaultLimits, "media")
	a.app(http.MethodGet, "/v1/device", nil, a.credential)
	before := a.recordsFile()
	play := read[contract.Versions](t, a.versions(a.credential)).Versions[0].Play
	a.app(http.MethodPost, "/v1/skip", contract.Reference{Play: play}, a.credential)
	a.app(http.MethodPost, "/v1/started", contract.Reference{Play: play}, a.credential)
	a.app(http.MethodGet, "/v1/rows", nil, a.credential)
	if a.recordsFile() != before {
		t.Fatal("a question changed the records")
	}
}

// A plugin is told the address its device asks from: the connection's own,
// or, of what the operator's proxy passed on, the one the proxy wrote. What
// the caller wrote before it, and any other header, is not read.
func TestAPluginIsToldWhereItsDeviceAsksFrom(t *testing.T) {
	named, stands := standins(t, "media")
	a := ready(t, startWith(t, t.TempDir(), "https://ecran.example.com", named, plugins.DefaultTimes, web.DefaultLimits), stands, "media")
	body, _ := json.Marshal(aFilm)
	told := func(asked ask) string {
		t.Helper()
		asked.method, asked.path, asked.body, asked.bare = http.MethodPost, "/v1/versions", string(body), true
		if asked.headers == nil {
			asked.headers = map[string]string{}
		}
		asked.headers["Content-Type"], asked.headers["Authorization"] = "application/json", "Bearer "+a.credential
		if answer := a.do(asked); answer.Code != http.StatusOK {
			t.Fatalf("%d %s", answer.Code, answer.Body)
		}
		heard := a.stands["media"].Heard()
		var passed contract.PluginVersionsAsk
		if err := json.Unmarshal(heard[len(heard)-1].Body, &passed); err != nil {
			t.Fatal(err)
		}
		if passed.Device.Player != "tvos" || !passed.MayDownload || len(passed.Device.Mark) != 22 {
			t.Fatalf("%+v", passed)
		}
		return passed.Device.Address
	}
	if got := told(ask{}); got != atHome {
		t.Fatalf("a device at home: the plugin was told %q", got)
	}
	if got := told(ask{host: "ecran.example.com", from: stranger}); got != stranger {
		t.Fatalf("a device through the proxy: the plugin was told %q", got)
	}
	// The proxy writes last. What stands before it, the caller sent.
	sent := ask{host: "ecran.example.com", straight: true, plain: true, from: proxyAt, headers: map[string]string{
		"X-Forwarded-For": "10.0.0.1, " + stranger, "X-Real-IP": "10.0.0.2", "Forwarded": "for=10.0.0.3"}}
	if got := told(sent); got != stranger {
		t.Fatalf("what the caller wrote before the proxy: the plugin was told %q", got)
	}
	// A proxy that says nothing, or nothing that is an address, is told of
	// by its own.
	for _, said := range []string{"", "unknown", "10.0.0.1, _hidden"} {
		sent.headers = map[string]string{}
		if said != "" {
			sent.headers["X-Forwarded-For"] = said
		}
		if got := told(sent); got != proxyAt {
			t.Fatalf("a proxy that says %q: the plugin was told %q", said, got)
		}
	}
}

// A question that a plugin answers may take as long as the plugin is given,
// past the server's own limits for a request: Go would otherwise end the
// connection, or the request, under the plugin's answer.
func TestAQuestionAPluginAnswersOutlivesTheServersLimits(t *testing.T) {
	limits := web.Limits{ReadHeader: time.Second, Read: 700 * time.Millisecond, Write: 700 * time.Millisecond, Idle: time.Second, HeaderBytes: 16 << 10, Asking: 5 * time.Second}
	a := withAsking(t, limits, "media")
	a.stands["media"].Behave(standin.Slow, 1500*time.Millisecond, "")
	body, _ := json.Marshal(aFilm)
	request, _ := http.NewRequest(http.MethodPost, "https://"+a.listens(limits)+"/v1/versions", strings.NewReader(string(body)))
	request.Header.Set("Content-Type", "application/json")
	request.Header.Set("Authorization", "Bearer "+a.credential)
	answer, err := a.device().Do(request)
	if err != nil {
		t.Fatalf("the connection was ended under the plugin's answer: %v", err)
	}
	defer answer.Body.Close()
	var versions contract.Versions
	if err := json.UnmarshalRead(answer.Body, &versions); err != nil || answer.StatusCode != http.StatusOK || len(versions.Versions) != 2 {
		t.Fatalf("%d %+v %v", answer.StatusCode, versions, err)
	}
}
