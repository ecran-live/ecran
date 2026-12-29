package web_test

import (
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
)

// The collection over HTTP: a file of the folder listed and played as a
// plugin's version is, its name drawn as text on the owner's page, and an
// id typed there.

// matroska is a film's first bytes, then something.
var matroska = append([]byte{0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x86, 0x81, 0x01, 0x42, 0x82, 0x88}, []byte("matroska0123456789abcdef")...)

type collecting struct {
	*playing
	folder string
}

// withCollecting is a server with its owner, a folder named, stand-ins
// turned on, a paired device and a real listener.
func withCollecting(t *testing.T, names ...string) *collecting {
	t.Helper()
	folder := t.TempDir()
	named, stands := standins(t, names...)
	b := startCollecting(t, t.TempDir(), "", named, plugins.DefaultTimes, plugins.DefaultPlayTimes, playLimits, []string{folder})
	a := ready(t, b, stands, names...)
	return &collecting{playing: &playing{asking: a, address: "https://" + b.listens(playLimits), client: b.device()}, folder: folder}
}

func (c *collecting) put(at string, content []byte) {
	c.t.Helper()
	name := filepath.Join(c.folder, filepath.FromSlash(at))
	if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
		c.t.Fatal(err)
	}
	if err := os.WriteFile(name, content, 0o644); err != nil {
		c.t.Fatal(err)
	}
}

func TestAFileOfTheCollectionPlaysFromItsAddress(t *testing.T) {
	c := withCollecting(t, "media")
	film := append(append([]byte{}, matroska...), make([]byte, 4000)...)
	c.put("Night of the Living Dead (1968) [imdbid-tt0063350]/Night of the Living Dead (1968) - 1080p.mkv", film)
	c.collection.Read()

	versions := read[contract.Versions](t, c.versions(c.credential))
	if len(versions.Versions) < 2 || versions.Versions[0].Label != "Night of the Living Dead (1968) - 1080p" ||
		versions.Versions[0].File == nil || versions.Versions[0].File.Name != "Night of the Living Dead (1968) - 1080p.mkv" ||
		versions.Versions[0].Video == nil || versions.Versions[0].Video.Height != 1080 {
		t.Fatalf("the collection's version first: %+v", versions.Versions)
	}
	reference := c.references(c.credential)[0]
	answer := c.play(http.MethodGet, reference, map[string]string{"Range": "bytes=10-99"})
	body, _ := io.ReadAll(answer.Body)
	if answer.StatusCode != http.StatusPartialContent || answer.Header.Get("Content-Type") != "video/x-matroska" ||
		answer.Header.Get("Content-Range") != "bytes 10-99/4036" || string(body) != string(film[10:100]) ||
		answer.Header.Get("X-Content-Type-Options") != "nosniff" {
		t.Fatalf("%d %v %d", answer.StatusCode, answer.Header, len(body))
	}
	head := c.play(http.MethodHead, reference, nil)
	if head.StatusCode != http.StatusOK || head.ContentLength != 4036 {
		t.Fatalf("%d %d", head.StatusCode, head.ContentLength)
	}
}

// T: a list of addresses, a page or a script dressed as a film. It is not
// sent, whatever its name says.
func TestAFileDressedAsAFilmIsUnavailable(t *testing.T) {
	c := withCollecting(t)
	c.put("Night (1968) [imdbid-tt0063350].mkv", []byte("<!doctype html><script>alert(1)</script>"))
	c.collection.Read()
	answer := c.play(http.MethodGet, c.references(c.credential)[0], nil)
	if answer.StatusCode != http.StatusServiceUnavailable || wordOf(t, answer) != contract.Unavailable {
		t.Fatalf("%d", answer.StatusCode)
	}
}

func TestTheCollectionsRowComesFirst(t *testing.T) {
	c := withCollecting(t)
	c.put("Night of the Living Dead (1968) [imdbid-tt0063350].mkv", matroska)
	c.put("Friends (1994) [imdb-tt0108778]/Season 01/Friends - S01E02.mkv", matroska)
	c.collection.Read()
	rows := read[contract.Rows](t, c.app(http.MethodGet, "/v1/rows", nil, c.credential))
	if len(rows.Rows) != 1 || rows.Rows[0].ID != "collection/new" || len(rows.Rows[0].Titles) != 2 {
		t.Fatalf("%+v", rows)
	}
}

// T: a name drawn as markup. A file's name is somebody else's text, and is
// drawn on the owner's page as text, in the page and in its forms.
func TestAFilesNameIsDrawnAsText(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("Windows takes no < or \" in a file's name")
	}
	c := withCollecting(t)
	c.put(`<script>alert(1)</script>" onmouseover="alert(2) (2020).mkv`, matroska)
	c.collection.Read()
	page := c.get("/collection", c.cookie).Body.String()
	for _, raw := range []string{"<script>", `" onmouseover="`} {
		if strings.Contains(page, raw) {
			t.Errorf("the page holds %q", raw)
		}
	}
	if !strings.Contains(page, "&lt;script&gt;") {
		t.Fatalf("the name is not on the page: %s", page)
	}
}

// A file without an id stands on the page as what was read of its name, with
// a link that looks it up: an address a browser takes as it is written.
func TestAFileWithoutAnIdIsListedWithItsLookup(t *testing.T) {
	c := withCollecting(t)
	c.put("His.Girl.Friday.1940.1080p.mkv", matroska)
	c.put("Friends (1994)/Season 01/Friends S01E02.mkv", matroska)
	c.collection.Read()
	page := c.get("/collection", c.cookie).Body.String()
	for _, says := range []string{
		`q=His%20Girl%20Friday%201940" `, `q=Friends%201994" `, "a series, 1 episode</span>",
	} {
		if !strings.Contains(page, says) {
			t.Errorf("%q is not on the page: %s", says, page)
		}
	}
	c.put("Friends (1994)/Season 01/Friends S01E03.mkv", matroska)
	c.collection.Read()
	if page := c.get("/collection", c.cookie).Body.String(); !strings.Contains(page, "a series, 2 episodes</span>") {
		t.Errorf("two episodes: %s", page)
	}
}

func TestAnIdIsTypedAtThePage(t *testing.T) {
	c := withCollecting(t)
	c.put("Night (1968)/Night (1968).mkv", matroska)
	c.collection.Read()
	if versions := read[contract.Versions](t, c.versions(c.credential)); len(versions.Versions) != 0 {
		t.Fatalf("a file without an id was offered: %+v", versions)
	}
	form := url.Values{"folder": {c.folder}, "key": {"Night (1968)/Night (1968).mkv"}, "id": {"https://www.imdb.com/title/tt0063350/"}}
	if answer := c.postAs("/collection/match", form, nil); answer.Code == http.StatusSeeOther {
		t.Fatal("an id was typed without the owner")
	}
	if answer := c.postAs("/collection/match", url.Values{"folder": {c.folder}, "key": {"Night (1968)/Night (1968).mkv"}, "id": {"Night"}}, c.cookie); answer.Code != http.StatusBadRequest {
		t.Fatalf("no id: %d", answer.Code)
	}
	if answer := c.postAs("/collection/match", form, c.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	if versions := read[contract.Versions](t, c.versions(c.credential)); len(versions.Versions) != 1 {
		t.Fatalf("the typed id: %+v", versions)
	}
	if answer := c.postAs("/collection/forget", url.Values{"folder": {c.folder}, "key": {"Night (1968)/Night (1968).mkv"}}, c.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	if answer := c.postAs("/collection/read", url.Values{}, c.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
}
