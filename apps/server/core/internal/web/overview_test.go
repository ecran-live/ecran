package web_test

import (
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/web"
)

// The owner's first page: the server at a glance, as it is the moment the
// page is asked.

// has says whether a page holds every one of some texts.
func has(page string, texts ...string) (missing string, all bool) {
	for _, text := range texts {
		if !strings.Contains(page, text) {
			return text, false
		}
	}
	return "", true
}

func TestTheFirstPageSaysWhatIsSo(t *testing.T) {
	folder := t.TempDir()
	os.WriteFile(filepath.Join(folder, "A Film (2001).mkv"), []byte("a film"), 0o644)
	os.WriteFile(filepath.Join(folder, "Night of the Living Dead (1968) [imdbid-tt0063350].mkv"), []byte("a film"), 0o644)
	b := startCollecting(t, t.TempDir(), "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, []string{folder})
	cookie := cookieOf(t, b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}}))

	// A server that is new says what to do first, and what each empty list
	// is for.
	page := b.get("/", cookie).Body.String()
	if missing, all := has(page, "Make it play", "2 of 3 done", "No device is paired yet", `href="/devices/pair"`,
		"Nothing plays at this moment.", "Nobody is let in yet.", "All is well"); !all {
		t.Fatalf("the first page of a new server has no %q", missing)
	}

	// What the folders hold, and what in them has no id, which asks for
	// its owner before anything else.
	b.collection.Read()
	page = b.get("/", cookie).Body.String()
	if missing, all := has(page, "One title in the collection has no id, so no device is shown it.", `<a href="/collection">Collection</a> lists it.`,
		`<span class="much">1 <small>film</small></span>`, "Asks for you"); !all {
		t.Fatalf("the first page has no %q", missing)
	}
	if strings.Contains(page, "All is well") {
		t.Error("the first page says all is well while a title has no id")
	}

	// A device that is paired is listed, and the first steps are done.
	b.paired(cookie, code, "A device")
	page = b.get("/", cookie).Body.String()
	if missing, all := has(page, "<strong>A device</strong>", `<span class="much">1</span><span class="under">All of them yours</span>`); !all {
		t.Fatalf("the first page has no %q", missing)
	}
	if strings.Contains(page, "Make it play") || strings.Contains(page, "No device is paired yet") {
		t.Error("the first page still says what to do first")
	}

	// A play is told while it flows: the device and where from, and when
	// it ended, nothing.
	devices := b.kept.Devices()
	_, done, err := b.playing.Begin("a reference", devices[0], domain.CollectionName)
	if err != nil {
		t.Fatal(err)
	}
	page = b.get("/", cookie).Body.String()
	if missing, all := has(page, `<span class="much">1</span><span class="under">A device</span>`, "From the collection", "Playing</span>"); !all {
		t.Fatalf("the first page of a server that plays has no %q", missing)
	}
	if strings.Contains(page, "a reference") || strings.Contains(page, "Nothing plays at this moment.") {
		t.Error("the first page says a play's reference, or that nothing plays")
	}
	done()
	b.clock.Advance(domain.PlayHold)
	if page = b.get("/", cookie).Body.String(); !strings.Contains(page, "Nothing plays at this moment.") {
		t.Error("the first page still says a play that ended")
	}

	// Nobody who is not signed in is shown any of it.
	for _, hidden := range []string{"Playing now", "A device", "At a glance", folder, domain.Version} {
		if strings.Contains(b.get("/", nil).Body.String(), hidden) {
			t.Errorf("the page nobody signed in to holds %q", hidden)
		}
	}
}

// A way carries the number of what behind it asks for the owner, on every
// page of theirs, beside the page and under it: what the first page says
// in a line.
func TestAWayCarriesTheNumberOfWhatAsks(t *testing.T) {
	folder := t.TempDir()
	os.WriteFile(filepath.Join(folder, "A Film (2001).mkv"), []byte("a film"), 0o644)
	b := startCollecting(t, t.TempDir(), "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, []string{folder})
	cookie := cookieOf(t, b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}}))
	const asks = `Collection<span class="asks">1<span class="unseen"> thing asks for you</span></span></a>`
	if page := b.get("/devices", cookie).Body.String(); strings.Contains(page, `Collection<span class="asks">`) {
		t.Fatal("the collection's way carries a number before a file was found")
	}
	b.collection.Read()
	for _, path := range []string{"/", "/devices", "/collection"} {
		if page := b.get(path, cookie).Body.String(); strings.Count(page, asks) != 2 {
			t.Errorf("%s: the collection's way does not carry what asks for the owner", path)
		}
	}
}
