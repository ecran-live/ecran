package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/web"
)

// What is feared of a server with no key that answers from its own folders:
// an answer that is not the contract's; a file's path or its release words
// in an answer; a title its folders hold nothing of said as if they did; the
// source asked after all.

// holding is a server with no key for its catalogue, a folder named with a
// film and a series in it, and a paired device whose first profile left the
// film and finished the series' first episode.
func holding(t *testing.T) (*bench, string) {
	t.Helper()
	folder := t.TempDir()
	for _, at := range []string{
		"A film (1968) [imdbid-" + stagedFilm + "]/A.film.1968.1080p.HDR10.mkv",
		"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 01/S01E01.mkv",
		"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 01/S01E02-E03.mkv",
		"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 02/S02E01.2160p.mkv",
	} {
		name := filepath.Join(folder, filepath.FromSlash(at))
		if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(name, matroska, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	b := startCollecting(t, t.TempDir(), "", nil, plugins.DefaultTimes, plugins.DefaultPlayTimes, web.DefaultLimits, []string{folder})
	cookie := cookieOf(t, b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password}}))
	b.collection.Read()
	credential := b.paired(cookie, code, "The television").Credential
	if answer := b.keeps(credential, profileOf("everyone", "Everyone")); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("the profile: %d", answer.StatusCode)
	}
	if answer := b.tells(credential, "everyone", leftAt(stagedFilm, 100, 60), episodeAt(seriesToGoOnWith, 1, 1, "watched", 300),
		episodeAt(seriesLeft, 2, 2, "left", 900)); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("the places: %d", answer.StatusCode)
	}
	return b, credential
}

func TestAServerWithoutAKeySaysATitleFromItsOwnFolders(t *testing.T) {
	shapes := held[contract.CatalogueTitle](t, "title")
	b, credential := holding(t)
	for _, path := range []string{"/v1/titles/" + stagedFilm + "?kind=movie", "/v1/titles/" + seriesToGoOnWith + "?kind=series&language=ro"} {
		answer := b.app(http.MethodGet, path, nil, credential)
		if answer.Code != http.StatusOK {
			t.Fatalf("%s: %d %s", path, answer.Code, answer.Body)
		}
		var value any
		if err := json.Unmarshal(answer.Body.Bytes(), &value); err != nil {
			t.Fatal(err)
		}
		if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) }) {
			t.Errorf("%s: %s has the shape of no good example", path, answer.Body)
		}
		// Nothing of a file's own name is in an answer but the title's name
		// and year: no path, no folder, no release word.
		for _, word := range []string{"mkv", "Season", "imdbid", "1080", "2160", "HDR", "S01", "/", `\`} {
			if strings.Contains(answer.Body.String(), word) {
				t.Errorf("%s says %q: %s", path, word, answer.Body)
			}
		}
	}
	film := read[contract.CatalogueTitle](t, b.app(http.MethodGet, "/v1/titles/"+stagedFilm+"?kind=movie", nil, credential))
	if film.Name != "A film" || film.Year != 1968 || len(film.Pictures) != 0 || film.Seasons != nil || film.Words != "" || film.Rating != nil {
		t.Errorf("the film: %+v", film)
	}
	series := read[contract.CatalogueTitle](t, b.app(http.MethodGet, "/v1/titles/"+seriesToGoOnWith+"?kind=series", nil, credential))
	if series.Name != "A series that goes on" || series.Year != 1994 || len(series.Pictures) != 0 || len(series.Seasons) != 2 ||
		len(series.Seasons[0].Episodes) != 3 || series.Seasons[0].Episodes[2].Number != 3 || len(series.Seasons[1].Episodes) != 1 {
		t.Fatalf("the series: %+v", series)
	}
	for _, season := range series.Seasons {
		for _, episode := range season.Episodes {
			if episode != (contract.CatalogueEpisode{Number: episode.Number}) {
				t.Errorf("an episode says more than its number: %+v", episode)
			}
		}
	}
	// Of what the folders hold nothing of, and of every picture, shelf and
	// search, there is no catalogue.
	for name, c := range map[string]struct {
		method, path string
		message      any
	}{
		"a title no file is of": {http.MethodGet, "/v1/titles/" + seriesLeft + "?kind=series", nil},
		"a film as a series":    {http.MethodGet, "/v1/titles/" + stagedFilm + "?kind=series", nil},
		"a picture":             {http.MethodGet, "/v1/pictures/" + stagedFilm + "/poster", nil},
		"an episode's picture":  {http.MethodGet, "/v1/pictures/" + seriesToGoOnWith + "/1/1", nil},
		"a page's shelves":      {http.MethodGet, "/v1/shelves?page=home", nil},
		"a search":              {http.MethodPost, "/v1/search", contract.SearchAsk{Words: "A film"}},
	} {
		if answer := b.app(c.method, c.path, c.message, credential); answer.Code != http.StatusNotFound || read[contract.Failure](t, answer).Error.Word != contract.NoCatalogue {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("the source was asked without a key: %v", asked)
	}
}

func TestAServerWithoutAKeySaysWhatAPressDoesFromItsOwnFolders(t *testing.T) {
	lines, plays, finished := held[contract.Continuing](t, "continuing"), held[contract.Next](t, "next"), held[contract.Watched](t, "watched")
	b, credential := holding(t)

	going := b.app(http.MethodGet, "/v1/profiles/everyone/continuing", nil, credential)
	if going.Code != http.StatusOK {
		t.Fatalf("to go on with: %d %s", going.Code, going.Body)
	}
	eachShaped(t, lines, "lines", going.Body.Bytes())
	row := read[contract.Continuing](t, going)
	if len(row.Lines) != 3 {
		t.Fatalf("to go on with: %s", going.Body)
	}
	film, next, left := row.Lines[0], row.Lines[1], row.Lines[2]
	if film.Title.IDs.IMDb != stagedFilm || film.Why != "left" || film.Position != 100 || film.Name != "A film" || film.Year != 1968 || len(film.Pictures) != 0 || film.Picture {
		t.Errorf("the film that was left: %+v", film)
	}
	if next.Title.IDs.IMDb != seriesToGoOnWith || next.Why != "next" || *next.Title.Season != 1 || *next.Title.Episode != 2 || next.Name != "A series that goes on" || len(next.Pictures) != 0 || next.Picture {
		t.Errorf("the episode after one that was finished: %+v", next)
	}
	// An episode of a series no file is of still goes on, with no name.
	if left.Title.IDs.IMDb != seriesLeft || left.Why != "left" || left.Name != "" || left.Position != 600 {
		t.Errorf("the episode that was left: %+v", left)
	}

	watched := b.app(http.MethodGet, "/v1/profiles/everyone/watched", nil, credential)
	if watched.Code != http.StatusOK {
		t.Fatalf("watched: %d %s", watched.Code, watched.Body)
	}
	eachShaped(t, finished, "titles", watched.Body.Bytes())
	if said := read[contract.Watched](t, watched); len(said.Titles) != 0 {
		t.Fatalf("watched: %s", watched.Body)
	}

	ask := func(kind, imdb string, after ...int) contract.NextAsk {
		asked := contract.NextAsk{Title: contract.Title{Kind: kind, IDs: contract.IDs{IMDb: imdb}}}
		if len(after) == 2 {
			asked.After = &contract.NextAfter{Season: &after[0], Episode: &after[1]}
		}
		return asked
	}
	for name, c := range map[string]struct {
		ask             contract.NextAsk
		why             string
		season, episode int
	}{
		"the film":                   {ask("movie", stagedFilm), "left", 0, 0},
		"a film nothing is known of": {ask("movie", anotherFilm), "first", 0, 0},
		"the series":                 {ask("series", seriesToGoOnWith), "next", 1, 2},
		"after the third episode":    {ask("series", seriesToGoOnWith, 1, 3), "next", 2, 1},
		"after the last file's":      {ask("series", seriesToGoOnWith, 2, 1), "", 0, 0},
		"after one there is none of": {ask("series", seriesToGoOnWith, 1, 7), "next", 2, 1},
	} {
		said := shaped[contract.Next](t, b, plays, http.MethodPost, "/v1/profiles/everyone/next", c.ask, credential)
		season, episode := 0, 0
		if said.Season != nil {
			season, episode = *said.Season, *said.Episode
		}
		if said.Why != c.why || season != c.season || episode != c.episode {
			t.Errorf("%s: %+v", name, said)
		}
	}
	// Of a series no file is of, no order is guessed.
	for name, asked := range map[string]contract.NextAsk{"its Play": ask("series", seriesLeft), "after an episode": ask("series", seriesLeft, 2, 2)} {
		if answer := b.app(http.MethodPost, "/v1/profiles/everyone/next", asked, credential); answer.Code != http.StatusNotFound || word(t, answer) != contract.NoCatalogue {
			t.Errorf("a series no file is of, %s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("the source was asked without a key: %v", asked)
	}
}

// With no folder named there is nothing to answer a title from: a server
// with no key says what the places alone say, and that it has no catalogue.
func TestAServerWithoutAKeyAndWithoutFilesSaysWhatThePlacesSay(t *testing.T) {
	b, cookie := owned(t)
	credential := b.paired(cookie, code, "The television").Credential
	b.keeps(credential, profileOf("everyone", "Everyone"))
	if answer := b.tells(credential, "everyone", leftAt(stagedFilm, 100, 60), episodeAt(seriesToGoOnWith, 1, 1, "watched", 300)); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("the places: %d", answer.StatusCode)
	}
	row := read[contract.Continuing](t, b.app(http.MethodGet, "/v1/profiles/everyone/continuing", nil, credential))
	if len(row.Lines) != 1 || row.Lines[0].Title.IDs.IMDb != stagedFilm || row.Lines[0].Why != "left" || row.Lines[0].Name != "" {
		t.Errorf("to go on with: %+v", row)
	}
	if said := read[contract.Watched](t, b.app(http.MethodGet, "/v1/profiles/everyone/watched", nil, credential)); len(said.Titles) != 0 {
		t.Errorf("watched: %+v", said)
	}
	film := contract.NextAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: stagedFilm}}}
	if said := read[contract.Next](t, b.app(http.MethodPost, "/v1/profiles/everyone/next", film, credential)); said.Why != "left" || said.Position != 100 {
		t.Errorf("the film's Play: %+v", said)
	}
	series := contract.NextAsk{Title: contract.Title{Kind: "series", IDs: contract.IDs{IMDb: seriesToGoOnWith}}}
	if answer := b.app(http.MethodPost, "/v1/profiles/everyone/next", series, credential); answer.Code != http.StatusNotFound || word(t, answer) != contract.NoCatalogue {
		t.Errorf("the series' Play: %d %s", answer.Code, answer.Body)
	}
	if asked := b.source.Asked(); len(asked) != 0 {
		t.Fatalf("the source was asked without a key: %v", asked)
	}
}
