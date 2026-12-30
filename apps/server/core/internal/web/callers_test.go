package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/url"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/web"
)

// T2, from outside the home: what somebody on the internet is answered once
// the server stands behind a name, and what they cannot keep from the people
// of the home.

const (
	// notAtHome is what a page of the owner's says to who asks from outside.
	notAtHome = "opened from its home's network"
	tailnet   = "100.64.0.5"
)

// reached is a server with its owner, its owner's pages answered from
// ownerFrom beside the home.
func reached(t *testing.T, origins, ownerFrom string) (*bench, *http.Cookie) {
	t.Helper()
	b := startReached(t, t.TempDir(), origins, ownerFrom, nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, nil)
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", answer.Code, answer.Body)
	}
	return b, cookieOf(t, answer)
}

// outside are the routes that are answered wherever they are asked from,
// each with why. A route that is not named here is answered at home alone.
var outside = []string{
	"GET /v1/server",                               // what an app asks before it has anything
	"POST /v1/pairing",                             // a guest's device is paired from where the guest is
	"POST /v1/pairing/proof",                       // the same
	"GET /v1/device",                               // a paired device, wherever it is
	"POST /v1/versions",                            // the same
	"POST /v1/skip",                                // the same
	"POST /v1/started",                             // the same
	"GET /v1/rows",                                 // the same
	"GET /v1/profiles",                             // the same: who watches on it
	"PUT /v1/profiles/{profile}",                   // the same
	"DELETE /v1/profiles/{profile}",                // the same
	"GET /v1/profiles/{profile}/places",            // the same: where its people's films stand
	"POST /v1/profiles/{profile}/places",           // the same
	"GET /v1/profiles/{profile}/history",           // the same: the history of its people's plays
	"DELETE /v1/profiles/{profile}/history",        // the same
	"DELETE /v1/profiles/{profile}/history/{line}", // the same
	"GET /v1/profiles/{profile}/list",              // the same: what its people put aside to watch
	"POST /v1/profiles/{profile}/list",             // the same
	"GET /v1/profiles/{profile}/choices",           // the same: what its people chose to hear and to read
	"POST /v1/profiles/{profile}/choices",          // the same
	"GET /v1/profiles/{profile}/continuing",        // the same: what its people have to go on with
	"POST /v1/profiles/{profile}/next",             // the same: what plays next for them
	"GET /v1/profiles/{profile}/watched",           // the same: what they have finished
	"GET /v1/titles/{title}",                       // the same: what the catalogue says of a title
	"GET /v1/pictures/{title}/{picture}",           // the same: a title's picture
	"GET /v1/pictures/{title}/{season}/{episode}",  // the same: an episode's
	"GET /v1/shelves",                              // the same: the shelves of a page to browse
	"GET /v1/shelves/{shelf}",                      // the same: a shelf's titles
	"POST /v1/search",                              // the same: what the catalogue finds for what was typed
	"GET /v1/play/{play}",                          // a play
	"HEAD /v1/play/{play}",                         // a play
	"GET /invite/{invitation}",                     // a guest's link is opened where the guest is
	"POST /invite/{invitation}",                    // the same
	"GET /static/style.css",                        // the style sheet the link's page is drawn with
}

func TestOnlyTheNamedRoutesAreAnsweredOutside(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com", "")
	var got []string
	for _, route := range b.server.Routes() {
		if !route.AtHomeAlone() {
			got = append(got, route.Method+" "+route.Path)
		}
		// Asked by a stranger straight at the port, and through the proxy;
		// with the owner's own cookie, which opens nothing from there.
		for _, a := range []ask{{from: stranger}, {from: stranger, host: "ecran.example.com"}, {from: tailnet}} {
			a.method, a.path, a.cookie = route.Method, strings.Replace(strings.Replace(path(route), "{play}", "AAAA", 1), "{invitation}", strings.Repeat("A", 43), 1), cookie
			a.form = url.Values{"password": {password}, "code": {code}}
			before := b.recordsFile()
			answer := b.do(a)
			// A page says so in words. A route of the contract's that is
			// answered at home alone says it in the contract's own, which
			// another of its routes may say for a reason of its own.
			saysSo := notAtHome
			if strings.HasPrefix(route.Path, "/v1/") && route.AtHomeAlone() {
				saysSo = `"word":"` + contract.Refused + `"`
			}
			turnedAway := answer.Code == http.StatusForbidden && strings.Contains(answer.Body.String(), saysSo)
			if turnedAway != route.AtHomeAlone() {
				t.Errorf("%s %s from %s at %q: %d %s", route.Method, route.Path, a.from, a.host, answer.Code, answer.Body)
			}
			if b.recordsFile() != before {
				t.Errorf("%s %s from outside changed the records", route.Method, route.Path)
			}
		}
	}
	want := slices.Clone(outside)
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("answered outside:\n got  %v\n want %v", got, want)
	}
}

// At home is this machine, a private address, a link's own; and what the
// proxy says came from one. Nothing else, unless the operator said so.
//
// It is asked over the server's own TLS, as an app that shows the server's
// pages asks: in plain HTTP another machine of the home is shown none of them
// (TestThePagesAreNotShownInTheClear).
func TestTheOwnersPagesAreAnsweredAtHome(t *testing.T) {
	b, _ := reached(t, "https://ecran.example.com", "")
	cookie := b.signedInEncrypted()
	page := func(a ask) bool {
		t.Helper()
		a.method, a.path, a.cookie = http.MethodGet, "/devices", cookie
		answer := b.do(a)
		if answer.Code != http.StatusOK && !strings.Contains(answer.Body.String(), notAtHome) {
			t.Fatalf("%+v: %d %s", a, answer.Code, answer.Body)
		}
		return answer.Code == http.StatusOK
	}
	for from, answered := range map[string]bool{
		"127.0.0.1": true, "::1": true, "192.168.0.20": true, "10.1.2.3": true, "172.16.0.9": true, "fd00::9": true,
		"169.254.10.10": true, "fe80::1": true, "::ffff:192.168.0.20": true,
		stranger: false, tailnet: false, "172.32.0.1": false, "2001:db8::1": false, "0.0.0.0": false,
	} {
		if got := page(ask{from: from, encrypted: true}); got != answered {
			t.Errorf("from %s: answered %v", from, got)
		}
	}
	// Through the proxy the cookie's other name is read, so the owner signs
	// in there: what counts is where the proxy says the request came from.
	signedIn := b.do(ask{method: http.MethodPost, path: "/sign-in", host: "ecran.example.com", form: url.Values{"password": {password}}})
	if signedIn.Code != http.StatusSeeOther {
		t.Fatalf("signing in through the proxy, at home: %d %s", signedIn.Code, signedIn.Body)
	}
	cookie = cookieOf(t, signedIn)
	for said, answered := range map[string]bool{
		atHome: true, stranger + ", " + atHome: true,
		stranger: false, atHome + ", " + stranger: false, "unknown": false, "": false,
	} {
		a := ask{host: "ecran.example.com", straight: true, plain: true, from: proxyAt, headers: map[string]string{}}
		if said != "" {
			a.headers["X-Forwarded-For"] = said
		}
		if got := page(a); got != answered {
			t.Errorf("the proxy says %q: answered %v", said, got)
		}
	}
	// Of several lines, the last is the proxy's.
	for answered, lines := range map[bool][]string{true: {stranger, atHome}, false: {atHome, stranger}} {
		a := ask{host: "ecran.example.com", straight: true, plain: true, from: proxyAt, lines: map[string][]string{"X-Forwarded-For": lines}}
		if got := page(a); got != answered {
			t.Errorf("the proxy says %q on two lines: answered %v", lines, got)
		}
	}
}

func TestTheOwnersPagesAreAnsweredFromWhereTheOperatorSaid(t *testing.T) {
	for ownerFrom, answered := range map[string][]string{
		"":                           {atHome},
		"100.64.0.0/10":              {atHome, tailnet},
		"203.0.113.7, 100.64.0.0/10": {atHome, tailnet, stranger},
		"anywhere":                   {atHome, tailnet, stranger, "198.51.100.9", "2001:db8::1"},
	} {
		b, _ := reached(t, "", ownerFrom)
		cookie := b.signedInEncrypted()
		for _, from := range []string{atHome, tailnet, stranger, "198.51.100.9", "2001:db8::1"} {
			got := b.do(ask{method: http.MethodGet, path: "/devices", cookie: cookie, from: from, encrypted: true}).Code == http.StatusOK
			if got != slices.Contains(answered, from) {
				t.Errorf("ECRAN_OWNER_FROM=%q, from %s: answered %v", ownerFrom, from, got)
			}
		}
	}
}

// T1, from outside: a server that has no owner yet is nobody's to take from
// the internet, and nobody there spends the word's tries.
func TestTheFirstStartIsNotTakenFromOutside(t *testing.T) {
	b := start(t, t.TempDir(), "https://ecran.example.com")
	for _, a := range []ask{{from: stranger}, {from: stranger, host: "ecran.example.com"}} {
		a.method, a.path = http.MethodPost, "/claim"
		for range 2 * domain.FirstStartTries {
			a.form = claimForm("ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ23-4567", password)
			if answer := b.do(a); answer.Code != http.StatusForbidden {
				t.Fatalf("a wrong word from outside: %d", answer.Code)
			}
		}
		a.form = claimForm(b.word, password)
		if answer := b.do(a); answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), notAtHome) {
			t.Fatalf("the word itself from outside: %d %s", answer.Code, answer.Body)
		}
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the word at home, after all that: %d %s", answer.Code, answer.Body)
	}
}

// Under a name given with https:// the server answers what its proxy passed
// on, and what it encrypted itself: the name says that a request came
// encrypted, and anybody can say a name.
func TestUnderAnHTTPSNameTheProxyAloneIsAnswered(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com,http://nas.example.net:32726", "")
	for _, from := range []string{atHome, stranger, "127.0.0.1"} {
		for _, target := range []string{"/", "/v1/server", "/static/style.css", "/devices"} {
			answer := b.do(ask{method: http.MethodGet, path: target, host: "ecran.example.com", straight: true, plain: true, from: from, cookie: cookie})
			if answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), "proxy alone") && !strings.Contains(answer.Body.String(), contract.Refused) {
				t.Errorf("%s under the name, straight from %s: %d %s", target, from, answer.Code, answer.Body)
			}
		}
	}
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/server", host: "ecran.example.com", from: stranger}); answer.Code != http.StatusOK {
		t.Fatalf("through the proxy: %d %s", answer.Code, answer.Body)
	}
	// What the server encrypted itself is encrypted, under any name.
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/device", host: "ecran.example.com", straight: true}); answer.Code != http.StatusUnauthorized {
		t.Fatalf("encrypted by the server itself: %d %s", answer.Code, answer.Body)
	}
	// A name given with http:// says nothing of the kind, and is answered.
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/server", host: "nas.example.net:32726"}); answer.Code != http.StatusOK {
		t.Fatalf("under a plain name: %d %s", answer.Code, answer.Body)
	}
}

// A proxy the server was not told of would make every caller one of the
// home's: what says it was passed on, from an address that is no proxy's,
// is refused whole.
func TestWhatAnUnnamedProxyPassedOnIsRefused(t *testing.T) {
	b, cookie := reached(t, "", "")
	for _, header := range []string{"X-Forwarded-For", "Forwarded", "Via", "X-Forwarded-Proto", "X-Forwarded-Host", "X-Real-IP"} {
		for _, target := range []string{"/", "/v1/server", "/devices"} {
			for _, from := range []string{"127.0.0.1", atHome, stranger} {
				answer := b.do(ask{method: http.MethodGet, path: target, cookie: cookie, from: from, plain: true, headers: map[string]string{header: "192.168.0.20"}})
				if answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), "ECRAN_PROXY") && !strings.Contains(answer.Body.String(), contract.Refused) {
					t.Errorf("%s with %s from %s: %d %s", target, header, from, answer.Code, answer.Body)
				}
			}
		}
	}
	// From the proxy itself they are what a proxy sends.
	passed := b.do(ask{method: http.MethodGet, path: "/v1/server", from: proxyAt, plain: true, headers: map[string]string{
		"X-Forwarded-For": stranger, "Via": "1.1 proxy", "X-Forwarded-Proto": "https"}})
	if passed.Code != http.StatusOK {
		t.Fatalf("from the proxy: %d %s", passed.Code, passed.Body)
	}
}

// T2: wrong passwords from outside make nobody at home wait, and the other
// way round. Each side of the home's door has its own count.
func TestWrongPasswordsFromOutsideMakeNobodyAtHomeWait(t *testing.T) {
	b, _ := reached(t, "", "anywhere")
	signIn := func(from, typed string) int {
		return b.do(ask{method: http.MethodPost, path: "/sign-in", from: from, encrypted: true, form: url.Values{"password": {typed}}}).Code
	}
	for range 3 {
		signIn(stranger, "not the password")
		b.clock.Advance(domain.ThrottleLongestWait)
	}
	if got := signIn(stranger, "not the password"); got != http.StatusForbidden {
		t.Fatalf("a wrong password from outside: %d", got)
	}
	// Outside waits, whatever address the next try comes from.
	for _, from := range []string{stranger, "198.51.100.9", tailnet} {
		if got := signIn(from, password); got != http.StatusTooManyRequests {
			t.Fatalf("from %s during the wait: %d", from, got)
		}
	}
	if got := signIn(atHome, password); got != http.StatusSeeOther {
		t.Fatalf("the owner at home, meanwhile: %d", got)
	}
	// And the other way round.
	if got := signIn("10.1.2.3", "not the password"); got != http.StatusForbidden {
		t.Fatalf("a wrong password at home: %d", got)
	}
	if got := signIn(atHome, password); got != http.StatusTooManyRequests {
		t.Fatalf("at home during its own wait: %d", got)
	}
	b.clock.Advance(domain.ThrottleLongestWait)
	if got := signIn(stranger, password); got != http.StatusSeeOther {
		t.Fatalf("the owner outside, once the wait there is over: %d", got)
	}
}

// T3, from outside: whoever asks to be paired without end takes no more than
// its share of a typed code's answers, and the device beside whoever typed
// the code is answered.
func TestAFloodOfAskersLeavesTheDeviceItsAnswer(t *testing.T) {
	a := hosting(t)
	asks := func(device *doubles.Device, from string) bool {
		t.Helper()
		ask := ask{method: http.MethodPost, path: "/v1/pairing", bare: true, plain: true, from: from, host: named, headers: map[string]string{"Content-Type": "application/json"}}
		body, _ := json.Marshal(contract.PairingAsk{Session: device.Session, Message: device.Asked})
		ask.body = string(body)
		answer := a.do(ask)
		if answer.Code != http.StatusOK {
			t.Fatalf("asking: %d %s", answer.Code, answer.Body)
		}
		return read[contract.PairingAnswer](t, answer).State == contract.Answered
	}
	flood := func(from string) int {
		answered := 0
		for range 50 {
			if asks(doubles.NewDevice(otherCode), from) {
				answered++
			}
		}
		return answered
	}
	// A guest types the code on their link's page, where they are; their
	// device asks from there too, after a flood from three other places.
	guest, link := "198.51.100.9", a.links(a.cookie, a.letsIn(a.cookie, url.Values{"collection": {"on"}}))
	typed := a.do(ask{method: http.MethodPost, path: link, host: named, from: guest, form: url.Values{"code": {code}}})
	if typed.Code != http.StatusSeeOther {
		t.Fatalf("typing at the link: %d %s", typed.Code, typed.Body)
	}
	if got := flood(stranger) + flood("203.0.113.8") + flood("2001:db8::1") + flood("2001:db8::2") + flood("2001:db8:0:1::1"); got != domain.TypedCodeAnswersElsewhere {
		t.Fatalf("a flood from elsewhere was answered %d times", got)
	}
	if !asks(doubles.NewDevice(code), guest) {
		t.Fatal("the guest's device was not answered")
	}
	// At home the owner types it, and the flood comes through the proxy.
	if answer := a.postAs("/devices/pair", url.Values{"code": {otherCode}, "guest": {domain.OwnersOwn}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("typing at home: %d %s", answer.Code, answer.Body)
	}
	if got := flood(stranger) + flood("203.0.113.8") + flood(guest); got != domain.TypedCodeAnswersElsewhere {
		t.Fatalf("a flood from outside was answered %d times", got)
	}
	device := doubles.NewDevice(otherCode)
	if answered, proved := a.asks(device); !answered || !proved {
		t.Fatalf("the device at home: answered %v, proved %v", answered, proved)
	}
}

func TestWhereRequestsComeFromIsRead(t *testing.T) {
	for _, bad := range [][3]string{
		{"the proxy", "", ""}, {"127.0.0.1/40", "", ""}, {"0.0.0.0/0", "", ""}, {"::/0", "", ""}, {"127.0.0.1, 0.0.0.0/0", "", ""}, {"127.0.0.1;::1", "", ""},
		{"", "everywhere", ""}, {"", "100.64.0.0" + "/99", ""}, {"", "anywhere, 10.0.0.0/8", ""},
		{"", "", "on"}, {"", "", "off"}, {"", "", "anywhere"}, {"", "", "Home"}, {"", "", "home, anywhere"}, {"", "", "192.168.0.0/16"},
	} {
		if _, err := web.ParseCallers(bad[0], bad[1], bad[2]); err == nil {
			t.Errorf("%q, %q and %q were read", bad[0], bad[1], bad[2])
		}
	}
	for _, good := range [][3]string{
		{"", "", ""}, {"127.0.0.1", "", ""}, {" 127.0.0.1 , ::1,172.18.0.0/16 ", "100.64.0.0/10", ""}, {"", "anywhere", ""}, {"", " anywhere ", ""}, {"::ffff:127.0.0.1", "", ""},
		{"", "", "home"}, {"127.0.0.1", "anywhere", " home "},
	} {
		callers, err := web.ParseCallers(good[0], good[1], good[2])
		if err != nil {
			t.Errorf("%q, %q and %q: %v", good[0], good[1], good[2], err)
		}
		if callers.HaveProxy() != (good[0] != "") {
			t.Errorf("%q: a proxy is named: %v", good[0], callers.HaveProxy())
		}
		if callers.PlainPages() != (strings.TrimSpace(good[2]) != "") {
			t.Errorf("%q: the pages in plain HTTP: %v", good[2], callers.PlainPages())
		}
	}
}

// Servers that were not kept up are found by the version they say: this one
// says it to its owner, signed in, and to nobody else.
func TestTheServersVersionIsToldToNobodyWithoutACredential(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com", "anywhere")
	link := strings.Repeat("A", 43)
	for _, a := range []ask{
		{method: http.MethodGet, path: "/v1/server"}, {method: http.MethodGet, path: "/"}, {method: http.MethodGet, path: "/nothing"},
		{method: http.MethodGet, path: "/v1/nothing"}, {method: http.MethodGet, path: "/v1/device"}, {method: http.MethodGet, path: "/static/style.css"},
		{method: http.MethodGet, path: "/invite/" + link, host: "ecran.example.com"}, {method: http.MethodPost, path: "/sign-in", form: url.Values{"password": {"not the password"}}},
	} {
		answer := b.do(a)
		said := answer.Body.String()
		for name, values := range answer.Header() {
			said += "\n" + name + ": " + strings.Join(values, ", ")
		}
		if strings.Contains(said, domain.Version) || answer.Header().Get("Server") != "" {
			t.Errorf("%s %s says the version: %s", a.method, a.path, said)
		}
	}
	if said := read[map[string]any](t, b.do(ask{method: http.MethodGet, path: "/v1/server"})); len(said) != 2 || said["product"] != "ecran" {
		t.Fatalf("what the server is: %v", said)
	}
	if page := b.get("/", cookie).Body.String(); !strings.Contains(page, domain.Version) {
		t.Fatal("the owner is not told the version")
	}
}
