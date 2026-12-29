package web_test

import (
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/web"
)

// T6: a page in the owner's browser acts on the server.

// Nothing is changed by a GET: every GET route, asked by anybody and by the
// owner, with what a form would carry in its address, leaves the records,
// the sign-ins and the first start as they were.
func TestAGetChangesNothing(t *testing.T) {
	unclaimedBench := unclaimed(t)
	ownedBench, cookie := owned(t)
	for name, c := range map[string]struct {
		b      *bench
		cookie *http.Cookie
	}{
		"no owner":            {unclaimedBench, nil},
		"an owner, nobody":    {ownedBench, nil},
		"an owner, signed in": {ownedBench, cookie},
	} {
		records, sessions := c.b.recordsFile(), c.b.owner.SessionCount()
		query := "?" + url.Values{"word": {c.b.word}, "password": {password}, "again": {password}, "then": {"/password"}}.Encode()
		for range 12 {
			for _, route := range c.b.server.Routes() {
				if route.Method != http.MethodGet {
					continue
				}
				c.b.get(path(route)+query, c.cookie)
			}
			for _, changing := range []string{"/claim", "/sign-in", "/sign-out", "/confirm", "/password"} {
				c.b.do(ask{method: http.MethodGet, path: changing + query, cookie: c.cookie})
				c.b.do(ask{method: http.MethodHead, path: changing + query, cookie: c.cookie, bare: true})
			}
		}
		if c.b.recordsFile() != records {
			t.Errorf("%s: the records changed", name)
		}
		if c.b.owner.SessionCount() != sessions {
			t.Errorf("%s: the sign-ins changed", name)
		}
	}
	// The first start heard no word in all of that: the right one is still
	// taken, though more requests were made than it has tries.
	if answer := unclaimedBench.post("/claim", claimForm(unclaimedBench.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the first start was used up by GETs: %d", answer.Code)
	}
	if got := title(ownedBench.get("/", cookie)); got != "Overview" {
		t.Fatalf("the owner was signed out by a GET: %q", got)
	}
}

// A request that changes something is taken only from a page of the
// server's own.
func TestAChangeIsTakenOnlyFromTheServersOwnPage(t *testing.T) {
	cases := []struct {
		name    string
		headers map[string]string
		taken   bool
	}{
		{"the server's own page", map[string]string{"Sec-Fetch-Site": "same-origin"}, true},
		{"its own page, by a browser that says only the origin", map[string]string{"Origin": own}, true},
		{"the same, the origin's case differing", map[string]string{"Origin": "HTTP://" + host}, true},
		{"another site", map[string]string{"Sec-Fetch-Site": "cross-site"}, false},
		{"another site that names the server's origin", map[string]string{"Sec-Fetch-Site": "cross-site", "Origin": own}, false},
		{"a sibling site", map[string]string{"Sec-Fetch-Site": "same-site"}, false},
		{"an address typed or a bookmark", map[string]string{"Sec-Fetch-Site": "none"}, false},
		{"another origin", map[string]string{"Origin": "https://elsewhere.example"}, false},
		{"the same address on another port", map[string]string{"Origin": "http://192.0.2.10:8080"}, false},
		{"the same address over another scheme", map[string]string{"Origin": "https://" + host}, false},
		{"no origin at all", map[string]string{"Origin": "null"}, false},
		{"neither header", nil, false},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			b, cookie := owned(t)
			headers := map[string]string{"Content-Type": "application/x-www-form-urlencoded"}
			for name, value := range c.headers {
				headers[name] = value
			}
			// Signing out is the change that is plainest to see.
			answer := b.do(ask{method: http.MethodPost, path: "/sign-out", cookie: cookie, headers: headers, bare: true})
			signedIn := title(b.get("/", cookie)) == "Overview"
			if c.taken && (answer.Code != http.StatusSeeOther || signedIn) {
				t.Fatalf("not taken: %d", answer.Code)
			}
			if !c.taken && (answer.Code != http.StatusForbidden || !signedIn) {
				t.Fatalf("taken: %d", answer.Code)
			}
			// And the acts that need no sign-in are held to the same.
			for _, open := range []string{"/claim", "/sign-in"} {
				answer := b.do(ask{method: http.MethodPost, path: open, headers: headers, bare: true,
					form: url.Values{"word": {b.word}, "password": {password}, "again": {password}}})
				if !c.taken && answer.Code != http.StatusForbidden {
					t.Errorf("%s was taken: %d", open, answer.Code)
				}
			}
		})
	}
}

// The Host is held to addresses, localhost and the names the operator set:
// a page elsewhere that points a name of its own at the server's address
// gets nothing.
func TestTheHostIsHeld(t *testing.T) {
	b := start(t, t.TempDir(), "https://ecran.example.com, http://nas.example.net:32726")
	cases := map[string]bool{
		"192.0.2.10:32726":                  true,
		"192.0.2.10":                        true,
		"[2001:db8::10]:32726":              true,
		"[2001:db8::10]":                    true,
		"localhost:32726":                   true,
		"LOCALHOST":                         true,
		"127.0.0.1:32726":                   true,
		"ecran.example.com":                 true,
		"Ecran.Example.com":                 true,
		"nas.example.net:32726":             true,
		"nas.example.net":                   false, // set with its port
		"ecran.example.com:8443":            false, // set without one
		"rebound.example":                   false,
		"rebound.example:32726":             false,
		"192.0.2.10.rebound.example":        false,
		"localhost.rebound.example":         false,
		"ecran.example.com.rebound.example": false,
		"":                                  false,
	}
	for hostName, answers := range cases {
		for _, target := range []string{"/", "/v1/server", "/static/style.css", "/nothing"} {
			r := ask{method: http.MethodGet, path: target, host: hostName}
			r.noHost = hostName == ""
			answer := b.do(r)
			refused := answer.Code == http.StatusForbidden
			if answers == refused {
				t.Errorf("Host %q, %s: %d", hostName, target, answer.Code)
			}
		}
	}
	// A change under a name that is not the server's is refused before the
	// origin is looked at.
	answer := b.do(ask{method: http.MethodPost, path: "/claim", host: "rebound.example", form: claimForm(b.word, password)})
	if answer.Code != http.StatusForbidden || b.recordsFile() != "" {
		t.Fatalf("a claim under another name: %d", answer.Code)
	}
}

func TestOriginsThatAreNotOrigins(t *testing.T) {
	for _, bad := range []string{"ecran.example.com", "ftp://ecran.example.com", "https://", "https://ecran.example.com/path",
		"https://user@ecran.example.com", "https://ecran.example.com?x=1", "https://ecran.example.com#x"} {
		if _, err := web.ParseOrigins(bad); err == nil {
			t.Errorf("%q was taken as an origin", bad)
		}
	}
	if _, err := web.ParseOrigins(""); err != nil {
		t.Errorf("no origins: %v", err)
	}
}

// Every answer carries the policy: the pages, the contract, a refusal, what
// is not found.
func TestEveryAnswerCarriesThePolicy(t *testing.T) {
	b, cookie := owned(t)
	asks := []ask{
		{method: http.MethodGet, path: "/"},
		{method: http.MethodGet, path: "/", cookie: cookie},
		{method: http.MethodGet, path: "/password", cookie: cookie},
		{method: http.MethodGet, path: "/devices", cookie: cookie},
		{method: http.MethodGet, path: "/devices/pair", cookie: cookie},
		{method: http.MethodGet, path: "/v1/device"},
		{method: http.MethodPost, path: "/v1/pairing", bare: true, body: "{}", headers: map[string]string{"Content-Type": "application/json"}},
		{method: http.MethodPost, path: "/v1/pairing/proof", bare: true, body: "{}", headers: map[string]string{"Content-Type": "application/json"}},
		{method: http.MethodGet, path: "/static/style.css"},
		{method: http.MethodGet, path: "/v1/server"},
		{method: http.MethodGet, path: "/v1/nothing"},
		{method: http.MethodGet, path: "/nothing"},
		{method: http.MethodGet, path: "/", host: "rebound.example"},
		{method: http.MethodPost, path: "/sign-in", form: url.Values{"password": {"wrong"}}},
		{method: http.MethodPost, path: "/sign-in", headers: map[string]string{"Sec-Fetch-Site": "cross-site"}},
	}
	for _, a := range asks {
		answer := b.do(a)
		h := answer.Header()
		policy := h.Get("Content-Security-Policy")
		for _, part := range []string{"default-src 'none'", "form-action 'self'", "frame-ancestors 'none'", "base-uri 'none'"} {
			if !strings.Contains(policy, part) {
				t.Errorf("%s %s (%d): the policy lacks %q: %q", a.method, a.path, answer.Code, part, policy)
			}
		}
		if strings.Contains(policy, "script-src") || strings.Contains(policy, "unsafe") || strings.Contains(policy, "*") {
			t.Errorf("%s %s: the policy lets a script in: %q", a.method, a.path, policy)
		}
		for name, want := range map[string]string{
			"X-Content-Type-Options": "nosniff",
			"X-Frame-Options":        "DENY",
			"Referrer-Policy":        "same-origin",
			"Cache-Control":          "no-store",
		} {
			if h.Get(name) != want {
				t.Errorf("%s %s (%d): %s is %q", a.method, a.path, answer.Code, name, h.Get(name))
			}
		}
	}
}

// imdbSearch is the one way out of the pages: a link to IMDb's search,
// which the owner's browser follows and the server never does.
const imdbSearch = `<a href="https://www.imdb.com/find/?s=tt&amp;q=`

// The pages hold no script and nothing from elsewhere, so the policy that
// forbids both breaks nothing.
func TestThePagesHoldNoScript(t *testing.T) {
	folder := t.TempDir()
	os.WriteFile(filepath.Join(folder, "A Film (2001).mkv"), []byte("a film"), 0o644)
	b := startCollecting(t, t.TempDir(), "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, []string{folder})
	cookie := cookieOf(t, b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}}))
	b.collection.Read()
	fresh := unclaimed(t)
	pages := []string{
		fresh.get("/", nil).Body.String(),
		b.get("/", nil).Body.String(),
		b.get("/", cookie).Body.String(),
		b.get("/confirm", cookie).Body.String(),
		b.get("/password", cookie).Body.String(),
		b.get("/devices", cookie).Body.String(),
		b.get("/devices/pair", cookie).Body.String(),
		b.get("/collection", cookie).Body.String(),
	}
	if !strings.Contains(pages[len(pages)-1], imdbSearch) {
		t.Fatal("the collection's page has no way to look a title up")
	}
	b.paired(cookie, code, "A device")
	pages = append(pages, b.get("/devices", cookie).Body.String(), b.get("/devices/pair", cookie).Body.String())
	b.types(cookie, code)
	pages = append(pages, b.get("/devices/pair", cookie).Body.String())
	for i, page := range pages {
		lower := strings.ToLower(strings.ReplaceAll(page, imdbSearch, ""))
		for _, forbidden := range []string{"<script", "javascript:", " onclick", " onload", " style=", "<style", "http://", "https://", "<iframe", "<img"} {
			if strings.Contains(lower, forbidden) {
				t.Errorf("page %d holds %q", i, forbidden)
			}
		}
		if !strings.Contains(page, "<h1>") {
			t.Errorf("page %d was not drawn: %.80q", i, page)
		}
	}
}

// What somebody sends is drawn as text.
func TestWhatIsSentIsDrawnAsText(t *testing.T) {
	b, cookie := owned(t)
	page := b.get("/confirm?then="+url.QueryEscape(`"><script>alert(1)</script>`), cookie).Body.String()
	if strings.Contains(page, "<script>") {
		t.Fatal("a script from the address is in the page")
	}
}

// The cookie: not for scripts, not for other sites; and over HTTPS bound to
// this one host and to HTTPS by its name.
func TestTheCookie(t *testing.T) {
	t.Run("over plain HTTP", func(t *testing.T) {
		_, cookie := owned(t)
		if cookie.Name != "ecran" || !cookie.HttpOnly || cookie.SameSite != http.SameSiteStrictMode || cookie.Path != "/" ||
			cookie.Domain != "" || cookie.Secure || cookie.MaxAge <= 0 {
			t.Fatalf("%+v", cookie)
		}
		if len(cookie.Value) < 43 {
			t.Fatalf("the token is %d characters", len(cookie.Value))
		}
	})
	t.Run("over HTTPS, by a name the operator set", func(t *testing.T) {
		b := start(t, t.TempDir(), "https://ecran.example.com")
		answer := b.do(ask{method: http.MethodPost, path: "/claim", host: "ecran.example.com", form: claimForm(b.word, password)})
		if answer.Code != http.StatusSeeOther {
			t.Fatalf("the claim: %d", answer.Code)
		}
		cookie := cookieOf(t, answer)
		if cookie.Name != "__Host-ecran" || !cookie.Secure || !cookie.HttpOnly || cookie.SameSite != http.SameSiteStrictMode ||
			cookie.Path != "/" || cookie.Domain != "" {
			t.Fatalf("%+v", cookie)
		}
		// The same server reached by its address is plain HTTP: the secure
		// cookie is not read there, and the plain one is not read here.
		plain := &http.Cookie{Name: "ecran", Value: cookie.Value}
		if got := title(b.do(ask{method: http.MethodGet, path: "/", host: "ecran.example.com", cookie: plain})); got != "Sign in" {
			t.Fatalf("a plain cookie over HTTPS: %q", got)
		}
		if got := title(b.do(ask{method: http.MethodGet, path: "/", host: "ecran.example.com", cookie: cookie})); got != "Overview" {
			t.Fatalf("the secure cookie over HTTPS: %q", got)
		}
		// The origin the browser names over HTTPS is the one that is taken.
		out := b.do(ask{method: http.MethodPost, path: "/sign-out", host: "ecran.example.com", cookie: cookie, bare: true,
			headers: map[string]string{"Origin": "https://ecran.example.com", "Content-Type": "application/x-www-form-urlencoded"}})
		if out.Code != http.StatusSeeOther {
			t.Fatalf("signing out over HTTPS by the origin: %d", out.Code)
		}
	})
}

// A password manager finds the fields: one where a password is chosen says
// that it is new, one where it is asked says that it is the current one,
// and the three pages where the owner's password is chosen or signs in
// carry a user name for the login to be saved under. Nothing but the
// catalogue's key, which is no password of the owner's, is kept from one.
func TestAPasswordManagerFindsThePasswordFields(t *testing.T) {
	names, err := filepath.Glob("templates/*.html")
	if err != nil || len(names) < 10 {
		t.Fatalf("the pages: %d, %v", len(names), err)
	}
	input := regexp.MustCompile(`<input[^>]*>`)
	passwords, named := 0, []string{}
	for _, name := range names {
		text, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		carries, before := false, true
		for _, field := range input.FindAllString(string(text), -1) {
			switch {
			case strings.Contains(field, `autocomplete="username"`):
				// A field of text, not one of the kind "hidden", which a
				// manager passes over; before the password it belongs to.
				if field != `<input name="username" type="text" value="owner" autocomplete="username" hidden>` || !before || carries {
					t.Errorf("%s: the user name is %s", name, field)
				}
				carries = true
			case strings.Contains(field, `type="password"`):
				passwords++
				before = false
				kept := strings.Contains(field, `name="key"`) && strings.Contains(field, `autocomplete="off"`)
				if !kept && !strings.Contains(field, `autocomplete="new-password"`) && !strings.Contains(field, `autocomplete="current-password"`) {
					t.Errorf("%s: a password's field says nothing to a manager: %s", name, field)
				}
				if strings.Contains(field, `autocomplete="new-password"`) && !carries {
					t.Errorf("%s: a password is chosen with no user name to save it under", name)
				}
			}
		}
		if carries {
			named = append(named, filepath.Base(name))
		}
	}
	if want := []string{"claim.html", "password.html", "sign-in.html"}; !slices.Equal(named, want) || passwords < 10 {
		t.Fatalf("a user name on %v, want %v; %d fields of a password", named, want, passwords)
	}
	// The pages as they are drawn carry it, and the server reads nothing of
	// it: any user name makes the owner and signs in.
	b := unclaimed(t)
	const field = `autocomplete="username"`
	if !strings.Contains(b.get("/", nil).Body.String(), field) {
		t.Fatal("the first start's page carries no user name")
	}
	form := claimForm(b.word, password)
	form.Set("username", "somebody else")
	claimed := b.post("/claim", form)
	if claimed.Code != http.StatusSeeOther {
		t.Fatalf("a claim with a user name: %d", claimed.Code)
	}
	if !strings.Contains(b.get("/", nil).Body.String(), field) || !strings.Contains(b.get("/password", cookieOf(t, claimed)).Body.String(), field) {
		t.Fatal("the sign-in's page or the password's carries no user name")
	}
	if answer := b.post("/sign-in", url.Values{"password": {password}, "username": {"somebody else"}}); answer.Code != http.StatusSeeOther {
		t.Fatalf("a sign-in with a user name: %d", answer.Code)
	}
}
