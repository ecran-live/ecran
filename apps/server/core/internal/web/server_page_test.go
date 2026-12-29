package web_test

import (
	"context"
	"net/http"
	"net/netip"
	"net/url"
	"runtime"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/web"
)

// The server's own page: its name, whether devices find it, its records.

// unnamed is a server with its owner whose name is the owner's to give.
func unnamed(t *testing.T) (*bench, *http.Cookie) {
	t.Helper()
	b := startCalled(t, t.TempDir(), "", "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, nil, true, "")
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", answer.Code, answer.Body)
	}
	return b, cookieOf(t, answer)
}

func TestTheServerIsNamedAtItsPageWithThePassword(t *testing.T) {
	b, cookie := unnamed(t)
	page := b.get("/server", cookie)
	if page.Code != http.StatusOK || title(page) != "This server" || !strings.Contains(page.Body.String(), "called <strong>Ecran</strong>") || !strings.Contains(page.Body.String(), `action="/server/name"`) {
		t.Fatalf("%d %s", page.Code, page.Body)
	}
	if !strings.Contains(page.Body.String(), "<code>"+b.dir+"</code>") && runtime.GOOS != "windows" {
		t.Fatalf("where the records are: %s", page.Body)
	}
	for _, form := range []url.Values{
		{"name": {"Theirs now"}, "password": {"not the password at all"}},
		{"name": {"Theirs now"}},
	} {
		b.clock.Advance(domain.ThrottleLongestWait)
		answer := b.postAs("/server/name", form, cookie)
		if answer.Code != http.StatusForbidden || title(answer) != "This server" || !strings.Contains(answer.Body.String(), `value="Theirs now"`) {
			t.Fatalf("%v: %d %s", form, answer.Code, answer.Body)
		}
	}
	if answer := b.postAs("/server/name", url.Values{"name": {"Theirs now"}, "password": {password}}, nil); answer.Code != http.StatusForbidden {
		t.Fatalf("without a sign-in: %d", answer.Code)
	}
	b.clock.Advance(domain.ThrottleLongestWait)
	if answer := b.postAs("/server/name", url.Values{"name": {"two\nlines"}, "password": {password}}, cookie); answer.Code != http.StatusBadRequest {
		t.Fatalf("a name of two lines: %d", answer.Code)
	}
	if b.self.Name() != "Ecran" || len(b.network.Called()) != 0 || strings.Contains(b.recordsFile(), "Theirs") {
		t.Fatalf("the server was named: %q %q", b.self.Name(), b.network.Called())
	}
	// Long after the sign-in: the form carries the password.
	b.clock.Advance(domain.AskedLife)
	named := b.postAs("/server/name", url.Values{"name": {`Ecran <b>upstairs</b>`}, "password": {password}}, cookie)
	if named.Code != http.StatusSeeOther || named.Header().Get("Location") != "/server" {
		t.Fatalf("%d %s", named.Code, named.Body)
	}
	if !slices.Equal(b.network.Called(), []string{`Ecran <b>upstairs</b>`}) || !strings.Contains(b.recordsFile(), `"name"`) {
		t.Fatalf("told the network %q; the records: %s", b.network.Called(), b.recordsFile())
	}
	// A name is its owner's text, and is drawn as text.
	if body := b.get("/server", cookie).Body.String(); strings.Contains(body, "<b>upstairs") || !strings.Contains(body, "Ecran &lt;b&gt;upstairs&lt;/b&gt;") {
		t.Fatalf("%s", body)
	}
}

// A variable that is set rules: the page says so, in the variable's name,
// and has no form.
func TestWhereAVariableNamesTheServerThePageSaysSo(t *testing.T) {
	b, cookie := owned(t)
	page := b.get("/server", cookie).Body.String()
	if !strings.Contains(page, "called <strong>Ecran upstairs</strong>") || !strings.Contains(page, "The name was given when the server was started (<code>ECRAN_NAME</code>)") {
		t.Fatalf("%s", page)
	}
	if strings.Contains(page, `action="/server/name"`) {
		t.Fatalf("a form for the name under the variable: %s", page)
	}
	answer := b.postAs("/server/name", url.Values{"name": {"Another"}, "password": {password}}, cookie)
	if answer.Code != http.StatusConflict || !strings.Contains(answer.Body.String(), "is not changed here") || len(b.network.Called()) != 0 {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
}

// The page says how the server is found now, and where it is not, why, and
// the address to give an app meanwhile; the home page says only that it is
// not.
func TestThePageSaysWhetherTheServerIsFound(t *testing.T) {
	b, cookie := unnamed(t)
	at := []netip.Addr{netip.MustParseAddr("192.168.0.10")}
	const address, homeLine = "<code>192.168.0.10:32726</code>", "do not find this server by themselves now"
	for name, c := range map[string]struct {
		now        domain.Finding
		says       []string
		not        []string
		atHomePage bool
		refresh    bool
	}{
		"found": {
			now:  domain.Finding{Name: "Ecran", Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Announced: true}}},
			says: []string{"find this server by themselves, as <strong>Ecran</strong>", "Announced</span>", "Your network is told the new name at once", "An app lists it under that name"},
			not:  []string{homeLine, "is given its address by hand", "listed with a number"},
		},
		"found under a number": {
			now:  domain.Finding{Name: "Ecran (2)", Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Announced: true}}},
			says: []string{"as <strong>Ecran (2)</strong>", "Another server on the network is called Ecran"},
		},
		"refused": {
			now:        domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Why: domain.NotFoundRefused}}},
			says:       []string{homeLine, "The system does not let it</span>", "without being started again", "is given its address by hand: " + address},
			atHomePage: true,
		},
		"found on one network of two": {
			now: domain.Finding{Name: "Ecran", Port: 32726, Networks: []domain.FoundOn{
				{Network: "en0", Addresses: at, Announced: true}, {Network: "en1", Addresses: []netip.Addr{netip.MustParseAddr("10.0.0.4")}, Why: domain.NotFoundRefused}}},
			says: []string{"find this server by themselves", "The system does not let it</span>", "<code>10.0.0.4:32726</code>"},
			not:  []string{homeLine},
		},
		"failed": {
			now:        domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Why: domain.NotFoundFailed}}},
			says:       []string{homeLine, "Not announced: the server's log says why</span>", address},
			not:        []string{"without being started again"},
			atHomePage: true,
		},
		"no network": {
			now:        domain.Finding{Port: 32726},
			says:       []string{homeLine, "is on no home's network now"},
			not:        []string{`class="rows`},
			atHomePage: true,
		},
		"every name taken": {
			now:        domain.Finding{Port: 32726, NamesTaken: true, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Why: domain.NotFoundTrying}}},
			says:       []string{homeLine, "Every name the server tried is taken"},
			atHomePage: true,
		},
		"its name is tried": {
			now:     domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Why: domain.NotFoundTrying}}},
			says:    []string{"is trying its name", "Not announced yet</span>"},
			not:     []string{homeLine},
			refresh: true,
		},
		"switched off": {
			now:  domain.Finding{Off: true, Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at}}},
			says: []string{"<code>ECRAN_ANNOUNCE=off</code>", "is given its address by hand: " + address, "The page a guest's link opens says that name"},
			not:  []string{homeLine, "Announced</span>", "does not let it</span>", "Not announced yet", "log says why", "Your network is told", "An app lists it"},
		},
		"on its own machine": {
			now:  domain.Finding{Alone: true, Port: 32726},
			says: []string{"listens on its own machine alone"},
			not:  []string{homeLine, `class="rows`, "Your network is told", "An app lists it"},
		},
		// No address of it is one to give an app, and the page names none.
		"switched off, on its own machine": {
			now:  domain.Finding{Off: true, Alone: true, Port: 32726},
			says: []string{"listens on its own machine alone"},
			not:  []string{homeLine, `class="rows`, "by hand", "Your network is told", "An app lists it"},
		},
	} {
		t.Run(name, func(t *testing.T) {
			b.network.Say(c.now)
			page := b.get("/server", cookie).Body.String()
			for _, says := range c.says {
				if !strings.Contains(page, says) {
					t.Errorf("%q is not on the page: %s", says, page)
				}
			}
			for _, not := range c.not {
				if strings.Contains(page, not) {
					t.Errorf("%q is on the page: %s", not, page)
				}
			}
			if strings.Contains(page, `http-equiv="refresh"`) != c.refresh {
				t.Errorf("the page asks again by itself: %v", !c.refresh)
			}
			if atHome := strings.Contains(b.get("/", cookie).Body.String(), homeLine); atHome != c.atHomePage {
				t.Errorf("on the home page: %v", atHome)
			}
		})
	}
	// Nobody but the owner is told any of it.
	b.network.Say(domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: at, Why: domain.NotFoundRefused}}})
	if answer := b.get("/server", nil); answer.Code != http.StatusSeeOther || strings.Contains(answer.Body.String(), "192.168.0.10") {
		t.Fatalf("without a sign-in: %d %s", answer.Code, answer.Body)
	}
	if page := b.get("/", nil).Body.String(); strings.Contains(page, homeLine) || strings.Contains(page, "192.168.0.10") {
		t.Fatalf("the sign-in's page: %s", page)
	}
}

// What the owner is told to do where the system keeps the server from the
// network is the system's own way.
func TestWhereTheSystemRefusesThePageSaysWhereToAllowIt(t *testing.T) {
	b, cookie := unnamed(t)
	b.network.Say(domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: []netip.Addr{netip.MustParseAddr("192.168.0.10")}, Why: domain.NotFoundRefused}}})
	page := b.get("/server", cookie).Body.String()
	want := map[string]string{"darwin": "Privacy &amp; Security, then Local Network", "linux": "UDP port 5353"}[runtime.GOOS]
	if want == "" {
		want = "does not let it send to your network"
	}
	if !strings.Contains(page, want) {
		t.Fatalf("%q is not on the page: %s", want, page)
	}
}

// The page says which version the server is and whether a newer one is out,
// as it stands when the page is asked for; the home page says only that one
// is. Each server here asks an internet of the test's own.
func TestThePageSaysWhetherANewerVersionIsOut(t *testing.T) {
	b, cookie := unnamed(t)
	signer, internet := doubles.NewSigner(), &doubles.Internet{}
	const homeLine, isOut = "A newer version of the server is out", "</strong> is out"
	// asked is a server of a version, a little after its start, having
	// asked a site that answers so.
	asked := func(on bool, version string, status int, body []byte) *acts.Updates {
		internet.Answer = nil
		if status != 0 {
			internet.Answer = func([]string, string) (domain.Fetched, error) {
				return domain.Fetched{Status: status, Body: body}, nil
			}
		}
		updates := acts.NewUpdates(on, version, signer.Keys(), internet, b.clock, nil)
		b.self.ToldBy(updates)
		b.clock.Advance(domain.UpdatesFirst)
		updates.Tick(context.Background())
		return updates
	}
	shows := func(name string, atHome bool, says, not []string) {
		t.Helper()
		page := b.get("/server", cookie)
		if page.Code != http.StatusOK {
			t.Fatalf("%s: %d", name, page.Code)
		}
		for _, text := range says {
			if !strings.Contains(page.Body.String(), text) {
				t.Errorf("%s: the page lacks %q:\n%s", name, text, page.Body)
			}
		}
		for _, text := range not {
			if strings.Contains(page.Body.String(), text) {
				t.Errorf("%s: the page says %q", name, text)
			}
		}
		if home := b.get("/", cookie).Body.String(); strings.Contains(home, homeLine) != atHome {
			t.Errorf("%s: the home page: %s", name, home)
		}
	}

	// A server that nothing asks for, as one built from the source is.
	shows("no release", false, []string{"is no release of the project", "does not ask whether a newer version is out"}, []string{isOut, "ECRAN_UPDATES", "It asked"})

	asked(false, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	shows("switched off", false, []string{"version <strong>0.1.0</strong>", "switched that off (<code>ECRAN_UPDATES=off</code>)"}, []string{isOut, "It asked", "has not asked"})
	if len(internet.Fetched()) != 0 {
		t.Fatalf("a server switched off asked: %+v", internet.Fetched())
	}

	b.self.ToldBy(acts.NewUpdates(true, "0.1.0", signer.Keys(), internet, b.clock, nil))
	shows("not asked yet", false, []string{"version <strong>0.1.0</strong>", "has not asked the project", "is told nothing of this server"}, []string{isOut, "No newer version", "learnt nothing"})

	asked(true, "0.1.0", 0, nil)
	shows("not reached", false, []string{"<code>ecran.live</code>", "learnt nothing: the host could not be reached", "asks again within the hour"}, []string{isOut, "No newer version", "What it says above"})

	asked(true, "0.1.0", 200, []byte("<b>a page of somebody else's</b>\n"))
	shows("not signed", false, []string{"learnt nothing: what the project&#39;s site answered is not signed by a key of the project&#39;s"}, []string{isOut, "No newer version", "<b>a page"})

	asked(true, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.1.0"))
	shows("its own is the newest", false, []string{"No newer version is out", "was given the list of version 0.1.0, signed by a key of the project", "It asks once a day"}, []string{isOut, "learnt nothing"})

	updates := asked(true, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	shows("a newer one", true, []string{"Version <strong>0.2.0" + isOut, "31 January 2026", "installs nothing by itself", "was given the list of version 0.2.0"}, []string{"No newer version", "learnt nothing"})

	// A day on the site is not reached: what was learnt stands, and the page
	// says of when it is.
	internet.Answer = nil
	b.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	shows("a newer one, and then not reached", true, []string{"Version <strong>0.2.0" + isOut, "learnt nothing: the host could not be reached", "What it says above it learnt <time"}, []string{"No newer version", "was given the list"})

	// None of it without a sign-in.
	if page := b.get("/server", nil); strings.Contains(page.Body.String(), "0.2.0") || strings.Contains(page.Body.String(), "0.1.0") {
		t.Fatalf("told without a sign-in: %d %s", page.Code, page.Body)
	}
	if home := b.get("/", nil).Body.String(); strings.Contains(home, homeLine) {
		t.Fatalf("the home page without a sign-in: %s", home)
	}
}
