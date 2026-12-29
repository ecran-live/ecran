package main

import (
	"context"
	json "encoding/json/v2"
	"errors"
	"html"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// A server told folders it cannot take does not start.
func TestTheServerRefusesFoldersItCannotRead(t *testing.T) {
	many := make([]string, domain.MaxCollectionFolders+1)
	for i := range many {
		many[i] = filepath.Join(t.TempDir(), strconv.Itoa(i))
	}
	// Whole paths on every system: /srv/films is none on Windows.
	films := filepath.Join(t.TempDir(), "films")
	for name, c := range map[string]struct{ folders, every, says string }{
		"a path that is not whole": {"films", "", "ECRAN_COLLECTION"},
		"a folder twice":           {films + string(os.PathListSeparator) + films + string(filepath.Separator), "", "named twice"},
		"too many folders":         {strings.Join(many, string(os.PathListSeparator)), "", "at most"},
		"not a number":             {films, "hourly", "ECRAN_COLLECTION_EVERY_S"},
	} {
		values := map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_COLLECTION": c.folders, "ECRAN_COLLECTION_EVERY_S": c.every}
		// A server that took them would start: it is ended at once, and
		// says nothing.
		ended, end := context.WithCancel(context.Background())
		end()
		if err := run(ended, env(values), io.Discard, nil); err == nil || !strings.Contains(err.Error(), c.says) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

// How often the folders are read is held to its bounds: no more often
// than a minute, no less than a week, never a time that is none.
func TestHowOftenTheFoldersAreReadIsBounded(t *testing.T) {
	for _, refused := range []string{"10", "59", "0", "-3600", "604801", "hourly", "3600s"} {
		if every, err := readEvery(refused); err == nil {
			t.Errorf("%q was taken as %v", refused, every)
		}
	}
	for given, every := range map[string]time.Duration{"": time.Hour, "off": 0, "60": time.Minute, "604800": 7 * 24 * time.Hour} {
		if got, err := readEvery(given); err != nil || got != every {
			t.Errorf("%q: %v %v", given, got, err)
		}
	}
}

// matroska is a film's first bytes, then something.
var matroska = append([]byte{0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x86, 0x81, 0x01, 0x42, 0x82, 0x88}, []byte("matroska0123456789abcdef")...)

// P6 passes here: the program as it runs, a folder named, a film and an
// episode in it, listed to a paired device and played. Nothing of them is
// written into the log or the records.
func TestAFilmAndAnEpisodeInAFolderAreListedAndPlay(t *testing.T) {
	folder := t.TempDir()
	film := append(append([]byte{}, matroska...), make([]byte, 2000)...)
	for at, content := range map[string][]byte{
		"Films/Night of the Living Dead (1968) [imdbid-tt0063350]/Night of the Living Dead (1968).mkv": film,
		"Series/Friends (1994)/tvshow.nfo":                     []byte(`<tvshow><uniqueid type="imdb">tt0108778</uniqueid></tvshow>`),
		"Series/Friends (1994)/Season 01/Friends - S01E02.mkv": film,
	} {
		name := filepath.Join(folder, filepath.FromSlash(at))
		os.MkdirAll(filepath.Dir(name), 0o755)
		if err := os.WriteFile(name, content, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	dir := t.TempDir()
	address, out := startedWith(t, map[string]string{
		"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_COLLECTION": folder, "ECRAN_COLLECTION_EVERY_S": "off",
	})
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	page := map[string]string{"Origin": "http://" + address}
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass, page)
	page["Cookie"] = claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value
	device := map[string]string{"Authorization": "Bearer " + pairOver(t, address, page["Cookie"], "48291357", "The television").Credential}

	season, episode := 1, 2
	var played []string
	for _, title := range []contract.Title{
		{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}},
		{Kind: "series", IDs: contract.IDs{IMDb: "tt0108778"}, Season: &season, Episode: &episode},
	} {
		asked, _ := json.Marshal(contract.VersionsAsk{Title: title})
		var versions contract.Versions
		// The folders are read at the start, beside the server's answers.
		for deadline := time.Now().Add(5 * time.Second); len(versions.Versions) == 0 && time.Now().Before(deadline); time.Sleep(20 * time.Millisecond) {
			answer, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked), device)
			if err := json.Unmarshal(body, &versions); err != nil || answer.StatusCode != http.StatusOK {
				t.Fatalf("versions: %d %s", answer.StatusCode, body)
			}
		}
		if len(versions.Versions) != 1 || versions.Partial {
			t.Fatalf("%s: %+v", title.IDs.IMDb, versions)
		}
		reference, _ := versions.Versions[0].Play.MarshalText()
		answer, body := send(t, http.MethodGet, address, "/v1/play/"+string(reference), "", "", map[string]string{"Range": "bytes=0-99"})
		if answer.StatusCode != http.StatusPartialContent || answer.Header.Get("Content-Type") != "video/x-matroska" || string(body) != string(film[:100]) {
			t.Fatalf("%s: %d %s %d", title.IDs.IMDb, answer.StatusCode, answer.Header.Get("Content-Type"), len(body))
		}
		played = append(played, string(reference))
	}
	if answer, body := send(t, http.MethodGet, address, "/v1/rows", "", "", device); answer.StatusCode != http.StatusOK || !strings.Contains(string(body), `"collection/new"`) {
		t.Fatalf("rows: %d %s", answer.StatusCode, body)
	}
	// The server was given no key for a catalogue: of a title in its folders
	// it says what the files say, and of any other that it has none.
	titled, said := send(t, http.MethodGet, address, "/v1/titles/tt0108778?kind=series", "", "", device)
	var series contract.CatalogueTitle
	if err := json.Unmarshal(said, &series); err != nil || titled.StatusCode != http.StatusOK || series.Name != "Friends" || series.Year != 1994 ||
		len(series.Seasons) != 1 || len(series.Seasons[0].Episodes) != 1 || series.Seasons[0].Episodes[0].Number != 2 {
		t.Fatalf("the series, from its files: %d %s", titled.StatusCode, said)
	}
	if answer, body := send(t, http.MethodGet, address, "/v1/titles/tt0046642?kind=series", "", "", device); answer.StatusCode != http.StatusNotFound || !strings.Contains(string(body), contract.NoCatalogue) {
		t.Fatalf("a series no file is of: %d %s", answer.StatusCode, body)
	}
	for _, private := range append(played, "tt0063350", "tt0108778", "Night of the Living Dead", "Friends") {
		if strings.Contains(out.String(), private) {
			t.Fatalf("the log holds %q: %s", private, out.String())
		}
	}
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !strings.Contains(string(kept), `"secret"`) || strings.Contains(string(kept), "tt0063350") || strings.Contains(string(kept), "Friends") {
		t.Fatalf("the records: %s", kept)
	}
}

// runUntil is the server run until it is stopped: its address, what it
// wrote, and what stops it and waits for its end.
func runUntil(t *testing.T, values map[string]string) (string, *safe, func()) {
	t.Helper()
	ctx, cancel := context.WithCancel(context.Background())
	out := &safe{}
	address := make(chan net.Addr, 1)
	ended := make(chan error, 1)
	go func() { ended <- run(ctx, env(values), out, func(a net.Addr) { address <- a }) }()
	stopped := false
	stop := func() {
		if stopped {
			return
		}
		stopped = true
		cancel()
		select {
		case err := <-ended:
			if err != nil && !errors.Is(err, http.ErrServerClosed) {
				t.Errorf("the server ended with: %v", err)
			}
		case <-time.After(10 * time.Second):
			t.Error("the server did not end")
		}
	}
	t.Cleanup(stop)
	select {
	case a := <-address:
		return a.String(), out, stop
	case err := <-ended:
		t.Fatalf("the server did not start: %v", err)
	case <-time.After(10 * time.Second):
		t.Fatal("the server did not start")
	}
	return "", nil, nil
}

// The program as it runs, told no folder and no name: its owner names a
// folder and the server at its pages, with the password; the folder's film
// plays without a start, and a server started again has both, from its
// records alone.
func TestAFolderAndANameGivenAtThePageOutliveTheServer(t *testing.T) {
	home, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	films := filepath.Join(home, "Films & series")
	film := append(append([]byte{}, matroska...), make([]byte, 2000)...)
	os.MkdirAll(films, 0o755)
	if err := os.WriteFile(filepath.Join(films, "Night of the Living Dead (1968) [imdbid-tt0063350].mkv"), film, 0o644); err != nil {
		t.Fatal(err)
	}
	dir := t.TempDir()
	told := map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_COLLECTION_EVERY_S": "off", "HOME": home, "USERPROFILE": home}
	address, out, stop := runUntil(t, told)
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	const form = "application/x-www-form-urlencoded"
	page := map[string]string{"Origin": "http://" + address}
	claimed, _ := send(t, http.MethodPost, address, "/claim", form, "word="+word+"&password="+pass+"&again="+pass, page)
	page["Cookie"] = claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value
	device := map[string]string{"Authorization": "Bearer " + pairOver(t, address, page["Cookie"], "48291357", "The television").Credential}

	asked, _ := json.Marshal(contract.VersionsAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}}})
	versions := func(address string) contract.Versions {
		t.Helper()
		var versions contract.Versions
		for deadline := time.Now().Add(5 * time.Second); len(versions.Versions) == 0 && time.Now().Before(deadline); time.Sleep(20 * time.Millisecond) {
			if _, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked), device); json.Unmarshal(body, &versions) != nil {
				versions = contract.Versions{}
			}
		}
		return versions
	}
	if _, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked), device); string(body) != `{"versions":[],"partial":false}` {
		t.Fatalf("a film of no folder: %s", body)
	}
	// The walk begins at the home the system names, and lists its folder.
	if _, begin := send(t, http.MethodGet, address, "/collection/folders/add", "", "", page); !strings.Contains(string(begin), "<code>"+html.EscapeString(home)+"</code>") {
		t.Fatalf("where the walk begins: %s", begin)
	}
	if _, at := send(t, http.MethodGet, address, "/collection/folders/add?at="+url.QueryEscape(home), "", "", page); !strings.Contains(string(at), ">Films &amp; series</a>") {
		t.Fatalf("the home: %s", at)
	}
	added, body := send(t, http.MethodPost, address, "/collection/folders/add", form, "folder="+url.QueryEscape(films)+"&password="+pass, page)
	if added.StatusCode != http.StatusSeeOther {
		t.Fatalf("the folder: %d %s", added.StatusCode, body)
	}
	named, body := send(t, http.MethodPost, address, "/server/name", form, "name=Ecran+upstairs&password="+pass, page)
	if named.StatusCode != http.StatusSeeOther {
		t.Fatalf("the name: %d %s", named.StatusCode, body)
	}
	// Read at once: no start between.
	first := versions(address)
	if len(first.Versions) != 1 {
		t.Fatalf("the folder's film: %+v", first)
	}
	reference, _ := first.Versions[0].Play.MarshalText()
	if answer, body := send(t, http.MethodGet, address, "/v1/play/"+string(reference), "", "", map[string]string{"Range": "bytes=0-99"}); answer.StatusCode != http.StatusPartialContent || string(body) != string(film[:100]) {
		t.Fatalf("its play: %d", answer.StatusCode)
	}
	if _, self := send(t, http.MethodGet, address, "/server", "", "", page); !strings.Contains(string(self), "called <strong>Ecran upstairs</strong>") || !strings.Contains(string(self), "listens on its own machine alone") {
		t.Fatalf("the server's page: %s", self)
	}
	stop()

	address, out, _ = runUntil(t, told)
	if !strings.Contains(out.String(), "the collection's folder "+films+" is named") {
		t.Fatalf("the log of the second start: %s", out.String())
	}
	if again := versions(address); len(again.Versions) != 1 {
		t.Fatalf("the folder's film after a start: %+v", again)
	}
	signedIn, _ := send(t, http.MethodPost, address, "/sign-in", form, "password="+pass, map[string]string{"Origin": "http://" + address})
	page = map[string]string{"Origin": "http://" + address, "Cookie": signedIn.Cookies()[0].Name + "=" + signedIn.Cookies()[0].Value}
	if _, self := send(t, http.MethodGet, address, "/server", "", "", page); !strings.Contains(string(self), "called <strong>Ecran upstairs</strong>") {
		t.Fatalf("the name after a start: %s", self)
	}
	// Nothing of a film is in the log or the records; the folder is.
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if strings.Contains(string(kept), "tt0063350") || strings.Contains(out.String(), "Night of the Living Dead") || !strings.Contains(string(kept), `"folders"`) || !strings.Contains(string(kept), `"Ecran upstairs"`) {
		t.Fatalf("the records: %s\nthe log: %s", kept, out.String())
	}
}

// Where the system names no home, or what it names is no whole path, a walk
// begins without one.
func TestTheHomeIsTheSystemsOwnVariable(t *testing.T) {
	variable := "HOME"
	if runtime.GOOS == "windows" {
		variable = "USERPROFILE"
	}
	whole := t.TempDir()
	for given, want := range map[string]string{"": "", "home": "", whole: whole, whole + string(filepath.Separator) + "." + string(filepath.Separator): whole} {
		cfg, err := readConfig(env(map[string]string{"ECRAN_DATA_DIR": "/srv/ecran", variable: given}))
		if err != nil || cfg.home != want {
			t.Errorf("%q: %q %v", given, cfg.home, err)
		}
	}
}
