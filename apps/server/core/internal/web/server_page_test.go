package web_test

import (
	"context"
	"fmt"
	"net/http"
	"net/netip"
	"net/url"
	"runtime"
	"slices"
	"strings"
	"sync"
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
	// asked a feed that answers so.
	asked := func(on bool, version string, status int, body []byte) *acts.Updates {
		internet.Answer = nil
		if status != 0 {
			internet.Answer = func([]string, string) (domain.Fetched, error) {
				return domain.Fetched{Status: status, Body: body}, nil
			}
		}
		updates := acts.NewUpdates(on, version, signer.Keys(), &doubles.Records{}, internet, b.clock, nil)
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
	shows("no release", false, []string{"is no release of the project", "does not ask whether a newer version is out"}, []string{isOut, "ECRAN_UPDATES", "It asked", "Ask now", `name="check"`})

	asked(false, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	shows("switched off", false, []string{"version <strong>0.1.0</strong>", "switched that off (<code>ECRAN_UPDATES=off</code>)", "start the server without that variable"}, []string{isOut, "It asked", "has not asked", "Ask now", `name="check"`, `name="channel"`})
	if len(internet.Fetched()) != 0 {
		t.Fatalf("a server switched off asked: %+v", internet.Fetched())
	}

	b.self.ToldBy(acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, b.clock, nil))
	shows("not asked yet", false, []string{"version <strong>0.1.0</strong>", "has not asked the update feed", "is told nothing of this server", "Ask now"}, []string{isOut, "No newer version", "learnt nothing"})

	asked(true, "0.1.0", 0, nil)
	shows("not reached", false, []string{"<code>updates.ecran.live</code>", "learnt nothing: the host could not be reached", "asks again within the hour"}, []string{isOut, "No newer version", "What it says above"})

	asked(true, "0.1.0", 200, []byte("<b>a page of somebody else's</b>\n"))
	shows("not signed", false, []string{"learnt nothing: what the update feed answered is not signed by a key of the project&#39;s"}, []string{isOut, "No newer version", "<b>a page"})

	asked(true, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.1.0"))
	shows("its own is the newest", false, []string{"No newer version is out", "was given the list of version 0.1.0, signed by a key of the project", "It asks once a day"}, []string{isOut, "learnt nothing"})

	updates := asked(true, "0.1.0", 200, signer.Newest(domain.ReleaseNamespace, "0.2.0"))
	shows("a newer one", true, []string{"Version <strong>0.2.0" + isOut, "31 January 2026", "installs nothing by itself", "was given the list of version 0.2.0"}, []string{"No newer version", "learnt nothing"})

	// A day on the feed is not reached: what was learnt stands, and the page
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

// The card "Updates": what the owner chose, said back as chosen; a version
// that mends a fault of security in the one that runs, said loudly here and
// on the home page; and the two forms, the signed-in owner's alone.
func TestTheOwnerChoosesTheUpdatesAtThePage(t *testing.T) {
	b, cookie := unnamed(t)
	signer, internet, kept := doubles.NewSigner(), &doubles.Internet{}, &doubles.Records{}
	lists := map[string][2]string{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		list, has := lists[address]
		if !has {
			return domain.Fetched{Status: 404}, nil
		}
		return domain.Fetched{Status: 200, Body: signer.NewestSafe(domain.ReleaseNamespace, list[0], list[1])}, nil
	}
	const stableAt, betaAt = "https://updates.ecran.live/stable.txt", "https://updates.ecran.live/beta.txt"
	const checked = ` checked> `
	lists[stableAt], lists[betaAt] = [2]string{"0.2.1", "0.2.1"}, [2]string{"0.3.0-beta.2", "0.0.1"}
	updates := acts.NewUpdates(true, "0.2.0", signer.Keys(), kept, internet, b.clock, nil)
	b.self.ToldBy(updates)
	page := func() string {
		t.Helper()
		got := b.get("/server", cookie)
		if got.Code != http.StatusOK {
			t.Fatalf("%d", got.Code)
		}
		return got.Body.String()
	}
	has := func(name, text string, says, not []string) {
		t.Helper()
		for _, want := range says {
			if !strings.Contains(text, want) {
				t.Errorf("%s: the page lacks %q:\n%s", name, want, text)
			}
		}
		for _, no := range not {
			if strings.Contains(text, no) {
				t.Errorf("%s: the page says %q", name, no)
			}
		}
	}

	// As it starts: every release of the stable ones, and nothing chosen.
	has("as it starts", page(), []string{`<h2>Updates</h2>`, `value="all"` + checked + "All releases", `value="stable"` + checked + "Stable", "Security fixes only", "Beta", `action="/server/updates"`, `action="/server/updates/ask"`},
		[]string{`value="beta"` + checked, `value="off"` + checked, `value="security"` + checked, "<script"})

	// The version that runs has a fault of security: said loudly, with the
	// version that mends it, here and on the home page.
	b.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	has("a fault of security", page(), []string{"0.2.1 is out, a security fix", "Version <strong>0.2.0</strong>, which this server runs, has a fault of security", "Version <strong>0.2.1</strong> mends it", `role="alert"`, "installs nothing by itself", "was given the list of version 0.2.1, signed"},
		[]string{"0.3.0-beta.2", "No newer version"})
	if home := b.get("/", cookie).Body.String(); !strings.Contains(home, "has a fault of security") || !strings.Contains(home, "0.2.1 is out, a security fix") || strings.Contains(home, "A newer version of the server is out") {
		t.Errorf("the home page: %s", home)
	}

	// Without a sign-in neither form does anything, and with another's
	// origin neither.
	for _, form := range []string{"/server/updates", "/server/updates/ask"} {
		if got := b.postAs(form, url.Values{"check": {"off"}, "channel": {"beta"}}, nil); got.Code == http.StatusSeeOther && strings.HasPrefix(got.Header().Get("Location"), "/server") {
			t.Errorf("%s without a sign-in: %d to %s", form, got.Code, got.Header().Get("Location"))
		}
	}
	if state := updates.State(); state.Chosen || state.Asking || len(internet.Fetched()) != 1 {
		t.Fatalf("without a sign-in: %+v", state)
	}

	// A word the page does not offer is refused and nothing is kept.
	if got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"nightly"}}, cookie); got.Code != http.StatusBadRequest || !strings.Contains(got.Body.String(), "no choice the page offers") {
		t.Errorf("a channel that is none: %d %s", got.Code, got.Body)
	}
	if _, chosen := kept.UpdateChoice(); chosen {
		t.Fatal("a choice that is none was kept")
	}

	// The betas, on the sign-in alone: kept, said back, and the feed is
	// asked by itself; the page says that it is, and asks again.
	got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"beta"}}, cookie)
	if got.Code != http.StatusSeeOther || got.Header().Get("Location") != "/server#updates" {
		t.Fatalf("%d to %q: %s", got.Code, got.Header().Get("Location"), got.Body)
	}
	if choice, chosen := kept.UpdateChoice(); !chosen || choice != (domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelBeta}) {
		t.Fatalf("kept: %+v %v", choice, chosen)
	}
	has("the betas chosen", page(), []string{`value="beta"` + checked + "Beta", "It is asking the update feed", `http-equiv="refresh"`}, []string{`value="stable"` + checked, `action="/server/updates/ask"`})
	b.clock.Advance(domain.UpdatesApart)
	updates.Tick(context.Background())
	has("the betas asked", page(), []string{"was given the lists of versions 0.2.1 and 0.3.0-beta.2, each signed", "Version <strong>0.2.1</strong> mends it", `action="/server/updates/ask"`}, []string{`http-equiv="refresh"`})

	// Ask now: a press within the least time between two asks asks nobody.
	asked := len(internet.Fetched())
	if got := b.postAs("/server/updates/ask", url.Values{}, cookie); got.Code != http.StatusSeeOther || got.Header().Get("Location") != "/server#updates" {
		t.Fatalf("%d to %q", got.Code, got.Header().Get("Location"))
	}
	updates.Tick(context.Background())
	if len(internet.Fetched()) != asked || updates.State().Asking {
		t.Fatalf("a press within the minute asked: %+v", internet.Fetched()[asked:])
	}
	b.clock.Advance(domain.UpdatesApart)
	b.postAs("/server/updates/ask", url.Values{}, cookie)
	has("asked now", page(), []string{"It is asking the update feed"}, nil)
	updates.Tick(context.Background())
	if len(internet.Fetched()) != asked+2 {
		t.Fatalf("a press after the minute asked %d times", len(internet.Fetched())-asked)
	}

	// Security fixes only, of a server that is safe: a newer version is
	// not told, here or at home.
	safe := acts.NewUpdates(true, "0.2.1", signer.Keys(), &doubles.Records{}, internet, b.clock, nil)
	b.self.ToldBy(safe)
	b.postAs("/server/updates", url.Values{"check": {"security"}, "channel": {"beta"}}, cookie)
	b.clock.Advance(domain.UpdatesFirst)
	safe.Tick(context.Background())
	has("security fixes only", page(), []string{`value="security"` + checked, "No security fix is out for the version this server runs"}, []string{"</strong> is out", "has a fault of security", "a security fix</span>"})
	if home := b.get("/", cookie).Body.String(); strings.Contains(home, "is out") || strings.Contains(home, "fault of security") {
		t.Errorf("the home page of a safe server that hears of security fixes alone: %s", home)
	}

	// Off: nobody is asked, the page says so and has no button to ask by.
	b.postAs("/server/updates", url.Values{"check": {"off"}, "channel": {"stable"}}, cookie)
	has("off", page(), []string{`value="off"` + checked + "Off", "asks nobody whether a newer version is out", "does not hear of a security fix either"}, []string{`action="/server/updates/ask"`, "It asked", "</strong> is out", "is out</span>", "has a fault of security"})

	// A beta says that it is one.
	b.self.ToldBy(acts.NewUpdates(true, "0.3.0-beta.1", signer.Keys(), &doubles.Records{}, internet, b.clock, nil))
	has("a beta", page(), []string{"version <strong>0.3.0-beta.1</strong>, a beta", `value="beta"` + checked}, nil)

	// Where the variable rules, the form's own address refuses too.
	b.self.ToldBy(acts.NewUpdates(false, "0.2.0", signer.Keys(), &doubles.Records{}, internet, b.clock, nil))
	if got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"beta"}}, cookie); got.Code != http.StatusConflict || !strings.Contains(got.Body.String(), "ECRAN_UPDATES") {
		t.Errorf("chosen where the variable rules: %d %s", got.Code, got.Body)
	}
}

// Where something installs a newer version on the server's machine, the
// card "Updates" has the newer version's file: that it is fetched, a button
// that passes the owner's word to install on, and the box for fetching by
// itself. Where nothing does, the page has none of it.
func TestTheNewerVersionIsFetchedAndInstalledAtThePage(t *testing.T) {
	b, cookie := unnamed(t)
	signer, internet, kept, files := doubles.NewSigner(), &doubles.Internet{}, &doubles.Records{}, &doubles.UpdateFiles{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		if address != "https://updates.ecran.live/stable.txt" {
			return domain.Fetched{Status: 404}, nil
		}
		return domain.Fetched{Status: 200, Body: signer.NewestWithSetups(domain.ReleaseNamespace, "0.2.0", "0.0.1")}, nil
	}
	var mu sync.Mutex
	var logged []string
	logf := func(format string, args ...any) {
		mu.Lock()
		defer mu.Unlock()
		logged = append(logged, fmt.Sprintf(format, args...))
	}
	said := func() string {
		mu.Lock()
		defer mu.Unlock()
		return strings.Join(logged, "\n")
	}
	page := func() string {
		t.Helper()
		got := b.get("/server", cookie)
		if got.Code != http.StatusOK {
			t.Fatalf("%d", got.Code)
		}
		return got.Body.String()
	}
	has := func(name, text string, says, not []string) {
		t.Helper()
		for _, want := range says {
			if !strings.Contains(text, want) {
				t.Errorf("%s: the page lacks %q:\n%s", name, want, text)
			}
		}
		for _, no := range not {
			if strings.Contains(text, no) {
				t.Errorf("%s: the page says %q", name, no)
			}
		}
	}
	const box, install, fetch = `name="fetch" type="checkbox" value="itself"`, `action="/server/updates/install"`, `action="/server/updates/fetch"`

	// Nothing installs here: told, and nothing of a file.
	bare := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, b.clock, logf)
	b.self.ToldBy(bare)
	b.clock.Advance(domain.UpdatesFirst)
	bare.Tick(context.Background())
	has("nothing installs", page(), []string{"Version <strong>0.2.0</strong> is out", "installs nothing by itself"}, []string{box, install, fetch, "is fetched", "which file is asked for"})
	for _, form := range []string{"/server/updates/fetch", "/server/updates/install"} {
		if got := b.postAs(form, url.Values{}, cookie); got.Code != http.StatusConflict || !strings.Contains(got.Body.String(), "othing installs a newer version where this server runs") {
			t.Errorf("%s where nothing installs: %d", form, got.Code)
		}
	}

	// The app on a Mac that cannot install where it is: told, why it is by
	// hand there, and nothing of a file.
	byHand, _ := domain.ReadInstalledBy("hand", "darwin", "arm64")
	stuck := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, b.clock, logf)
	stuck.Installs(byHand, internet, &doubles.UpdateFiles{}, nil)
	b.self.ToldBy(stuck)
	b.clock.Advance(domain.UpdatesFirst)
	stuck.Tick(context.Background())
	has("installed by hand on a Mac", page(), []string{"Version <strong>0.2.0</strong> is out", "It is installed by hand here", "cannot put a newer one in its own place"}, []string{box, install, fetch, "is fetched", "which file is asked for", "installs nothing by itself"})

	// A setup installs: the file is not there yet, and the page says why
	// and offers to fetch it now.
	by, _ := domain.ReadInstalledBy("setup", "windows", "amd64")
	updates := acts.NewUpdates(true, "0.1.0", signer.Keys(), kept, internet, b.clock, logf)
	updates.Installs(by, internet, files, nil)
	b.self.ToldBy(updates)
	has("before it asked", page(), []string{box + " checked>", "Fetch a newer version by itself", "which file is asked for"}, []string{install, fetch, "is fetched"})
	b.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	has("the feed has no such file", page(), []string{"Version <strong>0.2.0</strong> is out", "It could not fetch version <strong>0.2.0</strong>: the update feed does not have the file of that version", "tries again within the hour", fetch, "Fetch version 0.2.0"},
		[]string{install, "is fetched", "installs nothing by itself"})

	// Neither form without a sign-in.
	for _, form := range []string{"/server/updates/fetch", "/server/updates/install"} {
		if got := b.postAs(form, url.Values{}, nil); got.Code == http.StatusSeeOther && strings.HasPrefix(got.Header().Get("Location"), "/server") {
			t.Errorf("%s without a sign-in: %d to %s", form, got.Code, got.Header().Get("Location"))
		}
	}
	// An install of nothing is refused.
	if got := b.postAs("/server/updates/install", url.Values{}, cookie); got.Code != http.StatusConflict || !strings.Contains(got.Body.String(), "o newer version is fetched, to install") {
		t.Errorf("an install of nothing: %d", got.Code)
	}

	// The press fetches it, once the feed has it.
	setup := doubles.ASetup("0.2.0", "amd64")
	internet.File = func(string, int64) (int, []byte, error) { return 200, setup, nil }
	b.clock.Advance(domain.UpdatesApart)
	if got := b.postAs("/server/updates/fetch", url.Values{}, cookie); got.Code != http.StatusSeeOther || got.Header().Get("Location") != "/server#updates" {
		t.Fatalf("%d to %q: %s", got.Code, got.Header().Get("Location"), got.Body)
	}
	updates.Tick(context.Background())
	has("fetched", page(), []string{"Version <strong>0.2.0</strong> is fetched, and is the file that the project's signed list names", "cuts whatever plays from it then", install, "Install version 0.2.0 and restart"},
		[]string{fetch, "could not fetch", "You asked for"})
	if strings.Contains(said(), "to be installed") {
		t.Fatal("an install was passed on before anybody pressed")
	}

	// The press to install is passed on, on the sign-in alone; the page
	// then says so, and has no second button for a moment.
	if got := b.postAs("/server/updates/install", url.Values{}, cookie); got.Code != http.StatusSeeOther || got.Header().Get("Location") != "/server#updates" {
		t.Fatalf("%d to %q: %s", got.Code, got.Header().Get("Location"), got.Body)
	}
	if !strings.Contains(said(), "version 0.2.0 of the server is to be installed now; this one is 0.1.0") {
		t.Fatalf("the log has %q", said())
	}
	has("asked to install", page(), []string{"You asked for version <strong>0.2.0</strong> to be installed. The server stops for a moment"}, []string{install, fetch})
	// Nothing installed it: a while on the page says so, and the button is
	// there again.
	b.clock.Advance(domain.UpdatesApart)
	has("still running", page(), []string{"and the server still runs", install}, nil)

	// The box not ticked: nothing is fetched by itself, and the file that
	// was goes.
	if got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"stable"}}, cookie); got.Code != http.StatusSeeOther {
		t.Fatalf("%d: %s", got.Code, got.Body)
	}
	if choice, _ := kept.UpdateChoice(); choice.Fetch != domain.FetchPress || len(files.Names()) != 0 {
		t.Fatalf("kept %+v, and the files %v", choice, files.Names())
	}
	has("not by itself", page(), []string{box + ">", fetch, "Fetch version 0.2.0"}, []string{box + " checked", install, "is fetched", "by itself.</p>"})
	if got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"stable"}, "fetch": {"always"}}, cookie); got.Code != http.StatusBadRequest {
		t.Errorf("a word the box does not say: %d", got.Code)
	}
}

// Installing by itself is a box of the page "This server", there only where
// something installs a newer version, not ticked at first, and the
// signed-in owner's to tick; and the page says what the server did by
// itself, and when.
func TestInstallingByItselfIsChosenAndSaidAtThePage(t *testing.T) {
	b, cookie := unnamed(t)
	signer, internet, kept, files := doubles.NewSigner(), &doubles.Internet{}, &doubles.Records{}, &doubles.UpdateFiles{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		if address != "https://updates.ecran.live/stable.txt" {
			return domain.Fetched{Status: 404}, nil
		}
		return domain.Fetched{Status: 200, Body: signer.NewestWithSetups(domain.ReleaseNamespace, "0.2.0", "0.0.1")}, nil
	}
	internet.File = func(string, int64) (int, []byte, error) { return 200, doubles.ASetup("0.2.0", "amd64"), nil }
	var mu sync.Mutex
	var logged []string
	logf := func(format string, args ...any) {
		mu.Lock()
		defer mu.Unlock()
		logged = append(logged, fmt.Sprintf(format, args...))
	}
	said := func() int {
		mu.Lock()
		defer mu.Unlock()
		return strings.Count(strings.Join(logged, "\n"), "version 0.2.0 of the server is to be installed now; this one is 0.1.0")
	}
	page := func() string {
		t.Helper()
		got := b.get("/server", cookie)
		if got.Code != http.StatusOK {
			t.Fatalf("%d", got.Code)
		}
		return got.Body.String()
	}
	has := func(name, text string, says, not []string) {
		t.Helper()
		for _, want := range says {
			if !strings.Contains(text, want) {
				t.Errorf("%s: the page lacks %q:\n%s", name, want, text)
			}
		}
		for _, no := range not {
			if strings.Contains(text, no) {
				t.Errorf("%s: the page says %q", name, no)
			}
		}
	}
	const box, button = `name="install" type="checkbox" value="itself"`, `action="/server/updates/install"`
	const waits, now, stuck, was = "The server has it installed by itself once no device has played from it for 30 minutes", "is having version <strong>0.2.0</strong> installed by itself now",
		"had version <strong>0.2.0</strong> installed by itself, ", "The server had it installed by itself, "

	// Nothing installs here: no box, and nothing of it.
	bare := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, b.clock, logf)
	b.self.ToldBy(bare)
	has("nothing installs", page(), nil, []string{box, "Install a newer version by itself", waits, was})

	// A setup installs: the box is there and not ticked, and the page says
	// what ticking it does.
	by, _ := domain.ReadInstalledBy("setup", "windows", "amd64")
	updates := acts.NewUpdates(true, "0.1.0", signer.Keys(), kept, internet, b.clock, logf)
	updates.Installs(by, internet, files, acts.NewPlaying(b.clock))
	b.self.ToldBy(updates)
	b.clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	has("not ticked at first", page(), []string{box + "> Install a newer version by itself", "once no device has played from the server for 30 minutes", "A film that is paused", "By itself each version is tried once", button},
		[]string{box + " checked", waits, now, stuck, was})

	// Ticked without a sign-in: nothing is kept.
	ticked := url.Values{"check": {"all"}, "channel": {"stable"}, "fetch": {"itself"}, "install": {"itself"}}
	if got := b.postAs("/server/updates", ticked, nil); got.Code == http.StatusSeeOther && strings.HasPrefix(got.Header().Get("Location"), "/server") {
		t.Errorf("without a sign-in: %d to %s", got.Code, got.Header().Get("Location"))
	}
	if choice, chosen := kept.UpdateChoice(); chosen || choice.Install != domain.InstallPress {
		t.Fatalf("kept without a sign-in: %+v", choice)
	}
	// A word the box does not say.
	if got := b.postAs("/server/updates", url.Values{"check": {"all"}, "channel": {"stable"}, "fetch": {"itself"}, "install": {"always"}}, cookie); got.Code != http.StatusBadRequest {
		t.Errorf("a word the box does not say: %d", got.Code)
	}
	// Ticked by the signed-in owner, on the sign-in alone: kept, and the
	// page says what the server waits for.
	if got := b.postAs("/server/updates", ticked, cookie); got.Code != http.StatusSeeOther || got.Header().Get("Location") != "/server#updates" {
		t.Fatalf("%d to %q: %s", got.Code, got.Header().Get("Location"), got.Body)
	}
	if choice, _ := kept.UpdateChoice(); choice.Install != domain.InstallItself || choice.Fetch != domain.FetchItself {
		t.Fatalf("kept: %+v", choice)
	}
	has("ticked", page(), []string{box + " checked> Install a newer version by itself", waits, button}, []string{now, stuck, was})
	if said() != 0 {
		t.Fatal("installed a minute after the start")
	}

	// Nothing has played for the while: the server says the word, and the
	// page that it did, with no button for a moment.
	b.clock.Advance(domain.InstallQuiet)
	updates.Tick(context.Background())
	if said() != 1 {
		t.Fatalf("said %d times", said())
	}
	has("installing by itself", page(), []string{now, "no device has played from it for 30 minutes"}, []string{button, waits, stuck, was, "You asked for"})
	// The server still runs: the page says that the version was tried, and
	// that the button is what tries it again.
	b.clock.Advance(domain.UpdatesApart)
	has("still running", page(), []string{stuck, "and it still runs as this one", "It does not try that version by itself again", button}, []string{now, waits, was, "You asked for"})

	// The server that starts as the newer version says that it was
	// installed by itself, and when.
	newer := acts.NewUpdates(true, "0.2.0", signer.Keys(), kept, internet, b.clock, logf)
	newer.Installs(by, internet, files, acts.NewPlaying(b.clock))
	b.self.ToldBy(newer)
	has("the newer server", page(), []string{"This server is version <strong>0.2.0</strong>. " + was, "when no device had played from it for 30 minutes", box + " checked"}, []string{now, stuck, waits, button})
}
