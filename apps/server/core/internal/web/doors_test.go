package web_test

import (
	"net/http"
	"net/url"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/web"
)

// T2: somebody reaches the server after it has an owner. Nothing is done
// without a credential but the acts that make one, each bounded.

// The routes anybody may ask, by name. A route added behind no door fails
// this test until it is written here, on purpose.
var open = []string{
	"GET /v1/server",        // what this is, and which contract it speaks
	"GET /{$}",              // the page: what it shows depends on who asks
	"GET /static/style.css", // the page's style sheet
	"POST /claim",           // makes the owner: the first start's word
	"POST /sign-in",         // makes a sign-in: the owner's password
	// A pairing begun, in its two steps. A device that asks is kept nothing
	// of; 4 KiB a message; a code the owner typed stands for a minute and
	// answers four askers, each of whom gets one proof.
	"POST /v1/pairing",
	"POST /v1/pairing/proof",
	// A first start from an app, at home alone: where it stands, which the
	// page says there to any browser; and its two steps, over the word that
	// the page's form takes, within the same ten tries and ten minutes,
	// for one device and no owner.
	"GET /v1/first-start",
	"POST /v1/first-start",
	"POST /v1/first-start/proof",
	// A play: the reference in its address is the server's own, sealed for
	// one device and looked up at every request (still paired, within its
	// day, its plugin on); it plays one version, two at once a device, and
	// changes nothing.
	"GET /v1/play/{play}",
	// A guest's link: the secret in its address is looked up at both, over
	// HTTPS alone; it pairs one device of that one guest's within seven
	// days, by a code typed there, ten codes at the most.
	"GET /invite/{invitation}",
	"POST /invite/{invitation}",
	"HEAD /v1/play/{play}",
}

func TestOnlyTheNamedRoutesAreOpen(t *testing.T) {
	b := unclaimed(t)
	var got []string
	for _, route := range b.server.Routes() {
		if route.Door.Open() {
			got = append(got, route.Method+" "+route.Path)
		}
	}
	want := slices.Clone(open)
	slices.Sort(got)
	slices.Sort(want)
	if !slices.Equal(got, want) {
		t.Fatalf("open routes:\n got  %v\n want %v", got, want)
	}
}

func path(route web.Route) string {
	return strings.TrimSuffix(route.Path, "{$}")
}

func TestEveryOtherRouteIsRefusedWithoutASignIn(t *testing.T) {
	b, _ := owned(t)
	made := &http.Cookie{Name: "ecran", Value: "made-up"}
	closed := 0
	for _, route := range b.server.Routes() {
		if route.Door != web.TheOwner && route.Door != web.TheOwnerJustAsked {
			continue
		}
		closed++
		for name, cookie := range map[string]*http.Cookie{"no cookie": nil, "a made-up cookie": made} {
			before := b.recordsFile()
			answer := b.do(ask{method: route.Method, path: path(route), cookie: cookie, form: url.Values{"password": {password}, "again": {password}, "code": {"48291357"}, "id": {"made-up"}}})
			switch {
			case route.Method == http.MethodGet && (answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/"):
				t.Errorf("%s %s with %s: %d to %q", route.Method, route.Path, name, answer.Code, answer.Header().Get("Location"))
			case route.Method != http.MethodGet && answer.Code != http.StatusForbidden:
				t.Errorf("%s %s with %s: %d", route.Method, route.Path, name, answer.Code)
			}
			if b.recordsFile() != before {
				t.Errorf("%s %s with %s changed the records", route.Method, route.Path, name)
			}
		}
	}
	if closed == 0 {
		t.Fatal("no route stands behind a door")
	}
}

func TestWhatIsNotARouteIsNotFound(t *testing.T) {
	b, cookie := owned(t)
	for _, a := range []ask{
		{method: http.MethodGet, path: "/claim"},
		{method: http.MethodGet, path: "/sign-in"},
		{method: http.MethodGet, path: "/sign-out"},
		{method: http.MethodGet, path: "/records.json"},
		{method: http.MethodGet, path: "/static/"},
		{method: http.MethodGet, path: "/static/../templates/home.html"},
		{method: http.MethodPut, path: "/password"},
		{method: http.MethodDelete, path: "/"},
		{method: http.MethodPost, path: "/v1/server"},
		{method: http.MethodGet, path: "/v1/"},
		{method: http.MethodGet, path: "/v2/server"},
	} {
		a.cookie = cookie
		if answer := b.do(a); answer.Code != http.StatusNotFound {
			t.Errorf("%s %s: %d", a.method, a.path, answer.Code)
		}
	}
}

func TestSignInAndOut(t *testing.T) {
	b, _ := owned(t)
	if answer := b.post("/sign-in", url.Values{"password": {"not the password"}}); answer.Code != http.StatusForbidden || len(answer.Result().Cookies()) != 0 {
		t.Fatalf("a wrong password: %d", answer.Code)
	}
	b.clock.Advance(time.Second)
	answer := b.post("/sign-in", url.Values{"password": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the right password: %d", answer.Code)
	}
	cookie := cookieOf(t, answer)
	if got := title(b.get("/", cookie)); got != "Overview" {
		t.Fatalf("signed in, the page: %q", got)
	}
	out := b.postAs("/sign-out", nil, cookie)
	if out.Code != http.StatusSeeOther || cookieOf(t, out).MaxAge >= 0 {
		t.Fatalf("signing out: %d", out.Code)
	}
	if got := title(b.get("/", cookie)); got != "Sign in" {
		t.Fatalf("the old cookie after signing out, the page: %q", got)
	}
}

// Wrong passwords are counted by the account, and the wait is said.
func TestWrongPasswordsAreMadeToWait(t *testing.T) {
	b, _ := owned(t)
	b.post("/sign-in", url.Values{"password": {"not the password"}})
	looked := b.hasher.Verified()
	answer := b.post("/sign-in", url.Values{"password": {password}})
	if answer.Code != http.StatusTooManyRequests || answer.Header().Get("Retry-After") == "" {
		t.Fatalf("the right password during the wait: %d, Retry-After %q", answer.Code, answer.Header().Get("Retry-After"))
	}
	if len(answer.Result().Cookies()) != 0 || b.hasher.Verified() != looked {
		t.Fatal("the password was looked at during the wait")
	}
}

// A form has an end.
func TestAFormWithoutEndIsRefused(t *testing.T) {
	b, _ := owned(t)
	answer := b.post("/sign-in", url.Values{"password": {strings.Repeat("a", 64<<10)}})
	if answer.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("%d", answer.Code)
	}
	if b.hasher.Verified() != 0 {
		t.Fatal("it was hashed")
	}
}

func TestWhatIsNotAFormIsRefused(t *testing.T) {
	b, _ := owned(t)
	answer := b.do(ask{method: http.MethodPost, path: "/sign-in", body: `{"password":"` + password + `"}`,
		headers: map[string]string{"Content-Type": "application/json", "Sec-Fetch-Site": "same-origin"}, bare: true})
	if answer.Code != http.StatusUnsupportedMediaType {
		t.Fatalf("%d", answer.Code)
	}
}

// The password is asked again before what widens the server.
func TestAnotherPasswordAsksForThePresentOneAgain(t *testing.T) {
	b, cookie := owned(t)
	const next = "another long password"
	form := url.Values{"password": {next}, "again": {next}}

	// A moment after signing in the password counts as just given.
	if answer := b.get("/password", cookie); answer.Code != http.StatusOK {
		t.Fatalf("just signed in: %d", answer.Code)
	}
	b.clock.Advance(domain.AskedLife)
	answer := b.get("/password", cookie)
	if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/confirm?then=%2Fpassword" {
		t.Fatalf("later: %d to %q", answer.Code, answer.Header().Get("Location"))
	}
	before := b.recordsFile()
	if answer := b.postAs("/password", form, cookie); answer.Code != http.StatusForbidden || b.recordsFile() != before {
		t.Fatalf("the change without the password given again: %d", answer.Code)
	}
	if answer := b.postAs("/confirm", url.Values{"password": {"not the password"}, "then": {"/password"}}, cookie); answer.Code != http.StatusForbidden {
		t.Fatalf("a wrong password given again: %d", answer.Code)
	}
	b.clock.Advance(time.Second)
	answer = b.postAs("/confirm", url.Values{"password": {password}, "then": {"/password"}}, cookie)
	if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/password" {
		t.Fatalf("the password given again: %d to %q", answer.Code, answer.Header().Get("Location"))
	}
	if answer := b.postAs("/password", form, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("the change: %d %s", answer.Code, answer.Body)
	}
	if b.recordsFile() == before {
		t.Fatal("the records did not change")
	}
	if answer := b.post("/sign-in", url.Values{"password": {next}}); answer.Code != http.StatusSeeOther {
		t.Fatalf("the new password: %d", answer.Code)
	}
}

// After the password is given again the page goes on to one of the server's
// own pages, and nowhere else.
func TestThePageGoesOnOnlyToItsOwnPages(t *testing.T) {
	b, cookie := owned(t)
	for _, then := range []string{"https://elsewhere.example/", "//elsewhere.example/", "/\\elsewhere.example", "/sign-out", "/nothing", ""} {
		answer := b.postAs("/confirm", url.Values{"password": {password}, "then": {then}}, cookie)
		if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/" {
			t.Errorf("then=%q: %d to %q", then, answer.Code, answer.Header().Get("Location"))
		}
		if page := b.get("/confirm?then="+url.QueryEscape(then), cookie); strings.Contains(page.Body.String(), "elsewhere") {
			t.Errorf("then=%q is in the page", then)
		}
	}
}
