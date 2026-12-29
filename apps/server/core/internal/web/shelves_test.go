package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What is feared of the shelves and of a search, over HTTP: somebody
// without a credential has the server ask its source, or send it words; a
// device is handed a word of the source's; what somebody typed is in an
// address, in a file, on a page of the owner's or in the log.

const typedOnce = "living dead"

// typedOfNothing is what no title is called, so that it stands nowhere for
// a title's sake.
const typedOfNothing = "zyxwv called by no title"

// shaped holds an answer to the shapes of a kind's good examples.
func shaped[T any](t *testing.T, b *bench, shapes []any, method, path string, message any, credential string) T {
	t.Helper()
	answer := b.app(method, path, message, credential)
	if answer.Code != http.StatusOK {
		t.Fatalf("%s: %d %s", path, answer.Code, answer.Body)
	}
	typed := read[T](t, answer)
	var value any
	if err := json.Unmarshal(answer.Body.Bytes(), &value); err != nil {
		t.Fatal(err)
	}
	if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) }) {
		t.Errorf("%s: %s has the shape of no good example", path, answer.Body)
	}
	// Nothing of an answer says where the catalogue comes from, or is a word
	// of the source's own.
	for _, word := range []string{"TMDB", "tmdb", "standin/", "poster/", "wide/", "http"} {
		if strings.Contains(answer.Body.String(), word) {
			t.Errorf("%s says %q: %s", path, word, answer.Body)
		}
	}
	return typed
}

func TestTheShelvesAndASearchAreTheContracts(t *testing.T) {
	shelves, shelf, found := held[contract.Shelves](t, "shelves"), held[contract.Shelf](t, "shelf"), held[contract.Search](t, "search")
	held[contract.SearchAsk](t, "search-ask")
	b, _, credential := keyed(t)
	asked := len(b.source.Asked())
	for _, page := range domain.CataloguePages() {
		named := shaped[contract.Shelves](t, b, shelves, http.MethodGet, "/v1/shelves?page="+page, nil, credential)
		want, _ := domain.CataloguePage(page, b.clock.Now().Year())
		if len(named.Shelves) != len(want) {
			t.Fatalf("%s: %d shelves", page, len(named.Shelves))
		}
		for i, one := range named.Shelves {
			if one.ID != want[i].ID || one.Kind != string(want[i].Kind) || one.Order != string(want[i].Order) || one.Genre != want[i].Genre || one.Anime != want[i].Anime || one.Year != want[i].Year {
				t.Errorf("%s: %+v, and not %+v", page, one, want[i])
			}
		}
	}
	if got := b.source.Asked()[asked:]; len(got) != 0 {
		t.Fatalf("the source was asked which shelves there are: %v", got)
	}
	films := shaped[contract.Shelf](t, b, shelf, http.MethodGet, "/v1/shelves/movies-popular", nil, credential)
	if films.ID != "movies-popular" || len(films.Titles) != 8 || films.Titles[0].Kind != "movie" || films.Titles[0].Rating == nil || *films.Titles[0].Rating != 7.6 ||
		!slices.Equal(films.Titles[0].Pictures, []string{"poster", "wide"}) || films.Titles[7].Rating != nil {
		t.Fatalf("the films' shelf: %+v", films)
	}
	series := shaped[contract.Shelf](t, b, shelf, http.MethodGet, "/v1/shelves/series-trending?language=ro", nil, credential)
	if len(series.Titles) == 0 || series.Titles[0].IDs.IMDb != stagedSeries || !strings.HasPrefix(series.Titles[0].Words, "Cuvinte") {
		t.Fatalf("the series' shelf: %+v", series)
	}
	// A title of a shelf is one whose page and pictures can be asked for.
	for _, path := range []string{"/v1/titles/" + films.Titles[0].IDs.IMDb + "?kind=movie", "/v1/pictures/" + films.Titles[0].IDs.IMDb + "/poster"} {
		if answer := b.app(http.MethodGet, path, nil, credential); answer.Code != http.StatusOK {
			t.Errorf("%s: %d %s", path, answer.Code, answer.Body)
		}
	}
	both := shaped[contract.Search](t, b, found, http.MethodPost, "/v1/search", contract.SearchAsk{Words: typedOnce}, credential)
	if len(both.Movies) != 1 || both.Movies[0].IDs.IMDb != stagedFilm || len(both.Series) != 0 {
		t.Fatalf("what was found: %+v", both)
	}
	sherlock := shaped[contract.Search](t, b, found, http.MethodPost, "/v1/search", contract.SearchAsk{Words: "SHERL", Language: "ro"}, credential)
	if len(sherlock.Series) != 1 || sherlock.Series[0].IDs.IMDb != stagedSeries || len(sherlock.Movies) != 0 {
		t.Fatalf("a series found: %+v", sherlock)
	}
	nothing := shaped[contract.Search](t, b, found, http.MethodPost, "/v1/search", contract.SearchAsk{Words: "what no title is called"}, credential)
	if len(nothing.Series) != 0 || len(nothing.Movies) != 0 {
		t.Fatalf("nothing found: %+v", nothing)
	}
}

func TestTheShelvesAndASearchAreAPairedDevicesToAsk(t *testing.T) {
	b, _, credential := keyed(t)
	asked := len(b.source.Asked())
	search := `{"words":"` + typedOnce + `"}`
	for name, c := range map[string]struct {
		method, path, credential, body, kind string
		plain                                bool
		status                               int
		word                                 string
	}{
		"the shelves, no credential":   {method: http.MethodGet, path: "/v1/shelves?page=home", status: 401, word: contract.NotPaired},
		"a shelf, nobody's credential": {method: http.MethodGet, path: "/v1/shelves/movies-popular", credential: "nobody.at-all", status: 401, word: contract.NotPaired},
		"a search, no credential":      {method: http.MethodPost, path: "/v1/search", body: search, status: 401, word: contract.NotPaired},
		"a search over plain HTTP":     {method: http.MethodPost, path: "/v1/search", body: search, credential: credential, plain: true, status: 403, word: contract.NotEncrypted},
		"a shelf over plain HTTP":      {method: http.MethodGet, path: "/v1/shelves/movies-popular", credential: credential, plain: true, status: 403, word: contract.NotEncrypted},
		"no page":                      {method: http.MethodGet, path: "/v1/shelves", credential: credential, status: 404, word: contract.NotFound},
		"a page that is none":          {method: http.MethodGet, path: "/v1/shelves?page=search", credential: credential, status: 404, word: contract.NotFound},
		"a shelf that is none":         {method: http.MethodGet, path: "/v1/shelves/movies-genre-western", credential: credential, status: 404, word: contract.NotFound},
		"a shelf in no language":       {method: http.MethodGet, path: "/v1/shelves/movies-popular?language=en-US", credential: credential, status: 400, word: contract.Refused},
		"a search of one letter":       {method: http.MethodPost, path: "/v1/search", body: `{"words":"s"}`, credential: credential, status: 400, word: contract.Refused},
		"a search of two lines":        {method: http.MethodPost, path: "/v1/search", body: `{"words":"two\nlines"}`, credential: credential, status: 400, word: contract.Refused},
		"a search too long":            {method: http.MethodPost, path: "/v1/search", body: `{"words":"` + strings.Repeat("s", 101) + `"}`, credential: credential, status: 400, word: contract.Refused},
		"a search in no language":      {method: http.MethodPost, path: "/v1/search", body: `{"words":"sherl","language":"EN"}`, credential: credential, status: 400, word: contract.Refused},
		"a search that is no JSON":     {method: http.MethodPost, path: "/v1/search", body: `words=` + typedOnce, credential: credential, status: 400, word: contract.Refused},
		"a search sent as a form":      {method: http.MethodPost, path: "/v1/search", body: search, kind: "application/x-www-form-urlencoded", credential: credential, status: 415, word: contract.Refused},
	} {
		a := ask{method: c.method, path: c.path, bare: true, plain: c.plain, body: c.body, headers: map[string]string{}}
		if c.body != "" {
			a.headers["Content-Type"] = "application/json"
			if c.kind != "" {
				a.headers["Content-Type"] = c.kind
			}
		}
		if c.credential != "" {
			a.headers["Authorization"] = "Bearer " + c.credential
		}
		answer := b.do(a)
		if answer.Code != c.status || read[contract.Failure](t, answer).Error.Word != c.word {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if got := b.source.Asked()[asked:]; len(got) != 0 {
		t.Fatalf("the source was asked by what was refused: %v", got)
	}
	// A search is asked for in a body: the words in an address are read by
	// nobody, and nothing is found for them.
	if answer := b.app(http.MethodGet, "/v1/search?words=sherl", nil, credential); answer.Code == http.StatusOK {
		t.Fatalf("a search in an address was answered: %s", answer.Body)
	}
	// A source that fails: the device is told that, with when to ask again,
	// and nothing of why.
	b.source.Failing(domain.ErrCatalogueKeyRefused)
	for _, c := range []struct {
		method, path string
		message      any
	}{{http.MethodGet, "/v1/shelves/series-popular", nil}, {http.MethodPost, "/v1/search", contract.SearchAsk{Words: typedOnce}}} {
		answer := b.app(c.method, c.path, c.message, credential)
		if answer.Code != http.StatusServiceUnavailable || answer.Header().Get("Retry-After") == "" || read[contract.Failure](t, answer).Error.Word != contract.Unavailable {
			t.Errorf("%s with a failing source: %d %s", c.path, answer.Code, answer.Body)
		}
	}
}

func TestAServerWithoutAKeyHasNoShelvesAndNoSearch(t *testing.T) {
	b, cookie := owned(t)
	credential := b.paired(cookie, code, "The television").Credential
	for _, c := range []struct {
		method, path string
		message      any
	}{{http.MethodGet, "/v1/shelves?page=home", nil}, {http.MethodGet, "/v1/shelves/movies-popular", nil}, {http.MethodPost, "/v1/search", contract.SearchAsk{Words: typedOnce}}} {
		if answer := b.app(c.method, c.path, c.message, credential); answer.Code != http.StatusNotFound || read[contract.Failure](t, answer).Error.Word != contract.NoCatalogue {
			t.Errorf("%s: %d %s", c.path, answer.Code, answer.Body)
		}
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("the source was asked without a key: %v", asked)
	}
}

// What somebody typed is sent to the source and is held in memory: it is in
// no file of the records' folder, on no page of the owner's and in no line
// of the log, and the owner's page says so.
func TestWhatWasTypedIsWrittenNowhere(t *testing.T) {
	b, cookie, credential := keyed(t)
	for range 3 {
		if answer := b.app(http.MethodPost, "/v1/search", contract.SearchAsk{Words: typedOfNothing}, credential); answer.Code != http.StatusOK {
			t.Fatalf("a search: %d %s", answer.Code, answer.Body)
		}
	}
	// The source was sent the words, once for each kind.
	sent := 0
	for _, ask := range b.source.Asked() {
		if strings.HasPrefix(ask, "search ") && strings.HasSuffix(ask, typedOfNothing) {
			sent++
		}
	}
	if sent != 2 {
		t.Fatalf("the words were sent %d times: %v", sent, b.source.Asked())
	}
	if answer := b.app(http.MethodGet, "/v1/shelves/movies-popular", nil, credential); answer.Code != http.StatusOK {
		t.Fatal(answer.Body)
	}
	err := filepath.WalkDir(b.dir, func(path string, entry os.DirEntry, err error) error {
		// The records' lock is held by the server, and holds nothing: where a
		// system lets nobody else open it, it is not read.
		if err != nil || entry.IsDir() || entry.Name() == "lock" {
			return err
		}
		data, err := os.ReadFile(path)
		if err != nil {
			return err
		}
		if strings.Contains(strings.ToLower(string(data)), typedOfNothing) {
			t.Errorf("%s has what was typed", path)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(strings.ToLower(b.logText()), typedOfNothing) {
		t.Errorf("the log has what was typed:\n%s", b.logText())
	}
	for _, path := range []string{"/", "/catalogue", "/devices", "/people"} {
		if page := strings.ToLower(b.get(path, cookie).Body.String()); strings.Contains(page, typedOfNothing) {
			t.Errorf("%s has what was typed", path)
		}
	}
	// The page says what is sent, and how many shelves are kept: never which.
	page := b.get("/catalogue", cookie).Body.String()
	for _, said := range []string{"What somebody types into an app's search is sent to TMDB", "<strong>1 shelf</strong>", "held in the server's memory for an hour, and written nowhere"} {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q", said)
		}
	}
	if strings.Contains(page, "movies-popular") || strings.Contains(page, "Night of the Living Dead") {
		t.Errorf("the page says which shelf, or which title")
	}
}
