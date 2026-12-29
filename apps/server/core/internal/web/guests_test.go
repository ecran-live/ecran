package web_test

import (
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"regexp"
	"strings"
	"testing"
	"time"

	json "encoding/json/v2"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/web"
)

// T5 and T2: a guest, from the owner's page to a device that plays, and
// what their link opens.

const (
	named   = "ecran.example.com"
	lastDay = "2030-01-06"
)

// hosting is a server reached by a name over HTTPS, with stand-ins.
func hosting(t *testing.T, names ...string) *asking {
	t.Helper()
	plugged, stands := standins(t, names...)
	return ready(t, startWith(t, t.TempDir(), "https://"+named+",http://nas.example.net:32726", plugged, plugins.DefaultTimes, web.DefaultLimits), stands, names...)
}

func (b *bench) letsIn(cookie *http.Cookie, form url.Values) string {
	b.t.Helper()
	if form.Get("name") == "" {
		form.Set("name", "Ana")
	}
	if form.Get("until") == "" {
		form.Set("until", lastDay)
	}
	answer := b.postAs("/guests/new", form, cookie)
	id, found := strings.CutPrefix(answer.Header().Get("Location"), "/guests/")
	if answer.Code != http.StatusSeeOther || !found || len(id) != 22 {
		b.t.Fatalf("letting somebody in: %d to %q %s", answer.Code, answer.Header().Get("Location"), answer.Body)
	}
	return id
}

var aLink = regexp.MustCompile(`https?://[^<"\s]+/invite/[A-Za-z0-9_-]+`)

// links makes a guest's link and reads it off the page: its path.
func (b *bench) links(cookie *http.Cookie, id string) string {
	b.t.Helper()
	answer := b.postAs("/guests/"+id+"/link", url.Values{}, cookie)
	found := aLink.FindAllString(answer.Body.String(), -1)
	if answer.Code != http.StatusOK || len(found) != 1 {
		b.t.Fatalf("a link: %d %v %s", answer.Code, found, answer.Body)
	}
	path, under := strings.CutPrefix(found[0], "https://"+named)
	if !under {
		b.t.Fatalf("the link %q is not under the name", found[0])
	}
	return path
}

// opens is the link opened by whoever was sent it: a browser without a
// cookie, under the name.
func (b *bench) opens(link string) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.do(ask{method: http.MethodGet, path: link, host: named})
}

func (b *bench) typesAt(link, typed string) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.do(ask{method: http.MethodPost, path: link, host: named, form: url.Values{"code": {typed}}})
}

// joins is a device of a guest's paired by their link.
func (b *bench) joins(link, shown string) string {
	b.t.Helper()
	device := doubles.NewDevice(shown)
	if answer := b.typesAt(link, shown); answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != link {
		b.t.Fatalf("typing at the link: %d %s", answer.Code, answer.Body)
	}
	if answered, proved := b.asks(device); !answered || !proved {
		b.t.Fatalf("answered %v, proved %v", answered, proved)
	}
	answer := b.proves(device, "Ana's television")
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the proof: %d %s", answer.Code, answer.Body)
	}
	handed, err := device.Shared.OpenFromServer(read[contract.PairingDone](b.t, answer).Sealed)
	if err != nil {
		b.t.Fatal(err)
	}
	var handover contract.Handover
	if err := json.Unmarshal(handed, &handover); err != nil {
		b.t.Fatal(err)
	}
	return handover.Credential
}

func TestAGuestIsLetInByALink(t *testing.T) {
	a := hosting(t, "media", "other")
	form := a.get("/guests/new", a.cookie).Body.String()
	if !strings.Contains(form, `name="collection" type="checkbox" value="yes" checked`) ||
		!strings.Contains(form, `name="plugin" type="checkbox" value="media">`) || !strings.Contains(form, `value="2030-01-31"`) {
		t.Fatalf("the form: %s", form)
	}
	id := a.letsIn(a.cookie, url.Values{"plugin": {"media"}})
	link := a.links(a.cookie, id)
	if page := a.get("/guests/"+id, a.cookie).Body.String(); strings.Contains(page, "/invite/") || !strings.Contains(page, "A link waits") {
		t.Fatalf("the link is shown again: %s", page)
	}
	if strings.Contains(a.recordsFile(), strings.TrimPrefix(link, "/invite/")) || strings.Contains(a.logText(), "/invite/") {
		t.Fatal("the link's secret is in the records or the log")
	}

	// The page says which server it is, and where; opening it, as a
	// messenger does to show it, uses nothing up.
	before := a.recordsFile()
	for range 3 {
		page := a.opens(link)
		if body := page.Body.String(); page.Code != http.StatusOK || !strings.Contains(body, "Ecran upstairs") || !strings.Contains(body, "https://"+named) ||
			strings.Contains(body, "Ana") || strings.Contains(body, `href="/`) && !strings.Contains(body, `href="/static/style.css"`) {
			t.Fatalf("the link's page: %d %s", page.Code, body)
		}
	}
	if a.recordsFile() != before {
		t.Fatal("opening the link changed the records")
	}

	credential := a.joins(link, otherCode)
	if page := a.opens(link).Body.String(); !strings.Contains(page, "television") || !strings.Contains(page, "used up") || strings.Contains(page, "<form") {
		t.Fatalf("the link's page once it paired: %s", page)
	}
	a.clock.Advance(domain.PairingOutcomeLife)
	for _, over := range []string{link, "/invite/made-up", "/invite/" + strings.Repeat("A", 43)} {
		if page := a.opens(over); page.Code != http.StatusNotFound || title(page) != "This invitation is over" {
			t.Errorf("%s: %d %q", over, page.Code, title(page))
		}
		if answer := a.typesAt(over, code); answer.Code != http.StatusNotFound {
			t.Errorf("%s, a code typed: %d", over, answer.Code)
		}
	}

	// They are answered from what they were given, and start no download.
	before1, before2 := a.stands["media"].Downloads(), len(a.stands["other"].Heard())
	versions := read[contract.Versions](t, a.versions(credential))
	if len(versions.Versions) != 2 || versions.Partial {
		t.Fatalf("%d versions, partial %v", len(versions.Versions), versions.Partial)
	}
	if a.stands["media"].Downloads() != before1 {
		t.Error("their list started a download")
	}
	if len(a.stands["other"].Heard()) != before2 {
		t.Error("a plugin that is not theirs was asked")
	}
	if heard := a.stands["media"].Heard(); strings.Contains(string(heard[len(heard)-1].Body), "Ana") || strings.Contains(string(heard[len(heard)-1].Body), "guest") {
		t.Errorf("the plugin was told who asks: %s", heard[len(heard)-1].Body)
	}
	a.versions(a.credential)
	if a.stands["media"].Downloads() != before1+1 {
		t.Error("the owner's list may start one")
	}

	// The owner's pages say whose the device is.
	if page := a.get("/devices", a.cookie).Body.String(); !strings.Contains(page, `<a href="/guests/`+id+`">Ana</a>`) {
		t.Errorf("the devices: %s", page)
	}
	if answer := a.postAs("/guests/take-back", url.Values{"id": {id}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking back: %d", answer.Code)
	}
	if answer := a.versions(credential); answer.Code != http.StatusUnauthorized || word(t, answer) != contract.NotPaired {
		t.Errorf("after being taken back: %d %s", answer.Code, answer.Body)
	}
	if answer := a.versions(a.credential); answer.Code != http.StatusOK {
		t.Errorf("the owner's device: %d", answer.Code)
	}
}

// A link is taken over HTTPS alone: over plain HTTP whoever listens reads
// it and may use it first.
func TestALinkIsTakenOverHTTPSAlone(t *testing.T) {
	a := hosting(t)
	link := a.links(a.cookie, a.letsIn(a.cookie, url.Values{"collection": {"yes"}}))
	for _, at := range []string{host, "nas.example.net:32726"} {
		page := a.do(ask{method: http.MethodGet, path: link, host: at})
		typed := a.do(ask{method: http.MethodPost, path: link, host: at, form: url.Values{"code": {otherCode}}})
		if page.Code != http.StatusForbidden || typed.Code != http.StatusForbidden || strings.Contains(page.Body.String(), "<form") {
			t.Errorf("under %s: %d, %d", at, page.Code, typed.Code)
		}
	}
	// A form of another site's types nothing.
	if answer := a.do(ask{method: http.MethodPost, path: link, host: named, form: url.Values{"code": {otherCode}},
		headers: map[string]string{"Sec-Fetch-Site": "cross-site"}}); answer.Code != http.StatusForbidden {
		t.Errorf("from another site: %d", answer.Code)
	}
	if answered, _ := a.asks(doubles.NewDevice(otherCode)); answered {
		t.Error("a code was typed")
	}

	// Without a name no link is made, and the page says what to do.
	b, cookie := owned(t)
	id := b.letsIn(cookie, url.Values{"collection": {"yes"}})
	answer := b.postAs("/guests/"+id+"/link", url.Values{}, cookie)
	if body := answer.Body.String(); answer.Code != http.StatusConflict || strings.Contains(body, "/invite/") || !strings.Contains(body, "ECRAN_ORIGINS") || !strings.Contains(body, `href="/devices/pair"`) {
		t.Errorf("without a name: %d %s", answer.Code, body)
	}
	if strings.Contains(b.recordsFile(), "invitation") {
		t.Error("a link was kept")
	}
}

// At home the owner types the code, and says whose device it is.
func TestTheOwnerSaysWhoseDeviceItIs(t *testing.T) {
	b, cookie := owned(t)
	if page := b.get("/devices/pair", cookie).Body.String(); strings.Contains(page, "<select") {
		t.Fatal("asked whose it is with no guest there")
	}
	id := b.letsIn(cookie, url.Values{"collection": {"yes"}})
	if page := b.get("/devices/pair", cookie).Body.String(); !strings.Contains(page, `<option value="`+id+`">Ana`) {
		t.Fatalf("the page: %s", page)
	}
	if answer := b.types(cookie, code); answer.Code != http.StatusBadRequest || !strings.Contains(answer.Body.String(), "Say whose device it is") {
		t.Fatalf("not said whose it is: %d", answer.Code)
	}
	device := doubles.NewDevice(code)
	if answer := b.postAs("/devices/pair", url.Values{"code": {code}, "guest": {id}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("typing: %d %s", answer.Code, answer.Body)
	}
	b.asks(device)
	if answer := b.proves(device, "A television"); answer.Code != http.StatusOK {
		t.Fatalf("the proof: %d", answer.Code)
	}
	if page := b.get("/devices/pair", cookie).Body.String(); !strings.Contains(page, `href="/guests/`+id) {
		t.Errorf("the page does not say whose it is: %s", page)
	}
	if kept := b.kept.Devices(); len(kept) != 1 || kept[0].Guest != id {
		t.Errorf("%+v", kept)
	}
}

// A guest's last day: the device is told a word of its own, and keeps its
// credential for another day.
func TestAGuestsLastDayIsSaid(t *testing.T) {
	a := hosting(t, "media")
	id := a.letsIn(a.cookie, url.Values{"plugin": {"media"}})
	credential := a.joins(a.links(a.cookie, id), otherCode)
	// Listed on the morning of the last day, whose end is at four the next.
	a.clock.Advance(5 * 24 * time.Hour)
	reference, _ := read[contract.Versions](t, a.versions(credential)).Versions[0].Play.MarshalText()
	a.clock.Advance(16*time.Hour - time.Second)
	if answer := a.versions(credential); answer.Code != http.StatusOK {
		t.Fatalf("the night of the last day: %d", answer.Code)
	}
	a.clock.Advance(time.Second)
	for path, answer := range map[string]*httptest.ResponseRecorder{
		"/v1/versions": a.versions(credential),
		"/v1/device":   a.app(http.MethodGet, "/v1/device", nil, credential),
		"/v1/play/…":   a.app(http.MethodGet, "/v1/play/"+string(reference), nil, ""),
	} {
		if answer.Code != http.StatusForbidden || word(t, answer) != contract.GuestOver {
			t.Errorf("%s: %d %s", path, answer.Code, answer.Body)
		}
	}
	if page := a.get("/guests", a.cookie).Body.String(); !strings.Contains(page, "over</span>") {
		t.Errorf("the list: %s", page)
	}
	a.postAs("/confirm", url.Values{"password": {password}}, a.cookie)
	if answer := a.postAs("/guests/"+id, url.Values{"name": {"Ana"}, "plugin": {"media"}, "until": {"2030-01-20"}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("another day: %d %s", answer.Code, answer.Body)
	}
	if answer := a.versions(credential); answer.Code != http.StatusOK {
		t.Errorf("given another day: %d %s", answer.Code, answer.Body)
	}
}

func TestAGuestWhoAsksTooMuchIsToldWhenToAskAgain(t *testing.T) {
	a := hosting(t, "media")
	credential := a.joins(a.links(a.cookie, a.letsIn(a.cookie, url.Values{"plugin": {"media"}})), otherCode)
	for range domain.GuestLists {
		if answer := a.versions(credential); answer.Code != http.StatusOK {
			t.Fatalf("%d", answer.Code)
		}
	}
	answer := a.versions(credential)
	if answer.Code != http.StatusTooManyRequests || word(t, answer) != contract.Busy || answer.Header().Get("Retry-After") != "20" {
		t.Fatalf("%d %s, Retry-After %q", answer.Code, answer.Body, answer.Header().Get("Retry-After"))
	}
}

// A guest's film, over a real connection, ends the moment they are taken
// back.
func TestAGuestsFilmEndsWhenTheyAreTakenBack(t *testing.T) {
	p := withPlaying(t, playLimits, slowPlays, "media")
	id := p.letsIn(p.cookie, url.Values{"plugin": {"media"}})
	device := doubles.NewDevice(otherCode)
	p.postAs("/devices/pair", url.Values{"code": {otherCode}, "guest": {id}}, p.cookie)
	p.asks(device)
	handed, err := device.Shared.OpenFromServer(read[contract.PairingDone](t, p.proves(device, "Theirs")).Sealed)
	if err != nil {
		t.Fatal(err)
	}
	var handover contract.Handover
	json.Unmarshal(handed, &handover)
	film := p.play(http.MethodGet, p.references(handover.Credential)[0], nil)
	owners := p.play(http.MethodGet, p.references(p.credential)[0], nil)
	for _, playing := range []*http.Response{film, owners} {
		if _, err := io.ReadFull(playing.Body, make([]byte, 1<<20)); err != nil {
			t.Fatal(err)
		}
	}
	if answer := p.postAs("/guests/take-back", url.Values{"id": {id}}, p.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking back: %d", answer.Code)
	}
	ended := make(chan int64)
	go func() {
		n, _ := io.Copy(io.Discard, film.Body)
		ended <- n
	}()
	select {
	case n := <-ended:
		if n > 64<<20 {
			t.Errorf("%d bytes more", n)
		}
	case <-time.After(10 * time.Second):
		t.Fatal("the film goes on")
	}
	if _, err := io.ReadFull(owners.Body, make([]byte, 64<<20)); err != nil {
		t.Errorf("the owner's film: %v", err)
	}
}

// The page that asks for the password again goes on to the guest it was
// about, and to no path that only looks like one.
func TestThePageGoesOnToAGuest(t *testing.T) {
	b, cookie := owned(t)
	id := b.letsIn(cookie, url.Values{"collection": {"yes"}})
	b.clock.Advance(domain.AskedLife)
	to := b.get("/guests/"+id, cookie)
	if to.Code != http.StatusSeeOther || to.Header().Get("Location") != "/confirm?then="+url.QueryEscape("/guests/"+id) {
		t.Fatalf("%d to %q", to.Code, to.Header().Get("Location"))
	}
	for then, want := range map[string]string{"/guests/" + id: "/guests/" + id, "/guests/": "/", "/guests/..": "/", "/guests/a?b": "/",
		"/guests/a/link": "/", "/guests/a%2Fb": "/", "/guests/\\elsewhere.example": "/"} {
		b.clock.Advance(time.Second)
		answer := b.postAs("/confirm", url.Values{"password": {password}, "then": {then}}, cookie)
		if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != want {
			t.Errorf("then=%q: %d to %q", then, answer.Code, answer.Header().Get("Location"))
		}
	}
}

// The pages for a guest hold no script, and draw what was typed as text.
func TestTheGuestsPagesDrawText(t *testing.T) {
	a := hosting(t, "media")
	id := a.letsIn(a.cookie, url.Values{"name": {`<script>alert("1")</script>`}, "plugin": {"media"}})
	link := a.links(a.cookie, id)
	refused := a.postAs("/guests/new", url.Values{"name": {`"><script>`}, "until": {`"><script>`}}, a.cookie)
	if refused.Code != http.StatusBadRequest {
		t.Errorf("a form that says nothing right: %d", refused.Code)
	}
	a.joins(link, otherCode)
	for name, page := range map[string]*httptest.ResponseRecorder{
		"the list": a.get("/guests", a.cookie), "the form": a.get("/guests/new", a.cookie), "a guest": a.get("/guests/"+id, a.cookie),
		"the devices": a.get("/devices", a.cookie), "the code": a.get("/devices/pair", a.cookie), "the link": a.opens(link),
		"the link over": a.opens("/invite/made-up"), "refused": refused,
	} {
		body := strings.ToLower(page.Body.String())
		if !strings.Contains(body, "<h1>") {
			t.Errorf("%s was not drawn", name)
		}
		for _, forbidden := range []string{"<script", " style=", "<style", "<img", "<iframe", " onclick"} {
			if strings.Contains(body, forbidden) {
				t.Errorf("%s holds %q", name, forbidden)
			}
		}
	}
	if page := a.get("/guests/made-up", a.cookie); page.Code != http.StatusNotFound {
		t.Errorf("a guest there is none of: %d", page.Code)
	}
}
