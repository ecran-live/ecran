package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/url"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
	"ecran.live/server/internal/web"
)

// What is feared of the catalogue, over HTTP: somebody without a credential
// has the server ask its source; the key is read off the owner's page, an
// answer or the log; a page says which titles a home looked at; a device is
// handed a word of the source's, or bytes that are no picture; a key is
// given by whoever has the browser and not the password.

const (
	catalogueKey = "a-made-up-catalogue-key-0123456789"
	stagedFilm   = "tt0063350"
	stagedSeries = "tt0046642"
)

// keyed is a server whose owner gave the catalogue a key at the page, and a
// paired device's credential.
func keyed(t *testing.T) (*bench, *http.Cookie, string) {
	t.Helper()
	b, cookie := owned(t)
	if answer := b.postAs("/catalogue/key", url.Values{"key": {catalogueKey}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("giving the key: %d %s", answer.Code, answer.Body)
	}
	return b, cookie, b.paired(cookie, code, "The television").Credential
}

func TestTheCataloguesWordsAreTheContracts(t *testing.T) {
	shapes := held[contract.CatalogueTitle](t, "title")
	b, _, credential := keyed(t)
	for _, path := range []string{"/v1/titles/" + stagedFilm + "?kind=movie", "/v1/titles/" + stagedSeries + "?kind=series&language=ro"} {
		answer := b.app(http.MethodGet, path, nil, credential)
		if answer.Code != http.StatusOK {
			t.Fatalf("%s: %d %s", path, answer.Code, answer.Body)
		}
		read[contract.CatalogueTitle](t, answer)
		var value any
		if err := json.Unmarshal(answer.Body.Bytes(), &value); err != nil {
			t.Fatal(err)
		}
		if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) }) {
			t.Errorf("%s: %s has the shape of no good example", path, answer.Body)
		}
		// Nothing of an answer says where the catalogue comes from, or is a
		// word of the source's own.
		for _, word := range []string{"TMDB", "tmdb", "standin/", "poster/", "http"} {
			if strings.Contains(answer.Body.String(), word) {
				t.Errorf("%s says %q: %s", path, word, answer.Body)
			}
		}
	}
	series := read[contract.CatalogueTitle](t, b.app(http.MethodGet, "/v1/titles/"+stagedSeries+"?kind=series&language=ro", nil, credential))
	if !strings.HasPrefix(series.Words, "Cuvinte") || len(series.Seasons) != 2 || !series.Seasons[0].Episodes[0].Picture || series.Rating == nil || *series.Rating != 7.6 {
		t.Fatalf("the series: %+v", series)
	}
}

func TestTheCatalogueIsAPairedDevicesToAsk(t *testing.T) {
	b, _, credential := keyed(t)
	asked := len(b.source.Asked())
	for name, c := range map[string]struct {
		path, credential string
		plain            bool
		status           int
		word             string
	}{
		"no credential":            {path: "/v1/titles/" + stagedFilm + "?kind=movie", status: 401, word: contract.NotPaired},
		"a credential of nobody's": {path: "/v1/pictures/" + stagedFilm + "/poster", credential: "nobody.at-all", status: 401, word: contract.NotPaired},
		"over plain HTTP":          {path: "/v1/pictures/" + stagedFilm + "/poster", credential: credential, plain: true, status: 403, word: contract.NotEncrypted},
		"no kind":                  {path: "/v1/titles/" + stagedFilm, credential: credential, status: 400, word: contract.Refused},
		"a kind not known":         {path: "/v1/titles/" + stagedFilm + "?kind=channel", credential: credential, status: 400, word: contract.Refused},
		"a language not one":       {path: "/v1/titles/" + stagedFilm + "?kind=movie&language=ro-RO", credential: credential, status: 400, word: contract.Refused},
		"a picture not of three":   {path: "/v1/pictures/" + stagedFilm + "/backdrop", credential: credential, status: 400, word: contract.Refused},
		"an episode numbered 0":    {path: "/v1/pictures/" + stagedSeries + "/1/0", credential: credential, status: 400, word: contract.Refused},
		"a season that is a word":  {path: "/v1/pictures/" + stagedSeries + "/one/1", credential: credential, status: 400, word: contract.Refused},
	} {
		a := ask{method: http.MethodGet, path: c.path, bare: true, plain: c.plain, headers: map[string]string{}}
		if c.credential != "" {
			a.headers["Authorization"] = "Bearer " + c.credential
		}
		answer := b.do(a)
		if answer.Code != c.status || read[contract.Failure](t, answer).Error.Word != c.word {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if got := len(b.source.Asked()); got != asked {
		t.Fatalf("the source was asked %d times by what was refused: %v", got-asked, b.source.Asked()[asked:])
	}
	// A film asked for as a series is none, and so is an episode there is
	// none of.
	for _, path := range []string{"/v1/titles/" + stagedFilm + "?kind=series", "/v1/pictures/" + stagedSeries + "/7/7"} {
		if answer := b.app(http.MethodGet, path, nil, credential); answer.Code != http.StatusNotFound || read[contract.Failure](t, answer).Error.Word != contract.NotFound {
			t.Errorf("%s: %d %s", path, answer.Code, answer.Body)
		}
	}
}

func TestAPictureIsBytesTheServerNames(t *testing.T) {
	b, _, credential := keyed(t)
	for _, path := range []string{"/v1/pictures/" + stagedFilm + "/poster", "/v1/pictures/" + stagedFilm + "/wide", "/v1/pictures/" + stagedFilm + "/logo?language=ro", "/v1/pictures/" + stagedSeries + "/1/2"} {
		answer := b.app(http.MethodGet, path, nil, credential)
		if answer.Code != http.StatusOK || answer.Header().Get("Content-Type") != "image/png" || !strings.HasPrefix(answer.Body.String(), "\x89PNG") {
			t.Fatalf("%s: %d %s", path, answer.Code, answer.Header().Get("Content-Type"))
		}
		// The policy every answer carries holds for a picture too: its type
		// is taken as it is said.
		if answer.Header().Get("X-Content-Type-Options") != "nosniff" {
			t.Errorf("%s: a browser may guess what it is", path)
		}
	}
	// A source that fails: the device is told that, with when to ask again,
	// and nothing of why.
	b.source.Failing(domain.ErrCatalogueKeyRefused)
	answer := b.app(http.MethodGet, "/v1/pictures/tt0017136/poster", nil, credential)
	if answer.Code != http.StatusServiceUnavailable || answer.Header().Get("Retry-After") == "" || read[contract.Failure](t, answer).Error.Word != contract.Unavailable {
		t.Fatalf("a failing source: %d %s", answer.Code, answer.Body)
	}
}

func TestAServerWithoutAKeySaysItHasNoCatalogue(t *testing.T) {
	b, cookie := owned(t)
	credential := b.paired(cookie, code, "The television").Credential
	for _, path := range []string{"/v1/titles/" + stagedFilm + "?kind=movie", "/v1/pictures/" + stagedFilm + "/poster"} {
		if answer := b.app(http.MethodGet, path, nil, credential); answer.Code != http.StatusNotFound || read[contract.Failure](t, answer).Error.Word != contract.NoCatalogue {
			t.Errorf("%s: %d %s", path, answer.Code, answer.Body)
		}
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("the source was asked without a key: %v", asked)
	}
	// The way to the page carries a number: a thing that asks for its owner.
	if page := b.get("/catalogue", cookie).Body.String(); !strings.Contains(page, "No key yet") || !strings.Contains(page, `Catalogue<span class="asks">1`) {
		t.Fatalf("the page without a key:\n%s", page)
	}
}

func TestTheKeyIsGivenOnThePasswordAndIsDrawnNowhere(t *testing.T) {
	b, cookie := owned(t)
	for name, form := range map[string]url.Values{
		"no password":      {"key": {catalogueKey}},
		"a wrong password": {"key": {catalogueKey}, "password": {"not the password at all"}},
	} {
		answer := b.postAs("/catalogue/key", form, cookie)
		if answer.Code != http.StatusForbidden || strings.Contains(answer.Body.String(), catalogueKey) {
			t.Errorf("%s: %d, the key drawn back: %v", name, answer.Code, strings.Contains(answer.Body.String(), catalogueKey))
		}
		b.clock.Advance(domain.CatalogueAgain)
	}
	if _, _, has := b.kept.CatalogueKey(); has {
		t.Fatal("a key was kept without the password")
	}
	// Without a sign-in the form is nobody's.
	if answer := b.post("/catalogue/key", url.Values{"key": {catalogueKey}, "password": {password}}); answer.Code == http.StatusSeeOther {
		t.Fatalf("a key given by nobody: %d", answer.Code)
	}
	// A key the source refuses comes back as a sentence, and is not kept.
	refused := b.postAs("/catalogue/key", url.Values{"key": {standin.CatalogueKeyRefused}, "password": {password}}, cookie)
	if refused.Code != http.StatusBadRequest || !strings.Contains(refused.Body.String(), "does not take the key") || strings.Contains(refused.Body.String(), standin.CatalogueKeyRefused) {
		t.Fatalf("a refused key: %d", refused.Code)
	}
	if answer := b.postAs("/catalogue/key", url.Values{"key": {catalogueKey}, "password": {password}}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("the key, on the password: %d %s", answer.Code, answer.Body)
	}
	credential := b.paired(cookie, code, "The television").Credential
	for _, path := range []string{"/v1/titles/" + stagedFilm + "?kind=movie", "/v1/pictures/" + stagedFilm + "/poster"} {
		if answer := b.app(http.MethodGet, path, nil, credential); answer.Code != http.StatusOK {
			t.Fatalf("%s: %d", path, answer.Code)
		}
	}
	// Every page of the owner's, and the log: the key is on none, and the
	// catalogue's page says how many and never which.
	for _, route := range b.server.Routes() {
		if route.Method != http.MethodGet || strings.Contains(route.Path, "{") || strings.HasPrefix(route.Path, "/v1/") {
			continue
		}
		if page := b.get(route.Path, cookie).Body.String(); strings.Contains(page, catalogueKey) {
			t.Errorf("%s draws the key", route.Path)
		}
	}
	page := b.get("/catalogue", cookie).Body.String()
	for _, said := range []string{"1 title<", "1 picture<", "TMDB answers", "90 days"} {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q", said)
		}
	}
	for _, never := range []string{stagedFilm, "Night of the Living Dead"} {
		if strings.Contains(page, never) {
			t.Errorf("the page says which: %q", never)
		}
	}
	if strings.Contains(b.logText(), catalogueKey) {
		t.Fatal("the log has the key")
	}
}

func TestTakingTheKeyOutAndThrowingTheCopyAwayTakeASignIn(t *testing.T) {
	b, cookie, credential := keyed(t)
	if answer := b.app(http.MethodGet, "/v1/pictures/"+stagedFilm+"/poster", nil, credential); answer.Code != http.StatusOK {
		t.Fatal(answer.Code)
	}
	for _, path := range []string{"/catalogue/throw-away", "/catalogue/key/take-out"} {
		if answer := b.post(path, url.Values{}); answer.Code == http.StatusSeeOther {
			t.Fatalf("%s by nobody: %d", path, answer.Code)
		}
	}
	if size := b.kept.Catalogue().Size(); size.Pictures != 1 {
		t.Fatalf("kept: %+v", size)
	}
	if answer := b.postAs("/catalogue/throw-away", url.Values{}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("throwing the copy away: %d", answer.Code)
	}
	if page := b.get("/catalogue", cookie).Body.String(); !strings.Contains(page, "0 titles<") || !strings.Contains(page, "0 pictures<") {
		t.Fatal("the copy was thrown away and the page still counts it")
	}
	if answer := b.postAs("/catalogue/key/take-out", url.Values{}, cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking the key out: %d", answer.Code)
	}
	if _, _, has := b.kept.CatalogueKey(); has {
		t.Fatal("the key is still kept")
	}
	if answer := b.app(http.MethodGet, "/v1/pictures/"+stagedFilm+"/poster", nil, credential); answer.Code != http.StatusNotFound {
		t.Fatalf("a picture after the key went: %d", answer.Code)
	}
}

func TestACatalogueSwitchedOffHasNoFormAndSaysSo(t *testing.T) {
	b := startCatalogued(t, t.TempDir(), "", "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, nil, true, "Ecran upstairs", false)
	claim := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}})
	if claim.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d %s", claim.Code, claim.Body)
	}
	cookie := cookieOf(t, claim)
	page := b.get("/catalogue", cookie).Body.String()
	if !strings.Contains(page, "ECRAN_CATALOGUE") || strings.Contains(page, `action="/catalogue/key"`) || strings.Contains(page, `class="asks"`) {
		t.Fatalf("the page of a catalogue that is off:\n%s", page)
	}
	if answer := b.postAs("/catalogue/key", url.Values{"key": {catalogueKey}, "password": {password}}, cookie); answer.Code != http.StatusConflict {
		t.Fatalf("a key given all the same: %d", answer.Code)
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("a catalogue that is off asked its source: %v", asked)
	}
}
