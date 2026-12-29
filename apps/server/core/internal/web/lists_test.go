package web_test

import (
	"net/http"
	"net/netip"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// Every page of the owner's says which server it is, and whether devices
// find it, beside its ways: what the act answers whoever is signed in. A
// page anybody is shown says neither.
func TestEveryPageOfTheOwnersSaysWhichServerItIs(t *testing.T) {
	b, cookie := owned(t)
	const box = `<a class="server" href="/server"><strong>`
	paths := []string{"/", "/devices", "/guests", "/guests/new", "/collection", "/plugins", "/server", "/password"}
	for _, path := range paths {
		if page := b.get(path, cookie).Body.String(); !strings.Contains(page, box) || !strings.Contains(page, "Found on your network</span>") {
			t.Errorf("%s does not say which server it is, and that it is found", path)
		}
	}
	// What it says is what is so when the page is asked.
	b.network.Say(domain.Finding{Port: 32726, Networks: []domain.FoundOn{{Network: "en0", Addresses: []netip.Addr{netip.MustParseAddr("192.168.0.10")}, Why: domain.NotFoundRefused}}})
	for _, path := range paths {
		if page := b.get(path, cookie).Body.String(); !strings.Contains(page, "Not found on your network</span>") || strings.Contains(page, "Found on your network</span>") {
			t.Errorf("%s does not say that the server is not found", path)
		}
	}
	for name, page := range map[string]string{
		"the first start": unclaimed(t).get("/", nil).Body.String(),
		"the sign-in":     b.get("/", nil).Body.String(),
	} {
		for _, said := range []string{`class="server"`, "on your network</span>"} {
			if strings.Contains(page, said) {
				t.Errorf("%s holds %s", name, said)
			}
		}
	}
}

// A device is listed under whose it is: the owner's under "Yours", a
// guest's under the guest, with the day the guest is let in until; and a
// guest's row says how many days that leaves.
func TestADeviceIsListedUnderWhoseItIs(t *testing.T) {
	b, cookie := owned(t)
	b.paired(cookie, code, "The television")
	id := b.letsIn(cookie, url.Values{"collection": {"yes"}})
	device := doubles.NewDevice(otherCode)
	if answer := b.postAs("/devices/pair", url.Values{"code": {otherCode}, "guest": {id}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("typing: %d %s", answer.Code, answer.Body)
	}
	b.asks(device)
	if answer := b.proves(device, "A tablet"); answer.Code != http.StatusOK {
		t.Fatalf("the proof: %d", answer.Code)
	}

	list := b.get("/devices", cookie).Body.String()
	at := 0
	for _, next := range []string{`<h2>Yours <span class="count">1</span>`, "<strong>The television</strong>", `<h2><a href="/guests/` + id + `">Ana</a>, your guest <span class="count">1</span>`,
		`until <time datetime="2030-01-06">Sunday</time>, 5 days left`, "<strong>A tablet</strong>"} {
		found := strings.Index(list[at:], next)
		if found < 0 {
			t.Fatalf("the list does not go on with %q: %s", next, list[at:])
		}
		at += found + len(next)
	}
	if strings.Contains(list, "<table") || strings.Contains(list, ">Back<") {
		t.Error("the list is a table still, or leads back")
	}

	guests := b.get("/guests", cookie).Body.String()
	if !strings.Contains(guests, "<span>1 device</span>") || !strings.Contains(guests, `until <time datetime="2030-01-06">Sunday</time>, 5 days left`) {
		t.Errorf("the guests: %s", guests)
	}
}

// No page writes a time by itself: every one is said by the domain, as a
// person says it, where the server is. A page that formatted an hour would
// say the world's clock's, which is nobody's at home.
func TestNoPageWritesAnHourByItself(t *testing.T) {
	pages, err := filepath.Glob(filepath.Join("templates", "*.html"))
	if err != nil || len(pages) == 0 {
		t.Fatal(err, pages)
	}
	for _, page := range pages {
		text, err := os.ReadFile(page)
		if err != nil {
			t.Fatal(err)
		}
		for _, written := range []string{"UTC", "15:04", "<table"} {
			if strings.Contains(string(text), written) {
				t.Errorf("%s holds %q", page, written)
			}
		}
	}
}
