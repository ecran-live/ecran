package web_test

import (
	"html"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/web"
)

// The collection's folders at the owner's page: the machine's folders
// walked, one added with the password, one removed.

// housed is a server with its owner whose folders are the owner's to name,
// on a machine whose home holds a folder of films, a file and a hidden
// folder. A variable's folders, where given, rule.
func housed(t *testing.T, variable ...string) (*bench, *http.Cookie, string) {
	t.Helper()
	dir, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	b := startCalled(t, dir, "", "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, variable, true, "")
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", answer.Code, answer.Body)
	}
	films := filepath.Join(b.home, "Films")
	for _, folder := range []string{films, filepath.Join(b.home, ".hidden"), filepath.Join(b.home, "Series")} {
		if err := os.MkdirAll(folder, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	for _, file := range []string{filepath.Join(films, "Night (1968) [imdbid-tt0063350].mkv"), filepath.Join(b.home, "A file of the home.mkv")} {
		if err := os.WriteFile(file, matroska, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	return b, cookieOf(t, answer), films
}

func addPage(at string) string {
	if at == "" {
		return "/collection/folders/add"
	}
	return "/collection/folders/add?at=" + url.QueryEscape(at)
}

// hrefs are the addresses the page's links to a folder lead to.
func hrefs(page string) []string {
	var all []string
	for _, found := range regexp.MustCompile(`href="(/collection/folders/add\?at=[^"]*)"`).FindAllStringSubmatch(page, -1) {
		all = append(all, html.UnescapeString(found[1]))
	}
	return all
}

func TestAFolderIsFoundAndAddedAtThePage(t *testing.T) {
	b, cookie, films := housed(t)
	page := b.get("/collection", cookie).Body.String()
	if !strings.Contains(page, "The collection has no folder yet") || !strings.Contains(page, `href="/collection/folders/add"`) {
		t.Fatalf("before a folder is named: %s", page)
	}
	begin := b.get(addPage(""), cookie)
	if begin.Code != http.StatusOK || !strings.Contains(begin.Body.String(), "<code>"+html.EscapeString(b.home)+"</code>") || !strings.Contains(begin.Body.String(), "the home folder") || strings.Contains(begin.Body.String(), "the one you are in") {
		t.Fatalf("where the walk begins: %d %s", begin.Code, begin.Body)
	}
	// From the home, by the page's own links, to the folder.
	at := b.get(hrefs(begin.Body.String())[0], cookie).Body.String()
	if !strings.Contains(at, ">Films</a>") || !strings.Contains(at, ">Series</a>") {
		t.Fatalf("the home: %s", at)
	}
	// No file's name is told, and nothing hidden.
	for _, not := range []string{"A file of the home", ".hidden", "records.json", ".mkv"} {
		if strings.Contains(at, not) {
			t.Fatalf("the list holds %q: %s", not, at)
		}
	}
	var inFilms string
	for _, href := range hrefs(at) {
		if strings.HasSuffix(href, "Films") {
			inFilms = b.get(href, cookie).Body.String()
		}
	}
	if !strings.Contains(inFilms, `value="`+html.EscapeString(films)+`"`) || !strings.Contains(inFilms, "It holds no folder to go into") || !strings.Contains(inFilms, "the one you are in, unless you type another") {
		t.Fatalf("the folder: %s", inFilms)
	}
	added := b.postAs("/collection/folders/add", url.Values{"at": {films}, "folder": {films}, "password": {password}}, cookie)
	if added.Code != http.StatusSeeOther || added.Header().Get("Location") != "/collection" {
		t.Fatalf("%d %s", added.Code, added.Body)
	}
	b.collection.Read()
	page = b.get("/collection", cookie).Body.String()
	if !strings.Contains(page, "<code>"+html.EscapeString(films)+"</code>") || !strings.Contains(page, `action="/collection/folders/remove"`) || !strings.Contains(page, "<span>1 film, ") {
		t.Fatalf("after it: %s", page)
	}
	if !strings.Contains(b.recordsFile(), `"folders"`) {
		t.Fatalf("the records: %s", b.recordsFile())
	}
	// Named already: said where it is walked into, before anything is typed.
	if again := b.get(addPage(films), cookie).Body.String(); !strings.Contains(again, "cannot be added as things stand") {
		t.Fatalf("a folder named already: %s", again)
	}
}

// Naming a folder widens the server: the form carries the password, and
// nothing else stands for it.
func TestAFolderIsAddedOnlyWithThePassword(t *testing.T) {
	b, cookie, films := housed(t)
	for _, form := range []url.Values{
		{"folder": {films}, "password": {"not the password at all"}},
		{"folder": {films}},
	} {
		b.clock.Advance(domain.ThrottleLongestWait)
		answer := b.postAs("/collection/folders/add", form, cookie)
		if answer.Code != http.StatusForbidden || title(answer) != "Add a folder" || !strings.Contains(answer.Body.String(), "That is not the password") {
			t.Fatalf("%v: %d %s", form, answer.Code, answer.Body)
		}
		// What was typed is there to be sent again, and the password is not.
		if body := answer.Body.String(); !strings.Contains(body, `value="`+html.EscapeString(films)+`"`) || strings.Contains(body, "not the password at all") {
			t.Fatalf("%s", body)
		}
	}
	if answer := b.postAs("/collection/folders/add", url.Values{"folder": {films}, "password": {password}}, nil); answer.Code != http.StatusForbidden {
		t.Fatalf("without a sign-in: %d", answer.Code)
	}
	if b.collection.Named() || strings.Contains(b.recordsFile(), `"folders"`) {
		t.Fatal("a folder was named without the password")
	}
	// What is no folder is said on the same page.
	b.clock.Advance(domain.ThrottleLongestWait)
	for typed, status := range map[string]int{"Films": http.StatusBadRequest, filepath.Join(b.home, "No such one"): http.StatusNotFound, b.dir: http.StatusConflict} {
		answer := b.postAs("/collection/folders/add", url.Values{"folder": {typed}, "password": {password}}, cookie)
		if answer.Code != status || title(answer) != "Add a folder" || !strings.Contains(answer.Body.String(), `value="`+html.EscapeString(typed)+`"`) {
			t.Fatalf("%q: %d %s", typed, answer.Code, answer.Body)
		}
	}
}

// The walk shows the names of the machine's folders: only to who gave the
// password a moment ago. The form itself carries the password, and is
// there without the list.
func TestTheListOfFoldersIsShownOnThePasswordJustGiven(t *testing.T) {
	b, cookie, films := housed(t)
	b.clock.Advance(domain.AskedLife)
	for _, at := range []string{"", b.home} {
		answer := b.get(addPage(at), cookie)
		if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/confirm?then="+url.QueryEscape("/collection/folders/add") {
			t.Fatalf("at %q, the password given long ago: %d %s", at, answer.Code, answer.Header().Get("Location"))
		}
		if strings.Contains(answer.Body.String(), "Films") {
			t.Fatalf("the list was sent: %s", answer.Body)
		}
	}
	if answer := b.get(addPage(b.home), nil); answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/" {
		t.Fatalf("without a sign-in: %d", answer.Code)
	}
	// A wrong password in the form, long after: the form again, no list.
	wrong := b.postAs("/collection/folders/add", url.Values{"at": {b.home}, "folder": {films}, "password": {"not the password at all"}}, cookie)
	if wrong.Code != http.StatusForbidden || strings.Contains(wrong.Body.String(), ">Series</a>") || !strings.Contains(wrong.Body.String(), "give your password again") {
		t.Fatalf("%d %s", wrong.Code, wrong.Body)
	}
	b.clock.Advance(domain.ThrottleLongestWait)
	if answer := b.postAs("/confirm", url.Values{"then": {"/collection/folders/add"}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/collection/folders/add" {
		t.Fatalf("the password again: %d %s", answer.Code, answer.Header().Get("Location"))
	}
	if answer := b.get(addPage(b.home), cookie); answer.Code != http.StatusOK || !strings.Contains(answer.Body.String(), ">Films</a>") {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
}

// T: a name drawn as markup. A folder's name is somebody else's text: it is
// drawn as text, and the link into it is an address a browser takes as it
// is written and the server reads back as the same folder.
func TestAFoldersNameIsDrawnAsText(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("Windows takes no < or \" in a folder's name")
	}
	b, cookie, _ := housed(t)
	odd := filepath.Join(b.home, `<script>alert(1)<script>" onmouseover="alert(2)&at=%2Fetc#?`)
	if err := os.MkdirAll(filepath.Join(odd, "Inside it"), 0o755); err != nil {
		t.Fatal(err)
	}
	page := b.get(addPage(b.home), cookie).Body.String()
	for _, raw := range []string{"<script>alert", `" onmouseover="`} {
		if strings.Contains(page, raw) {
			t.Errorf("the page holds %q", raw)
		}
	}
	if !strings.Contains(page, "&lt;script&gt;alert(1)") {
		t.Fatalf("the name is not on the page: %s", page)
	}
	var inside string
	for _, href := range hrefs(page) {
		if strings.Contains(href, "script") {
			inside = b.get(href, cookie).Body.String()
		}
	}
	if !strings.Contains(inside, ">Inside it</a>") || strings.Contains(inside, "<script>alert") {
		t.Fatalf("the link into it leads elsewhere: %s", inside)
	}
	// And as a folder of the collection, on its page and in its form.
	if answer := b.postAs("/collection/folders/add", url.Values{"folder": {odd}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	b.collection.Read()
	if page = b.get("/collection", cookie).Body.String(); strings.Contains(page, "<script>alert") || strings.Contains(page, `" onmouseover="`) || !strings.Contains(page, "&lt;script&gt;alert(1)") {
		t.Fatalf("the collection's page: %s", page)
	}
	if answer := b.postAs("/collection/folders/remove", url.Values{"folder": {odd}}, cookie); answer.Code != http.StatusSeeOther || b.collection.Named() {
		t.Fatalf("removed by the name the page drew: %d", answer.Code)
	}
}

// A variable that is set rules: the page says so, in the variable's name,
// and has no form.
func TestWhereAVariableNamesTheFoldersThePageSaysSo(t *testing.T) {
	variable := t.TempDir()
	b, cookie, films := housed(t, variable)
	page := b.get("/collection", cookie).Body.String()
	if !strings.Contains(page, "These folders were named when the server was started (<code>ECRAN_COLLECTION</code>)") {
		t.Fatalf("%s", page)
	}
	for _, not := range []string{"/collection/folders/add", "/collection/folders/remove", "kept, and"} {
		if strings.Contains(page, not) {
			t.Errorf("the page holds %q: %s", not, page)
		}
	}
	for _, answer := range []interface {
		Result() *http.Response
	}{
		b.get(addPage(""), cookie),
		b.get(addPage(b.home), cookie),
		b.postAs("/collection/folders/add", url.Values{"folder": {films}, "password": {password}}, cookie),
		b.postAs("/collection/folders/remove", url.Values{"folder": {variable}}, cookie),
	} {
		if code := answer.Result().StatusCode; code != http.StatusConflict {
			t.Errorf("under the variable: %d", code)
		}
	}
	if page := b.get(addPage(b.home), cookie).Body.String(); strings.Contains(page, ">Films</a>") || !strings.Contains(page, "are not changed here") {
		t.Fatalf("the walk under the variable: %s", page)
	}
	if strings.Contains(b.recordsFile(), `"folders"`) {
		t.Fatal("a folder was kept under the variable")
	}
}

// A folder named here before a variable was set waits, and the page says so.
func TestAFolderNamedBeforeTheVariableWaits(t *testing.T) {
	b, cookie, films := housed(t)
	if answer := b.postAs("/collection/folders/add", url.Values{"folder": {films}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d", answer.Code)
	}
	b.collection.Read()
	b.kept.Close()
	again := startCalled(t, b.dir, "", "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, []string{t.TempDir()}, true, "")
	signedIn := again.post("/sign-in", url.Values{"password": {password}})
	page := again.get("/collection", cookieOf(t, signedIn)).Body.String()
	if !strings.Contains(page, "One folder named here before is kept, and is not read meanwhile") || strings.Contains(page, html.EscapeString(films)) {
		t.Fatalf("%s", page)
	}
}

// Removing a folder narrows the server: a sign-in is enough.
func TestAFolderIsRemovedAtThePage(t *testing.T) {
	b, cookie, films := housed(t)
	if answer := b.postAs("/collection/folders/add", url.Values{"folder": {films}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("%d", answer.Code)
	}
	b.collection.Read()
	if answer := b.postAs("/collection/folders/remove", url.Values{"folder": {films}}, nil); answer.Code != http.StatusForbidden || !b.collection.Named() {
		t.Fatalf("without a sign-in: %d", answer.Code)
	}
	if answer := b.postAs("/collection/folders/remove", url.Values{"folder": {b.home}}, cookie); answer.Code != http.StatusNotFound || title(answer) != "Collection" {
		t.Fatalf("a folder never named: %d %s", answer.Code, answer.Body)
	}
	b.clock.Advance(domain.AskedLife)
	if answer := b.postAs("/collection/folders/remove", url.Values{"folder": {films}}, cookie); answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/collection" {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	if b.collection.Named() || strings.Contains(b.recordsFile(), `"folders"`) {
		t.Fatalf("the folder is still named: %s", b.recordsFile())
	}
}

// A folder that holds nothing is said to hold nothing, and not to have been
// unreadable; that what was found before stands is said only where
// something was.
func TestAnEmptyFolderIsSaidToBeEmpty(t *testing.T) {
	b, cookie, films := housed(t)
	empty := filepath.Join(b.home, "Series")
	for _, folder := range []string{empty, films} {
		if answer := b.postAs("/collection/folders/add", url.Values{"folder": {folder}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
			t.Fatalf("%d %s", answer.Code, answer.Body)
		}
	}
	b.collection.Read()
	page := b.get("/collection", cookie).Body.String()
	if !strings.Contains(page, "the folder holds nothing") || strings.Contains(page, "could not be read") || strings.Contains(page, "what was found before stands") {
		t.Fatalf("an empty folder, just added: %s", page)
	}
	// A folder whose films went all at once, as a drive's do when it is
	// unplugged, keeps them, and the page says that it does.
	away := films + " away"
	// A read that an adding began beside its answer may hold the folder
	// open still, and Windows renames no folder that is open: the renaming
	// is tried until the read has let go.
	renamed := os.Rename(films, away)
	for tries := 0; renamed != nil && tries < 500; tries++ {
		time.Sleep(10 * time.Millisecond)
		renamed = os.Rename(films, away)
	}
	if renamed != nil || os.Mkdir(films, 0o755) != nil {
		t.Fatalf("the folder was not emptied: %v", renamed)
	}
	b.collection.Read()
	if page = b.get("/collection", cookie).Body.String(); !strings.Contains(page, "what was found before stands") || !strings.Contains(page, "<span>1 film, ") {
		t.Fatalf("a folder emptied: %s", page)
	}
	// The form says what is no whole path, a home's sign among it.
	b.clock.Advance(domain.ThrottleLongestWait)
	if answer := b.postAs("/collection/folders/add", url.Values{"folder": {"~/Films"}, "password": {password}}, cookie); answer.Code != http.StatusBadRequest || !strings.Contains(answer.Body.String(), "a ~ for the home folder is not read") {
		t.Fatalf("a path from the home's sign: %d %s", answer.Code, answer.Body)
	}
}
