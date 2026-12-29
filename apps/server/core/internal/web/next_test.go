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
)

// What is feared of what a press does, over HTTP: somebody without a
// credential is told what a profile watches; an answer is none of the
// contract's, or says where the catalogue comes from; a title somebody
// watches is in an address, on a page of the owner's or in the log; a
// server with no catalogue guesses.

const (
	seriesToGoOnWith = "tt0000022"
	seriesFinished   = "tt0000032"
	seriesLeft       = "tt0000042"
	// seriesSpecial is left in a special, which the catalogue does not list.
	seriesSpecial = "tt0000052"
)

func episodeAt(imdb string, season, episode int, state string, ago int64) contract.Place {
	place := contract.Place{Title: contract.Title{Kind: "series", IDs: contract.IDs{IMDb: imdb}, Season: &season, Episode: &episode}, State: state, Ago: &ago}
	if state == "left" {
		place.Position, place.Duration = 600, 1500
	}
	return place
}

// watching is a server with a catalogue and a device whose first profile
// left a film, finished another, and has three series: one to go on with,
// one finished, one left in an episode.
func watching(t *testing.T) (*bench, *http.Cookie, string) {
	t.Helper()
	b, cookie, credential := keyed(t)
	if answer := b.keeps(credential, profileOf("everyone", "Everyone")); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("the profile: %d", answer.StatusCode)
	}
	finished := leftAt(anotherFilm, 0, 120)
	finished.State, finished.Duration = "watched", 0
	if answer := b.tells(credential, "everyone", leftAt(stagedFilm, 100, 60), finished, episodeAt(seriesToGoOnWith, 1, 1, "watched", 300),
		episodeAt(seriesFinished, 2, 3, "watched", 600), episodeAt(seriesLeft, 2, 2, "left", 900), episodeAt(seriesSpecial, 0, 1, "left", 1200)); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("the places: %d", answer.StatusCode)
	}
	return b, cookie, credential
}

// eachShaped holds every member of an answer's one list to the shapes of a
// kind's good examples, each as if it were the list's first: an example's
// shape is that of its first line.
func eachShaped(t *testing.T, shapes []any, list string, body []byte) {
	t.Helper()
	var answer map[string][]any
	if err := json.Unmarshal(body, &answer); err != nil {
		t.Fatalf("%s: %v", body, err)
	}
	for _, one := range answer[list] {
		if alone := shape(map[string]any{list: []any{one}}); !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, alone) }) {
			t.Errorf("%v has the shape of no good example", one)
		}
	}
}

func TestWhatAPressDoesIsTheContracts(t *testing.T) {
	lines, plays, finished := held[contract.Continuing](t, "continuing"), held[contract.Next](t, "next"), held[contract.Watched](t, "watched")
	held[contract.NextAsk](t, "next-ask")
	b, cookie, credential := watching(t)

	going := b.app(http.MethodGet, "/v1/profiles/everyone/continuing?language=ro", nil, credential)
	row := shaped[contract.Continuing](t, b, lines, http.MethodGet, "/v1/profiles/everyone/continuing?language=ro", nil, credential)
	eachShaped(t, lines, "lines", going.Body.Bytes())
	if len(row.Lines) != 4 {
		t.Fatalf("to go on with: %s", going.Body)
	}
	film, next, left, special := row.Lines[0], row.Lines[1], row.Lines[2], row.Lines[3]
	if film.Title.IDs.IMDb != stagedFilm || film.Why != "left" || film.Position != 100 || film.Duration != 6000 || film.Name != "Night of the Living Dead" || film.Year != 1968 ||
		!slices.Equal(film.Pictures, []string{"poster", "wide", "logo"}) || film.Picture || film.Title.Season != nil {
		t.Errorf("the film that was left: %+v", film)
	}
	if next.Title.IDs.IMDb != seriesToGoOnWith || next.Why != "next" || *next.Title.Season != 1 || *next.Title.Episode != 2 || !next.Picture || next.Position != 0 || next.Duration != 0 {
		t.Errorf("the episode after one that was finished: %+v", next)
	}
	if left.Title.IDs.IMDb != seriesLeft || left.Why != "left" || *left.Title.Season != 2 || *left.Title.Episode != 2 || !left.Picture || left.Position != 600 || left.Duration != 1500 {
		t.Errorf("the episode that was left: %+v", left)
	}
	// An episode the catalogue does not list still goes on, with no picture
	// of its own.
	if special.Title.IDs.IMDb != seriesSpecial || special.Why != "left" || *special.Title.Season != 0 || *special.Title.Episode != 1 || special.Picture || special.Name == "" {
		t.Errorf("the special that was left: %+v", special)
	}

	watched := b.app(http.MethodGet, "/v1/profiles/everyone/watched", nil, credential)
	seen := shaped[contract.Watched](t, b, finished, http.MethodGet, "/v1/profiles/everyone/watched", nil, credential)
	eachShaped(t, finished, "titles", watched.Body.Bytes())
	if len(seen.Titles) != 2 || seen.Titles[0].IDs.IMDb != anotherFilm || seen.Titles[0].Kind != "movie" || seen.Titles[1].IDs.IMDb != seriesFinished || seen.Titles[1].Kind != "series" ||
		seen.Titles[1].Name == "" || len(seen.Titles[1].Pictures) != 3 {
		t.Fatalf("watched: %s", watched.Body)
	}

	path := "/v1/profiles/everyone/next"
	headers := map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + credential}
	// Every good example of what a device asks is answered, in the shape of
	// a good example; every bad one is refused.
	for _, name := range examples(t, "next-ask", "good") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		answer := b.do(ask{method: http.MethodPost, path: path, bare: true, body: string(body), headers: headers})
		if answer.Code != http.StatusOK {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
			continue
		}
		read[contract.Next](t, answer)
		var value any
		json.Unmarshal(answer.Body.Bytes(), &value)
		if !slices.ContainsFunc(plays, func(s any) bool { return reflect.DeepEqual(s, shape(value)) }) {
			t.Errorf("%s: %s has the shape of no good example", name, answer.Body)
		}
	}
	for _, name := range examples(t, "next-ask", "bad") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		if answer := b.do(ask{method: http.MethodPost, path: path, bare: true, body: string(body), headers: headers}); answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	for said, want := range map[string]string{
		`{"title":{"kind":"movie","ids":{"imdb":"` + stagedFilm + `"}}}`:                                         `{"why":"left","position":100,"duration":6000}`,
		`{"title":{"kind":"movie","ids":{"imdb":"` + anotherFilm + `"}}}`:                                        `{"why":"again"}`,
		`{"title":{"kind":"movie","ids":{"imdb":"tt0017136"}}}`:                                                  `{"why":"first"}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + seriesToGoOnWith + `"}}}`:                                  `{"why":"next","season":1,"episode":2}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + seriesFinished + `"}},"language":"ro"}`:                    `{"why":"again","season":1,"episode":1}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + seriesLeft + `"}}}`:                                        `{"why":"left","season":2,"episode":2,"position":600,"duration":1500}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + seriesSpecial + `"}}}`:                                     `{"why":"first","season":1,"episode":1}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + stagedSeries + `"}}}`:                                      `{"why":"first","season":1,"episode":1}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + stagedSeries + `"}},"after":{"season":1,"episode":3}}`:     `{"why":"next","season":2,"episode":1}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + stagedSeries + `"}},"after":{"season":2,"episode":3}}`:     `{}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + stagedSeries + `"}},"after":{"season":0,"episode":1}}`:     `{}`,
		`{"title":{"kind":"series","ids":{"imdb":"` + seriesToGoOnWith + `"}},"after":{"season":9,"episode":9}}`: `{}`,
	} {
		answer := b.do(ask{method: http.MethodPost, path: path, bare: true, body: said, headers: headers})
		if answer.Code != http.StatusOK || strings.TrimSpace(answer.Body.String()) != want {
			t.Errorf("%s: %d %s, and not %s", said, answer.Code, answer.Body, want)
		}
	}
	// A film asked of as a series is no title of the catalogue's.
	if answer := b.do(ask{method: http.MethodPost, path: path, bare: true, body: `{"title":{"kind":"series","ids":{"imdb":"` + stagedFilm + `"}}}`, headers: headers}); answer.Code != http.StatusNotFound || word(t, answer) != contract.NotFound {
		t.Errorf("a film asked of as a series: %d %s", answer.Code, answer.Body)
	}

	// No page of the owner's and no line of the log has a title's id, and
	// asking kept nothing more.
	for _, page := range []string{"/", "/people", "/catalogue", "/devices"} {
		text := b.get(page, cookie).Body.String()
		for _, id := range []string{stagedFilm, anotherFilm, seriesToGoOnWith, seriesFinished, seriesLeft, seriesSpecial} {
			if strings.Contains(text, id) || strings.Contains(b.logText(), id) {
				t.Errorf("%s or the log says %s", page, id)
			}
		}
	}
	for name := range b.peopleFiles() {
		if !strings.HasSuffix(name, ".places.json") {
			t.Errorf("asking what a press does kept %s", name)
		}
	}
}

func TestWhatAPressDoesIsAPairedDevicesToAskOfAProfileOfItsOwn(t *testing.T) {
	b, _, credential := watching(t)
	asked := len(b.source.Asked())
	bearer := map[string]string{"Authorization": "Bearer " + credential}
	told := map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + credential}
	film := `{"title":{"kind":"movie","ids":{"imdb":"` + stagedFilm + `"}}}`
	for name, c := range map[string]struct {
		code int
		word string
		ask  ask
	}{
		"to go on with, no credential":           {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: "/v1/profiles/everyone/continuing", bare: true}},
		"watched, no credential":                 {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: "/v1/profiles/everyone/watched", bare: true}},
		"what plays next, no credential":         {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodPost, path: "/v1/profiles/everyone/next", bare: true, body: film, headers: map[string]string{"Content-Type": "application/json"}}},
		"a credential of nobody's":               {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: "/v1/profiles/everyone/continuing", bare: true, headers: map[string]string{"Authorization": "Bearer nobody.at-all"}}},
		"to go on with, over plain HTTP":         {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodGet, path: "/v1/profiles/everyone/continuing", bare: true, plain: true, headers: bearer}},
		"watched, over plain HTTP":               {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodGet, path: "/v1/profiles/everyone/watched", bare: true, plain: true, headers: bearer}},
		"what plays next, over plain HTTP":       {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodPost, path: "/v1/profiles/everyone/next", bare: true, plain: true, body: film, headers: told}},
		"to go on with, a profile nobody made":   {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/nobody/continuing", bare: true, headers: bearer}},
		"watched, a profile nobody made":         {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/nobody/watched", bare: true, headers: bearer}},
		"what plays next, a profile nobody made": {http.StatusNotFound, contract.NotFound, ask{method: http.MethodPost, path: "/v1/profiles/nobody/next", bare: true, body: film, headers: told}},
		"a profile's id that is none":            {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: "/v1/profiles/every.one/continuing", bare: true, headers: bearer}},
		"a language that is none":                {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: "/v1/profiles/everyone/watched?language=ro-RO", bare: true, headers: bearer}},
		"what plays next, asked in an address":   {http.StatusUnsupportedMediaType, contract.Refused, ask{method: http.MethodPost, path: "/v1/profiles/everyone/next?kind=movie&imdb=" + stagedFilm, bare: true, headers: bearer}},
		"what is not JSON":                       {http.StatusUnsupportedMediaType, contract.Refused, ask{method: http.MethodPost, path: "/v1/profiles/everyone/next", bare: true, body: "kind=movie", headers: map[string]string{"Content-Type": "application/x-www-form-urlencoded", "Authorization": "Bearer " + credential}}},
	} {
		if answer := b.do(c.ask); answer.Code != c.code || word(t, answer) != c.word {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if got := b.source.Asked()[asked:]; len(got) != 0 {
		t.Fatalf("the source was asked by what was refused: %v", got)
	}
}
