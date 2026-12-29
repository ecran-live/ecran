package tmdb_test

import (
	"context"
	"errors"
	"net/url"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/tmdb"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// What is feared of TMDB's lists: a shelf is asked for with what is for
// adults alone; a genre's number is written from memory and is another's; a
// line of a list reaches a device unheld; what somebody typed breaks out of
// its place in the address, or is carried by an error; a word that is no
// title of TMDB's is asked for as one. The answers are in the shapes TMDB's
// reference gives, with made-up values.

const filmsListed = `{"page":1,"results":[
 {"adult":false,"backdrop_path":"/wide1.jpg","genre_ids":[18],"id":550,"original_language":"en","original_title":"A Film","overview":"About the film.","popularity":61.4,"poster_path":"/poster1.jpg","release_date":"1999-10-15","title":"Un film","video":false,"vote_average":8.438,"vote_count":26000},
 {"adult":true,"id":551,"title":"For adults alone","release_date":"2001-01-01","poster_path":"/poster2.jpg","vote_average":5,"vote_count":900},
 {"adult":false,"id":0,"title":"No number","release_date":"2001-01-01"},
 {"adult":false,"id":552,"title":"","release_date":"2001-01-01"},
 {"adult":false,"id":553,"title":"A\u202e name that steers","release_date":"2001-01-01"},
 {"adult":false,"id":554,"title":"Held","release_date":"not a day","poster_path":"/../../etc/passwd","backdrop_path":"https://attacker.example.com/x.jpg","overview":"Two\nlines.","vote_average":11,"vote_count":3}
 ],"total_pages":500,"total_results":10000}`

const seriesListed = `{"page":1,"results":[
 {"backdrop_path":"/wide9.jpg","first_air_date":"2011-04-17","genre_ids":[10765],"id":1399,"name":"A Series","origin_country":["US"],"original_language":"en","original_name":"A Series","overview":"About the series.","popularity":90.1,"poster_path":"/poster9.jpg","vote_average":8,"vote_count":21000}
 ],"total_pages":1,"total_results":1}`

// The genres as TMDB lists them, by the names its reference's own pages
// use, with made-up numbers: a number written from memory would be seen.
const filmGenres = `{"genres":[{"id":101,"name":"Action"},{"id":102,"name":"Animation"},{"id":103,"name":"Comedy"},{"id":104,"name":"Science Fiction"},
 {"id":105,"name":"Adventure"},{"id":106,"name":"Documentary"},{"id":107,"name":"Drama"},{"id":108,"name":"Family"},{"id":109,"name":"Romance"},{"id":110,"name":"Thriller"},{"id":111,"name":"Horror"}]}`
const seriesGenres = `{"genres":[{"id":201,"name":"Action & Adventure"},{"id":202,"name":"Animation"},{"id":203,"name":"Comedy"},{"id":204,"name":"Sci-Fi & Fantasy"},
 {"id":205,"name":"Crime"},{"id":206,"name":"Documentary"},{"id":207,"name":"Drama"},{"id":208,"name":"Family"},{"id":209,"name":"Mystery"}]}`

// lists is a TMDB that answers every list with one of two, and has the
// genres above: their numbers are made up, so that a number written from
// memory would be seen.
func lists(t *testing.T) (*doubles.Internet, *tmdb.Source) {
	t.Helper()
	internet := &doubles.Internet{}
	internet.Answer = func(approved []string, address string) (domain.Fetched, error) {
		// Every address is one the server's fetch would take as it is.
		if held, err := domain.ReadFetchAddress(address, approved); err != nil || held != address {
			t.Errorf("%s is no address a fetch is made to: %v", address, err)
		}
		u, err := url.Parse(address)
		if err != nil {
			t.Fatal(err)
		}
		body := ""
		switch {
		case u.Path == "/3/genre/movie/list":
			body = filmGenres
		case u.Path == "/3/genre/tv/list":
			body = seriesGenres
		case u.Path == "/3/movie/550/external_ids":
			body = `{"id":550,"imdb_id":"tt0137523","wikidata_id":"Q190050","facebook_id":"A Film"}`
		case u.Path == "/3/tv/1399/external_ids":
			body = `{"id":1399,"imdb_id":"tt0944947","tvdb_id":121361}`
		case u.Path == "/3/movie/554/external_ids":
			body = `{"id":554,"imdb_id":null}`
		case u.Path == "/3/movie/555/external_ids":
			body = `{"id":555,"imdb_id":"tt0137523/../../4/account"}`
		case strings.HasSuffix(u.Path, "/external_ids"):
			return domain.Fetched{Status: 404, Body: []byte(`{"status_code":34}`)}, nil
		case strings.Contains(u.Path, "/tv"):
			body = seriesListed
		default:
			body = filmsListed
		}
		return domain.Fetched{Status: 200, Body: []byte(body)}, nil
	}
	return internet, tmdb.New(internet)
}

func shelfOf(t *testing.T, id string) domain.CatalogueShelf {
	t.Helper()
	shelf, err := domain.ReadCatalogueShelf(id, 2031)
	if err != nil {
		t.Fatalf("%s: %v", id, err)
	}
	return shelf
}

func TestEveryShelfIsAskedForAtItsOwnAddress(t *testing.T) {
	const api = "https://api.themoviedb.org/3/"
	for id, want := range map[string][]string{
		"series-trending":  {"trending/tv/week?language=ro"},
		"movies-trending":  {"trending/movie/week?language=ro"},
		"series-popular":   {"tv/popular?language=ro"},
		"movies-popular":   {"movie/popular?language=ro"},
		"series-top-rated": {"tv/top_rated?language=ro"},
		"movies-top-rated": {"movie/top_rated?language=ro"},
		"series-new":       {"discover/tv?language=ro&include_adult=false&sort_by=popularity.desc&first_air_date_year=2031"},
		"movies-new":       {"discover/movie?language=ro&include_adult=false&sort_by=popularity.desc&primary_release_year=2031"},
		"movies-genre-science-fiction": {"genre/movie/list?language=en",
			"discover/movie?language=ro&include_adult=false&sort_by=popularity.desc&with_genres=104"},
		"series-genre-scifi-fantasy": {"genre/tv/list?language=en",
			"discover/tv?language=ro&include_adult=false&sort_by=popularity.desc&with_genres=204"},
		"anime-series-popular": {"genre/tv/list?language=en",
			"discover/tv?language=ro&include_adult=false&sort_by=popularity.desc&with_origin_country=JP&with_genres=202"},
		"anime-movies-top-rated": {"genre/movie/list?language=en",
			"discover/movie?language=ro&include_adult=false&sort_by=vote_average.desc&vote_count.gte=200&with_origin_country=JP&with_genres=102"},
		"anime-series-genre-comedy": {"genre/tv/list?language=en",
			"discover/tv?language=ro&include_adult=false&sort_by=popularity.desc&with_origin_country=JP&with_genres=202,203"},
	} {
		internet, source := lists(t)
		listed, err := source.Shelf(context.Background(), theKey, shelfOf(t, id), "ro")
		if err != nil || len(listed) == 0 {
			t.Errorf("%s: %v, %d titles", id, err, len(listed))
			continue
		}
		var asked []string
		for _, fetch := range internet.Fetched() {
			if !slices.Equal(fetch.Approved, []string{"api.themoviedb.org"}) || fetch.Key != theKey || strings.Contains(fetch.Address, theKey) {
				t.Errorf("%s: asked %s for %v with %q", id, fetch.Address, fetch.Approved, fetch.Key)
			}
			asked = append(asked, strings.TrimPrefix(fetch.Address, api))
		}
		if !slices.Equal(asked, want) {
			t.Errorf("%s was asked for at\n  %v\nand not at\n  %v", id, asked, want)
		}
	}
}

// Every shelf of every page can be asked for, and none is asked for with
// what is for adults alone: a list of TMDB's own has no such titles, and
// "discover" is told so in so many words.
func TestEveryShelfOfEveryPageIsOneTMDBIsAskedFor(t *testing.T) {
	for _, page := range domain.CataloguePages() {
		shelves, err := domain.CataloguePage(page, 2031)
		if err != nil {
			t.Fatal(err)
		}
		for _, shelf := range shelves {
			internet, source := lists(t)
			if _, err := source.Shelf(context.Background(), theKey, shelf, "en"); err != nil {
				t.Errorf("%s: %v", shelf.ID, err)
			}
			for _, fetch := range internet.Fetched() {
				if strings.Contains(fetch.Address, "/discover/") && !strings.Contains(fetch.Address, "include_adult=false") {
					t.Errorf("%s: asked without saying that it is not for adults alone: %s", shelf.ID, fetch.Address)
				}
				if strings.Contains(fetch.Address, "include_adult=true") {
					t.Errorf("%s: %s", shelf.ID, fetch.Address)
				}
			}
		}
	}
}

func TestAGenreTMDBDoesNotListIsNoShelf(t *testing.T) {
	// A TMDB whose list of genres has another name for it, or none.
	renamed := &doubles.Internet{Answer: func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: []byte(`{"genres":[{"id":27,"name":"Scary"},{"id":0,"name":"Horror"}]}`)}, nil
	}}
	if _, err := tmdb.New(renamed).Shelf(context.Background(), theKey, shelfOf(t, "movies-genre-horror"), "en"); !errors.Is(err, domain.ErrNoSuchShelf) {
		t.Fatalf("a genre that is not listed: %v", err)
	}
	if asked := renamed.Fetched(); len(asked) != 1 || !strings.Contains(asked[0].Address, "/genre/movie/list") {
		t.Fatalf("asked: %+v", asked)
	}
	internet, source := lists(t)
	// A shelf nobody named: a word of a genre's that is not the server's, a
	// kind that is none, an order that has no list.
	for _, shelf := range []domain.CatalogueShelf{
		{ID: "x", Kind: domain.Movie, Order: domain.ShelfPopular, Genre: "16"},
		{ID: "x", Kind: domain.Movie, Order: domain.ShelfPopular, Genre: "comedy&with_cast=1"},
		{ID: "x", Kind: "channel", Order: domain.ShelfPopular},
		{ID: "x", Kind: domain.Movie, Order: "revenue.desc"},
		{ID: "x", Kind: domain.Movie, Order: domain.ShelfTrending, Anime: true},
		{ID: "x", Kind: domain.Movie, Order: domain.ShelfNew, Year: 0},
	} {
		before := len(internet.Fetched())
		if _, err := source.Shelf(context.Background(), theKey, shelf, "en"); !errors.Is(err, domain.ErrNoSuchShelf) {
			t.Errorf("%+v: %v", shelf, err)
		}
		for _, fetch := range internet.Fetched()[before:] {
			if !strings.Contains(fetch.Address, "/genre/") {
				t.Errorf("%+v was asked for: %s", shelf, fetch.Address)
			}
		}
	}
}

func TestALineOfAListIsHeldBeforeItLeaves(t *testing.T) {
	_, source := lists(t)
	listed, err := source.Shelf(context.Background(), theKey, shelfOf(t, "movies-popular"), "ro")
	if err != nil {
		t.Fatal(err)
	}
	// Of six lines two are titles: the one for adults alone, the one with no
	// number, the one with no name and the one whose name steers the text
	// are none.
	if len(listed) != 2 {
		t.Fatalf("the list: %+v", listed)
	}
	first, second := listed[0], listed[1]
	if first.Kind != domain.Movie || first.Source != "movie/550" || first.Name != "Un film" || first.Year != 1999 || first.Poster != "w500/poster1.jpg" ||
		first.Wide != "w1280/wide1.jpg" || first.Words != "About the film." || first.Rating != 8.438 || first.Votes != 26000 {
		t.Fatalf("the first: %+v", first)
	}
	// A day that is none, a path that leads elsewhere, an address, a rating
	// over ten: none is taken, and words of two lines are one.
	if second.Source != "movie/554" || second.Name != "Held" || second.Year != 0 || second.Poster != "" || second.Wide != "" || second.Words != "Two lines." ||
		second.Rating != 0 || second.Votes != 0 {
		t.Fatalf("the second: %+v", second)
	}
	series, err := source.Shelf(context.Background(), theKey, shelfOf(t, "series-popular"), "ro")
	if err != nil || len(series) != 1 || series[0].Kind != domain.Series || series[0].Source != "tv/1399" || series[0].Name != "A Series" || series[0].Year != 2011 {
		t.Fatalf("the series: %+v, %v", series, err)
	}
}

func TestNoMoreOfAListIsTakenThanItsFirstPage(t *testing.T) {
	var lines []string
	for i := range 60 {
		lines = append(lines, `{"id":`+string(rune('1'+i%9))+`000`+string(rune('0'+i/10))+string(rune('0'+i%10))+`,"title":"A film","release_date":"2001-01-01"}`)
	}
	internet := &doubles.Internet{Answer: func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: []byte(`{"results":[` + strings.Join(lines, ",") + `]}`)}, nil
	}}
	listed, err := tmdb.New(internet).Shelf(context.Background(), theKey, shelfOf(t, "movies-popular"), "en")
	if err != nil || len(listed) != domain.CatalogueListedMost {
		t.Fatalf("%d titles, %v", len(listed), err)
	}
}

func TestWhatWasTypedIsInItsPlaceInTheAddressAndNowhereElse(t *testing.T) {
	internet, source := lists(t)
	const typed = "sherlock & watson?api_key=x#é/../account"
	for _, kind := range []domain.TitleKind{domain.Movie, domain.Series} {
		if listed, err := source.Search(context.Background(), theKey, kind, typed, "ro"); err != nil || len(listed) == 0 {
			t.Fatalf("%s: %v", kind, err)
		}
	}
	asked := internet.Fetched()
	if len(asked) != 2 {
		t.Fatalf("asked: %+v", asked)
	}
	for i, of := range []string{"movie", "tv"} {
		u, err := url.Parse(asked[i].Address)
		if err != nil {
			t.Fatal(err)
		}
		query := u.Query()
		if u.Host != "api.themoviedb.org" || u.Path != "/3/search/"+of || u.Fragment != "" || len(query) != 3 || query.Get("query") != typed ||
			query.Get("language") != "ro" || query.Get("include_adult") != "false" {
			t.Errorf("a search was asked for at %s", asked[i].Address)
		}
		if asked[i].Key != theKey {
			t.Errorf("a search asked with %q", asked[i].Key)
		}
	}
	// What is nothing a search is made of is sent to nobody.
	for _, words := range []string{"", "a", " a ", "two\nlines", strings.Repeat("a", domain.SearchWordsMost+1)} {
		if _, err := source.Search(context.Background(), theKey, domain.Movie, words, "en"); err == nil {
			t.Errorf("%q was searched for", words)
		}
	}
	if _, err := source.Search(context.Background(), theKey, "channel", "sherlock", "en"); err == nil {
		t.Error("a kind that is none was searched for")
	}
	if len(internet.Fetched()) != 2 {
		t.Fatalf("asked: %+v", internet.Fetched()[2:])
	}
}

func TestAnIMDbIdIsAskedForByTMDBsNumber(t *testing.T) {
	internet, source := lists(t)
	if imdb, err := source.IMDb(context.Background(), theKey, "movie/550"); err != nil || imdb != "tt0137523" {
		t.Fatalf("a film's: %q, %v", imdb, err)
	}
	if imdb, err := source.IMDb(context.Background(), theKey, "tv/1399"); err != nil || imdb != "tt0944947" {
		t.Fatalf("a series': %q, %v", imdb, err)
	}
	// TMDB has none, says what is none, or knows no such title.
	for _, title := range []string{"movie/554", "movie/555", "movie/999"} {
		if imdb, err := source.IMDb(context.Background(), theKey, title); !errors.Is(err, domain.ErrNoSuchTitle) || imdb != "" {
			t.Errorf("%s: %q, %v", title, imdb, err)
		}
	}
	asked := internet.Fetched()
	if len(asked) != 5 || asked[0].Address != "https://api.themoviedb.org/3/movie/550/external_ids" || asked[1].Address != "https://api.themoviedb.org/3/tv/1399/external_ids" {
		t.Fatalf("asked: %+v", asked)
	}
	// A word that this package did not make is asked of nobody.
	for _, title := range []string{"", "550", "movie/", "movie/0", "movie/-1", "person/550", "movie/550/../../account", "movie/550?append_to_response=account_states", "standin/tt0137523"} {
		if _, err := source.IMDb(context.Background(), theKey, title); !errors.Is(err, domain.ErrNoSuchTitle) {
			t.Errorf("%q: %v", title, err)
		}
	}
	if len(internet.Fetched()) != 5 {
		t.Fatalf("asked for a word of somebody else's: %+v", internet.Fetched()[5:])
	}
}

func TestWhatGoesWrongWithAListIsOneOfTheDomainsSentences(t *testing.T) {
	const theirs, typed = "a word of TMDB's own that no error may carry", "what somebody typed"
	for name, c := range map[string]struct {
		answer domain.Fetched
		err    error
		want   error
	}{
		"the key is refused":    {answer: domain.Fetched{Status: 401, Body: []byte(theirs)}, want: domain.ErrCatalogueKeyRefused},
		"no such list":          {answer: domain.Fetched{Status: 404, Body: []byte(theirs)}, want: domain.ErrCatalogueSilent},
		"too many asks":         {answer: domain.Fetched{Status: 429, Body: []byte(theirs)}, want: domain.ErrCatalogueSilent},
		"no JSON":               {answer: domain.Fetched{Status: 200, Body: []byte(theirs)}, want: domain.ErrCatalogueSilent},
		"the host is not there": {err: domain.ErrFetchNoSuchHost, want: domain.ErrCatalogueSilent},
	} {
		source := tmdb.New(&doubles.Internet{Answer: func([]string, string) (domain.Fetched, error) { return c.answer, c.err }})
		_, shelf := source.Shelf(context.Background(), theKey, shelfOf(t, "movies-popular"), "en")
		_, genre := source.Shelf(context.Background(), theKey, shelfOf(t, "movies-genre-comedy"), "en")
		_, search := source.Search(context.Background(), theKey, domain.Movie, typed, "en")
		for _, err := range []error{shelf, genre, search} {
			if err != c.want || strings.Contains(err.Error(), theirs) || strings.Contains(err.Error(), theKey) || strings.Contains(err.Error(), typed) {
				t.Errorf("%s: %v", name, err)
			}
		}
	}
}
