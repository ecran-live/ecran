package web_test

import (
	json "encoding/json/v2"
	"fmt"
	"io/fs"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What is feared of where a person's films stand, over HTTP: a guest's
// device is told what the home watched; what a device says is kept without
// being held; the owner's pages, the log or an address say what somebody
// watched; a guest has the server write without end.

const (
	oneFilm     = "tt0063350"
	anotherFilm = "tt0025316"
)

// leftAt is a film left at a second of 6,000, so many seconds ago.
func leftAt(imdb string, position float64, ago int64) contract.Place {
	return contract.Place{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: imdb}}, State: "left", Position: position, Duration: 6000, Ago: &ago}
}

func (b *bench) tells(credential, profile string, places ...contract.Place) *http.Response {
	b.t.Helper()
	return b.app(http.MethodPost, "/v1/profiles/"+profile+"/places", contract.PlacesTold{Places: places}, credential).Result()
}

// placesOf is what a device is told of a profile's places since a mark.
func (b *bench) placesOf(credential, profile, mark string) contract.Places {
	b.t.Helper()
	path := "/v1/profiles/" + profile + "/places"
	if mark != "" {
		path += "?since=" + url.QueryEscape(mark)
	}
	answer := b.app(http.MethodGet, path, nil, credential)
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the places: %d %s", answer.Code, answer.Body)
	}
	return read[contract.Places](b.t, answer)
}

// stood is each place as its title, its state and its second.
func stood(places contract.Places) string {
	var all []string
	for _, place := range places.Places {
		all = append(all, fmt.Sprintf("%s %s %g", place.Title.IDs.IMDb, place.State, place.Position))
	}
	return strings.Join(all, ", ")
}

// peopleFiles are the files of what people watched, by their paths below
// the folder they are in, each with what is in it.
func (b *bench) peopleFiles() map[string]string {
	b.t.Helper()
	files := map[string]string{}
	root := filepath.Join(b.dir, "people")
	filepath.WalkDir(root, func(path string, entry fs.DirEntry, err error) error {
		if err == nil && !entry.IsDir() {
			name, _ := filepath.Rel(root, path)
			text, _ := os.ReadFile(path)
			files[filepath.ToSlash(name)] = string(text)
		}
		return nil
	})
	return files
}

func TestThePlacesAreTheContracts(t *testing.T) {
	held[contract.Place](t, "place")
	lists := held[contract.Places](t, "places")
	held[contract.PlacesTold](t, "places-told")
	has := func(answer []byte) bool {
		var value any
		if err := json.Unmarshal(answer, &value); err != nil {
			t.Fatal(err)
		}
		return slices.ContainsFunc(lists, func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}
	a := hosting(t, "media")
	a.keeps(a.credential, profileOf("everyone", "Everyone"))
	path := "/v1/profiles/everyone/places"
	json := map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}

	// Nothing kept yet is a good example as it is written.
	nothing := a.app(http.MethodGet, path, nil, a.credential)
	if nothing.Code != http.StatusOK || strings.TrimSpace(nothing.Body.String()) != `{"places":[],"mark":"0","whole":true}` {
		t.Fatalf("nothing kept yet: %d %s", nothing.Code, nothing.Body)
	}
	// Every good example of what a device tells is taken as it is written.
	for _, name := range examples(t, "places-told", "good") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		if answer := a.do(ask{method: http.MethodPost, path: path, bare: true, body: string(body), headers: json}); answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	// And what a device is then told has the shape of a good example:
	// everything, what changed, and nothing where nothing did.
	all := a.app(http.MethodGet, path, nil, a.credential)
	whole := read[contract.Places](t, all)
	if !whole.Whole || len(whole.Places) == 0 {
		t.Fatalf("everything: %s", all.Body)
	}
	if answer := a.tells(a.credential, "everyone", leftAt(anotherFilm, 30, 0)); answer.StatusCode != http.StatusNoContent {
		t.Fatal(answer.StatusCode)
	}
	changed := a.app(http.MethodGet, path+"?since="+whole.Mark, nil, a.credential)
	if !has(changed.Body.Bytes()) || strings.Contains(changed.Body.String(), "whole") || len(read[contract.Places](t, changed).Places) != 1 {
		t.Errorf("what changed: %s has the shape of no good example", changed.Body)
	}
	still := a.app(http.MethodGet, path+"?since="+read[contract.Places](t, changed).Mark, nil, a.credential)
	if !has(still.Body.Bytes()) || len(read[contract.Places](t, still).Places) != 0 {
		t.Errorf("nothing changed: %s", still.Body)
	}

	// Every bad example is refused, a place that is none among good ones
	// too, and nothing of it is kept.
	before := a.peopleFiles()
	bad := map[string]string{}
	for _, name := range examples(t, "places-told", "bad") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		bad[name] = string(body)
	}
	for _, name := range examples(t, "place", "bad") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		good, _ := os.ReadFile(filepath.Join(contractDir, "examples/place/good/a-film-left.json"))
		bad[name] = `{"places":[` + string(good) + `,` + string(body) + `]}`
	}
	for name, body := range bad {
		if answer := a.do(ask{method: http.MethodPost, path: path, bare: true, body: body, headers: json}); answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if !reflect.DeepEqual(a.peopleFiles(), before) {
		t.Error("places that were refused changed what is kept")
	}
}

// A device is told the places of a profile of whose it is and of no other,
// and what it says and asks is answered in the contract's words.
func TestADevicesPlacesAreThoseOfWhoseItIsAlone(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Ana's"))
	if home, theirs := a.tells(a.credential, "everyone", leftAt(oneFilm, 1000, 0)), a.tells(anas, "everyone", leftAt(anotherFilm, 20, 0)); home.StatusCode != http.StatusNoContent || theirs.StatusCode != http.StatusNoContent {
		t.Fatalf("%d %d", home.StatusCode, theirs.StatusCode)
	}
	if got := stood(a.placesOf(a.credential, "everyone", "")) + " / " + stood(a.placesOf(anas, "everyone", "")); got != oneFilm+" left 1000 / "+anotherFilm+" left 20" {
		t.Fatalf("each their own: %s", got)
	}
	path := "/v1/profiles/everyone/places"
	bearer := map[string]string{"Authorization": "Bearer " + a.credential}
	for name, c := range map[string]struct {
		code int
		word string
		ask  ask
	}{
		"the home's second profile, by a guest's device": {http.StatusNotFound, contract.NotFound,
			ask{method: http.MethodGet, path: "/v1/profiles/second/places", bare: true, headers: map[string]string{"Authorization": "Bearer " + anas}}},
		"a profile nobody made": {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/nobody/places", bare: true, headers: bearer}},
		"told of a profile nobody made": {http.StatusNotFound, contract.NotFound, ask{method: http.MethodPost, path: "/v1/profiles/nobody/places", bare: true,
			body: `{"places":[{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"watched","ago":0}]}`, headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}}},
		"a mark that has not the shape of one": {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: path + "?since=..%2Fx", bare: true, headers: bearer}},
		"a profile's id that is none":          {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: "/v1/profiles/every.one/places", bare: true, headers: bearer}},
		"no credential":                        {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: path, bare: true}},
		"over plain HTTP":                      {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodGet, path: path, bare: true, plain: true, headers: bearer}},
		"told over plain HTTP": {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodPost, path: path, bare: true, plain: true, body: `{"places":[]}`,
			headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}}},
		"what is not JSON": {http.StatusUnsupportedMediaType, contract.Refused, ask{method: http.MethodPost, path: path, bare: true, body: "state=left",
			headers: map[string]string{"Content-Type": "application/x-www-form-urlencoded", "Authorization": "Bearer " + a.credential}}},
		"more than an app's message may be": {http.StatusRequestEntityTooLarge, contract.Refused, ask{method: http.MethodPost, path: path, bare: true,
			body: `{"places":[` + strings.Repeat(" ", 8<<10) + `]}`, headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}}},
	} {
		if answer := a.do(c.ask); answer.Code != c.code || word(t, answer) != c.word {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	// As many as are told at once fit what is read of an app's message.
	twenty := make([]contract.Place, domain.StandingsToldMost)
	for i := range twenty {
		season, number := 9999, 90000+i
		twenty[i] = contract.Place{Title: contract.Title{Kind: "series", IDs: contract.IDs{IMDb: "tt9999999999"}, Season: &season, Episode: &number},
			State: "left", Position: 123456.789, Duration: 172799.999, Ago: leftAt("", 0, int64(domain.StandingAgoMost/time.Second)).Ago}
	}
	if answer := a.tells(a.credential, "second", twenty...); answer.StatusCode != http.StatusNoContent {
		t.Errorf("as many as are told at once, each as long as one may be written: %d", answer.StatusCode)
	}

	// A guest past what a guest may tell is told when to tell again, and
	// the home is not kept waiting by it; asking is not counted.
	for i := range domain.StandingTells - 1 {
		if answer := a.tells(anas, "everyone", leftAt(anotherFilm, float64(i+21), 0)); answer.StatusCode != http.StatusNoContent {
			t.Fatalf("a guest's %d.: %d", i+2, answer.StatusCode)
		}
	}
	busy := a.app(http.MethodPost, path, contract.PlacesTold{Places: []contract.Place{leftAt(anotherFilm, 5000, 0)}}, anas)
	if busy.Code != http.StatusTooManyRequests || word(t, busy) != contract.Busy || busy.Header().Get("Retry-After") == "" {
		t.Errorf("past what a guest may tell: %d %s %q", busy.Code, busy.Body, busy.Header().Get("Retry-After"))
	}
	if got := stood(a.placesOf(anas, "everyone", "")); strings.Contains(got, "5000") {
		t.Errorf("what was told past the count was kept: %s", got)
	}
	if answer := a.tells(a.credential, "everyone", leftAt(oneFilm, 1001, 0)); answer.StatusCode != http.StatusNoContent {
		t.Errorf("the home, while a guest waits: %d", answer.StatusCode)
	}

	// A guest who is taken back takes what was kept of them along, at once.
	if len(a.peopleFiles()) != 3 {
		t.Fatalf("the files: %v", a.peopleFiles())
	}
	if answer := a.postAs("/guests/take-back", url.Values{"id": {id}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if gone := a.app(http.MethodGet, path, nil, anas); gone.Code != http.StatusUnauthorized || word(t, gone) != contract.NotPaired {
		t.Errorf("after the guest was taken back: %d %s", gone.Code, gone.Body)
	}
	left := a.peopleFiles()
	for name := range left {
		if !strings.HasPrefix(name, "home/") {
			t.Errorf("left of a guest who was taken back: %s", name)
		}
	}
	if len(left) != 2 {
		t.Errorf("the home's went with a guest: %v", left)
	}
}

// The owner's pages say how many films and episodes a profile left or
// watched, and never which: no page of theirs, and no line of the log, has
// a title's id; and what is kept of a profile goes with it.
func TestTheOwnersPagesSayHowManyAndNeverWhich(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Their own"))
	gone := int64(0)
	a.tells(a.credential, "everyone", leftAt(oneFilm, 1000, 0), leftAt(anotherFilm, 20, 0),
		contract.Place{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0000001"}}, State: "forgotten", Ago: &gone})
	a.tells(anas, "everyone", leftAt(oneFilm, 300, 0))
	page := a.get("/people", a.cookie).Body.String()
	for _, said := range []string{"2 films and episodes left or watched", "1 film or episode left or watched", "and never which"} {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q: %s", said, page)
		}
	}
	// Maria left nothing, and nothing is said of it.
	if maria := page[strings.Index(page, "Maria"):]; strings.Index(maria, "left or watched") < strings.Index(maria, "Forget") {
		t.Errorf("a profile with no place is said to have some: %s", page)
	}
	for _, path := range []string{"/", "/people", "/devices", "/guests", "/guests/" + id, "/server", "/plugins", "/collection"} {
		text := a.get(path, a.cookie).Body.String()
		for _, title := range []string{oneFilm, anotherFilm, "tt0000001"} {
			if strings.Contains(text, title) {
				t.Errorf("%s names %s", path, title)
			}
		}
	}
	if log := a.logText(); strings.Contains(log, oneFilm) || strings.Contains(log, anotherFilm) || strings.Contains(log, "/places") {
		t.Errorf("the log says what somebody watched: %s", log)
	}
	// Forgetting a profile takes its places.
	if answer := a.postAs("/people/forget", url.Values{"guest": {id}, "id": {"everyone"}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if answer := a.app(http.MethodDelete, "/v1/profiles/everyone", nil, a.credential); answer.Code != http.StatusNoContent {
		t.Fatal(answer.Code)
	}
	if left := a.peopleFiles(); len(left) != 0 {
		t.Errorf("left of profiles that went: %v", left)
	}
	if after := a.get("/people", a.cookie).Body.String(); strings.Contains(after, "episode left or watched") || strings.Contains(after, "episodes left or watched") {
		t.Errorf("the page after: %s", after)
	}
}
