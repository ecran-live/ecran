package web_test

import (
	"net/http"
	"net/url"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/web"
)

// Nothing in the clear: a page of the owner's, and what is typed into it,
// crosses no network in plain HTTP. A browser on another machine that asks so
// is shown one page that says the ways in, unless whoever runs the server
// said otherwise.

const (
	// notInTheClear is what that one page is called.
	notInTheClear = "<h1>This is an Ecran server</h1>"
	// saysItIsClear is in the line a page says of itself where it does cross
	// a network in plain HTTP.
	saysItIsClear = "crossed your network unencrypted"
)

// elsewhereAtHome are other machines of the home, by each kind of address
// the home has.
var elsewhereAtHome = []string{atHome, "10.1.2.3", "172.16.0.9", "169.254.10.10", "fd00::9", "fe80::1", "::ffff:192.168.0.20"}

// ofThePages says whether a route is a page's, and of the owner's: not the
// contract's, not a guest's link, not the style sheet.
func ofThePages(route web.Route) bool {
	return route.AtHomeAlone() && !strings.HasPrefix(route.Path, "/v1/")
}

// inPlainAtHome is a server with its owner whose operator said that its
// pages are answered in plain HTTP at home, and the owner's sign-in as a
// browser on the server's own machine holds it.
func inPlainAtHome(t *testing.T, origins, ownerFrom string) (*bench, *http.Cookie) {
	t.Helper()
	b := startInPlain(t, t.TempDir(), origins, ownerFrom, nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, nil, true, "Ecran upstairs", true, "home")
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", answer.Code, answer.Body)
	}
	return b, cookieOf(t, answer)
}

func TestThePagesAreNotShownInTheClear(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com,http://nas.example.net:32726", "anywhere")
	encrypted := b.signedInEncrypted()
	var shown string
	for _, route := range b.server.Routes() {
		if !ofThePages(route) {
			continue
		}
		// With the owner's own sign-in, under each of its names, and with
		// the password in the form: nothing of it opens anything from there.
		for _, held := range []*http.Cookie{nil, cookie, encrypted} {
			for _, from := range append([]string{tailnet, stranger}, elsewhereAtHome...) {
				for _, at := range []string{"", "nas.example.net:32726"} {
					before := b.recordsFile()
					answer := b.do(ask{method: route.Method, path: path(route), host: at, from: from, cookie: held,
						form: url.Values{"password": {password}, "again": {password}, "code": {code}, "name": {"Another name"}}})
					page := answer.Body.String()
					if answer.Code != http.StatusForbidden || !strings.Contains(page, notInTheClear) {
						t.Fatalf("%s %s in plain HTTP from %s at %q: %d %.200s", route.Method, route.Path, from, at, answer.Code, page)
					}
					// One page, whatever was asked for and whoever asked.
					if shown == "" {
						shown = page
					}
					if page != shown {
						t.Errorf("%s %s from %s is shown another page:\n%s", route.Method, route.Path, from, page)
					}
					if len(answer.Result().Cookies()) != 0 {
						t.Errorf("%s %s from %s set a cookie", route.Method, route.Path, from)
					}
					if b.recordsFile() != before {
						t.Errorf("%s %s in plain HTTP from %s changed the records", route.Method, route.Path, from)
					}
				}
			}
		}
	}
	// The sign-in that was held is still one: nothing signed it out.
	if answer := b.get("/devices", cookie); answer.Code != http.StatusOK {
		t.Fatalf("the owner on the machine, after all that: %d %s", answer.Code, answer.Body)
	}
	// What is no page of the owner's is answered as it was.
	if answer := b.do(ask{method: http.MethodGet, path: "/static/style.css", from: atHome}); answer.Code != http.StatusOK {
		t.Fatalf("the style sheet in plain HTTP: %d", answer.Code)
	}
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/server", from: atHome, plain: true}); answer.Code != http.StatusOK {
		t.Fatalf("what the server is, in plain HTTP: %d", answer.Code)
	}
}

// The page that is shown in the pages' place says the ways in, and nothing
// of the server: the same with an owner and without one, no name of the
// server's, no version, nothing that is fetched or run.
func TestThePageInThePagesPlaceCarriesNothing(t *testing.T) {
	b, _ := reached(t, "https://ecran.example.com,http://nas.example.net:32726", "")
	page := b.do(ask{method: http.MethodGet, path: "/", from: atHome}).Body.String()
	fresh := start(t, t.TempDir(), "")
	if without := fresh.do(ask{method: http.MethodGet, path: "/?word=" + fresh.word, from: atHome}).Body.String(); without != page {
		t.Fatalf("a server with no owner is shown another page:\n%s", without)
	}
	for _, says := range []string{"Manage this server", "<code>http://localhost:32726/</code>", "with a certificate", "ECRAN_PLAIN_PAGES"} {
		if !strings.Contains(page, says) {
			t.Errorf("the page does not say %q:\n%s", says, page)
		}
	}
	// The address in it is words: it leads nowhere and nothing is fetched
	// from it.
	lower := strings.ToLower(strings.ReplaceAll(page, "<code>http://localhost:32726/</code>", ""))
	for _, forbidden := range []string{"<script", "javascript:", " onclick", " onload", " style=", "<style", "http://", "https://", "<iframe", "<img", "<form", "<input",
		"ecran upstairs", "example.com", "example.net", strings.ToLower(domain.Version)} {
		if strings.Contains(lower, forbidden) {
			t.Errorf("the page holds %q", forbidden)
		}
	}
	// It stands alone, as every page that anybody is shown.
	if strings.Contains(page, `href="/devices"`) || strings.Contains(page, `action="/sign-out"`) {
		t.Error("the page has the ways round the owner's pages")
	}
}

// What was sent with a request that is not answered was not read: a wrong
// password is no try, a wrong word spends none, and the right ones open
// nothing.
func TestWhatIsSentInTheClearIsNotRead(t *testing.T) {
	b, _ := owned(t)
	for range 4 {
		for _, typed := range []string{"not the password", password} {
			answer := b.do(ask{method: http.MethodPost, path: "/sign-in", from: atHome, form: url.Values{"password": {typed}}})
			if answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), notInTheClear) || len(answer.Result().Cookies()) != 0 {
				t.Fatalf("%q in plain HTTP from another machine: %d %s", typed, answer.Code, answer.Body)
			}
		}
	}
	// Nobody waits for those: the owner signs in at once.
	if answer := b.post("/sign-in", url.Values{"password": {password}}); answer.Code != http.StatusSeeOther {
		t.Fatalf("the owner on the machine, after wrong passwords from another: %d %s", answer.Code, answer.Body)
	}

	fresh := unclaimed(t)
	for range 2 * domain.FirstStartTries {
		if answer := fresh.do(ask{method: http.MethodPost, path: "/claim", from: atHome, form: claimForm("ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ23-4567", password)}); answer.Code != http.StatusForbidden {
			t.Fatalf("a wrong word in plain HTTP from another machine: %d", answer.Code)
		}
	}
	if answer := fresh.do(ask{method: http.MethodPost, path: "/claim", from: atHome, form: claimForm(fresh.word, password)}); answer.Code != http.StatusForbidden ||
		!strings.Contains(answer.Body.String(), notInTheClear) {
		t.Fatalf("the word itself in plain HTTP from another machine: %d %s", answer.Code, answer.Body)
	}
	if answer := fresh.post("/claim", claimForm(fresh.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the word on the machine, after all that: %d %s", answer.Code, answer.Body)
	}
}

// The pages are answered where nothing crosses a network in the clear: on the
// server's own machine, over the server's own TLS, and under a name its
// operator gave with https://, through the proxy.
func TestThePagesAreAnsweredWhereNothingIsInTheClear(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com,http://nas.example.net:32726", "")
	for _, from := range []string{"127.0.0.1", "::1", "::ffff:127.0.0.1", "127.8.9.10"} {
		answer := b.do(ask{method: http.MethodGet, path: "/devices", from: from, cookie: cookie})
		if answer.Code != http.StatusOK || strings.Contains(answer.Body.String(), saysItIsClear) {
			t.Errorf("on the machine, from %s: %d %.200s", from, answer.Code, answer.Body)
		}
	}
	encrypted := b.signedInEncrypted()
	for _, from := range elsewhereAtHome {
		answer := b.do(ask{method: http.MethodGet, path: "/devices", from: from, cookie: encrypted, encrypted: true})
		if answer.Code != http.StatusOK || strings.Contains(answer.Body.String(), saysItIsClear) {
			t.Errorf("encrypted, from %s: %d %.200s", from, answer.Code, answer.Body)
		}
		answer = b.do(ask{method: http.MethodGet, path: "/devices", host: "ecran.example.com", from: from, cookie: encrypted})
		if answer.Code != http.StatusOK || strings.Contains(answer.Body.String(), saysItIsClear) {
			t.Errorf("through the proxy, from %s: %d %.200s", from, answer.Code, answer.Body)
		}
	}
}

// What a proxy passed on is on this machine only where the proxy is: the
// loopback a proxy on another machine wrote is that machine's own, and the
// request crossed a network to come here.
func TestALoopbackAnotherMachinesProxyWroteIsNotThisMachine(t *testing.T) {
	b, cookie := reached(t, "https://ecran.example.com,http://nas.example.net:32726", "")
	for _, said := range []string{"127.0.0.1", "::1", stranger + ", 127.0.0.1"} {
		answer := b.do(ask{method: http.MethodGet, path: "/devices", host: "nas.example.net:32726", from: proxyAt, cookie: cookie,
			headers: map[string]string{"X-Forwarded-For": said}})
		if answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), notInTheClear) {
			t.Errorf("the proxy on another machine says %q: %d %.200s", said, answer.Code, answer.Body)
		}
	}
	// A proxy on this machine that says this machine is believed, as it is
	// of every address it says.
	for said, answered := range map[string]bool{"127.0.0.1": true, "::1": true, atHome: false, atHome + ", 127.0.0.1": true, "127.0.0.1, " + atHome: false} {
		answer := b.do(ask{method: http.MethodGet, path: "/devices", host: "nas.example.net:32726", from: proxyHere, cookie: cookie,
			headers: map[string]string{"X-Forwarded-For": said}})
		if got := answer.Code == http.StatusOK; got != answered {
			t.Errorf("the proxy on this machine says %q: answered %v (%d)", said, got, answer.Code)
		}
	}
}

// Where whoever runs the server said so, its pages are answered in plain
// HTTP to another machine wherever they are answered at all, and each says
// that it crossed a network unencrypted; it says so nowhere else.
func TestTheOperatorsWordBringsThePagesInPlainHTTPBack(t *testing.T) {
	b, cookie := inPlainAtHome(t, "https://ecran.example.com", "")
	for _, target := range []string{"/", "/devices", "/devices/pair", "/guests", "/people", "/collection", "/catalogue", "/plugins", "/server", "/password", "/confirm"} {
		for _, from := range elsewhereAtHome {
			answer := b.do(ask{method: http.MethodGet, path: target, from: from, cookie: cookie})
			if page := answer.Body.String(); strings.Contains(page, notInTheClear) || strings.Count(page, saysItIsClear) != 1 {
				t.Errorf("%s in plain HTTP from %s: %d, and it says that it is in the clear %d times", target, from, answer.Code, strings.Count(page, saysItIsClear))
			}
		}
		// On the machine nothing crosses a network, and the page does not
		// say that it did.
		if page := b.get(target, cookie).Body.String(); strings.Contains(page, saysItIsClear) {
			t.Errorf("%s on the machine says that it is in the clear", target)
		}
	}
	// The pages nobody is signed in at say it too: the password is typed
	// there.
	if page := b.do(ask{method: http.MethodGet, path: "/", from: atHome}).Body.String(); !strings.Contains(page, "<h1>Sign in</h1>") || !strings.Contains(page, saysItIsClear) {
		t.Errorf("the sign-in in plain HTTP from another machine:\n%s", page)
	}
	signedIn := b.do(ask{method: http.MethodPost, path: "/sign-in", from: atHome, form: url.Values{"password": {password}}})
	if signedIn.Code != http.StatusSeeOther {
		t.Fatalf("signing in, in plain HTTP from another machine: %d %s", signedIn.Code, signedIn.Body)
	}
	fresh := startInPlain(t, t.TempDir(), "", "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, nil, true, "Ecran upstairs", true, "home")
	if page := fresh.do(ask{method: http.MethodGet, path: "/", from: atHome}).Body.String(); !strings.Contains(page, "<h1>Make this server yours</h1>") || !strings.Contains(page, saysItIsClear) {
		t.Errorf("the first start in plain HTTP from another machine:\n%s", page)
	}
	// Encrypted, and through the proxy, nothing is in the clear.
	encrypted := b.signedInEncrypted()
	for _, a := range []ask{{encrypted: true, from: atHome}, {host: "ecran.example.com", from: atHome}} {
		a.method, a.path, a.cookie = http.MethodGet, "/devices", encrypted
		if answer := b.do(a); answer.Code != http.StatusOK || strings.Contains(answer.Body.String(), saysItIsClear) {
			t.Errorf("%+v: %d, and it says that it is in the clear: %v", a, answer.Code, strings.Contains(answer.Body.String(), saysItIsClear))
		}
	}
	// It opens the pages to nobody they were not answered before: from
	// outside the home they are refused as ever.
	for _, from := range []string{stranger, tailnet} {
		answer := b.do(ask{method: http.MethodGet, path: "/devices", from: from, cookie: cookie})
		if answer.Code != http.StatusForbidden || !strings.Contains(answer.Body.String(), notAtHome) {
			t.Errorf("from %s: %d %s", from, answer.Code, answer.Body)
		}
	}
	// And from where the operator said beside the home, in plain HTTP too.
	wider, widerCookie := inPlainAtHome(t, "", "100.64.0.0/10")
	if answer := wider.do(ask{method: http.MethodGet, path: "/devices", from: tailnet, cookie: widerCookie}); answer.Code != http.StatusOK || !strings.Contains(answer.Body.String(), saysItIsClear) {
		t.Errorf("from where the operator said, in plain HTTP: %d", answer.Code)
	}
	// A server that was told nothing says it on no page: it answers none in
	// the clear.
	plain, plainCookie := owned(t)
	for _, target := range []string{"/", "/devices", "/server"} {
		if page := plain.get(target, plainCookie).Body.String(); strings.Contains(page, saysItIsClear) {
			t.Errorf("%s says that it is in the clear on a server that answers none so", target)
		}
	}
}
