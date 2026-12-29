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

// What is feared of asking TMDB: the key goes to a host that is not the
// API's, or stands in an address; a word of TMDB's is taken as an address, a
// file's name or a picture that it is not; what TMDB says reaches a device
// unheld; an error carries TMDB's own bytes. The answers here are in the
// shapes TMDB's reference gives, with made-up values: no test asks TMDB.

const theKey = "a-made-up-catalogue-key-0123456789"

// answers is an internet that answers a path of the API's with a body.
func answers(t *testing.T, bodies map[string]string) (*doubles.Internet, *tmdb.Source) {
	t.Helper()
	internet := &doubles.Internet{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		u, err := url.Parse(address)
		if err != nil {
			t.Fatal(err)
		}
		body, has := bodies[u.Path]
		if !has {
			return domain.Fetched{Status: 404, Body: []byte(`{"status_code":34,"status_message":"The resource you requested could not be found."}`)}, nil
		}
		return domain.Fetched{Status: 200, Body: []byte(body)}, nil
	}
	return internet, tmdb.New(internet)
}

const foundAFilm = `{"movie_results":[{"adult":false,"backdrop_path":"/aBcD1234.jpg","id":550,"title":"A Film","original_title":"A Film",
 "overview":"Words.","poster_path":"/pOsTeR99.jpg","media_type":"movie","genre_ids":[18],"popularity":1.5,"release_date":"1999-10-15","vote_average":8.4,"vote_count":26000}],
 "person_results":[],"tv_results":[],"tv_episode_results":[],"tv_season_results":[]}`

const foundASeries = `{"movie_results":[],"tv_results":[{"id":1399,"name":"A Series","first_air_date":"2011-04-17","poster_path":"/sErIeS.jpg","backdrop_path":null}]}`

func TestATitleIsFoundByItsIMDbIdWithTheKeyInAHeader(t *testing.T) {
	internet, source := answers(t, map[string]string{"/3/find/tt0137523": foundAFilm, "/3/find/tt0944947": foundASeries})
	film, err := source.Found(context.Background(), theKey, "tt0137523")
	if err != nil {
		t.Fatal(err)
	}
	if film.Kind != domain.Movie || film.Name != "A Film" || film.Year != 1999 || film.Source != "movie/550" || film.Poster != "w500/pOsTeR99.jpg" || film.Wide != "w1280/aBcD1234.jpg" {
		t.Fatalf("the film: %+v", film)
	}
	series, err := source.Found(context.Background(), theKey, "tt0944947")
	if err != nil || series.Kind != domain.Series || series.Name != "A Series" || series.Year != 2011 || series.Source != "tv/1399" || series.Wide != "" {
		t.Fatalf("the series: %+v, %v", series, err)
	}
	if _, err := source.Found(context.Background(), theKey, "tt9999999"); !errors.Is(err, domain.ErrNoSuchTitle) {
		t.Fatalf("an id TMDB knows nothing by: %v", err)
	}
	for _, fetch := range internet.Fetched() {
		if !slices.Equal(fetch.Approved, []string{"api.themoviedb.org"}) || !strings.HasPrefix(fetch.Address, "https://api.themoviedb.org/3/find/tt") || fetch.Key != theKey {
			t.Errorf("asked %s for %v with %q", fetch.Address, fetch.Approved, fetch.Key)
		}
		if strings.Contains(fetch.Address, theKey) || strings.Contains(fetch.Address, "api_key") {
			t.Errorf("the key is in an address: %s", fetch.Address)
		}
	}
}

func TestWhatIsNoIMDbIdIsAskedOfNobody(t *testing.T) {
	internet, source := answers(t, nil)
	for _, id := range []string{"", "550", "tt12", "tt0137523/../../4/account", "tt0137523?api_key=x", "nm0000093"} {
		if _, err := source.Found(context.Background(), theKey, id); !errors.Is(err, domain.ErrNoSuchTitle) {
			t.Errorf("%q: %v", id, err)
		}
	}
	if asked := internet.Fetched(); len(asked) != 0 {
		t.Fatalf("asked: %+v", asked)
	}
}

const aFilmsDetails = `{"id":550,"imdb_id":"tt0137523","title":"A Film","overview":"Line one.\nLine two.","runtime":139,"release_date":"1999-10-15",
 "vote_average":8.438,"vote_count":26000,"genres":[{"id":18,"name":"Drama"},{"id":53,"name":"Thriller"}],
 "production_countries":[{"iso_3166_1":"US","name":"United States of America"}],
 "credits":{"cast":[{"name":"Second","order":1},{"name":"First","order":0}],
            "crew":[{"name":"The Director","job":"Director","department":"Directing"},{"name":"The Writer","job":"Screenplay","department":"Writing"},{"name":"A Grip","job":"Grip","department":"Camera"}]},
 "images":{"logos":[{"iso_639_1":"en","file_path":"/english.png","vote_average":5.0},{"iso_639_1":"ro","file_path":"/romanian.png","vote_average":1.0},{"iso_639_1":"ro","file_path":"/drawing.svg","vote_average":9.0}]}}`

func TestAFilmsWordsAreCopiedMemberByMember(t *testing.T) {
	internet, source := answers(t, map[string]string{"/3/find/tt0137523": foundAFilm, "/3/movie/550": aFilmsDetails})
	found, err := source.Found(context.Background(), theKey, "tt0137523")
	if err != nil {
		t.Fatal(err)
	}
	title, err := source.Title(context.Background(), theKey, found, "ro")
	if err != nil {
		t.Fatal(err)
	}
	if title.Words != "Line one. Line two." || title.Minutes != 139 || title.Votes != 26000 || title.Released != "1999-10-15" ||
		!slices.Equal(title.Genres, []string{"Drama", "Thriller"}) || !slices.Equal(title.Cast, []string{"First", "Second"}) ||
		!slices.Equal(title.Directors, []string{"The Director"}) || !slices.Equal(title.Writers, []string{"The Writer"}) ||
		!slices.Equal(title.Countries, []string{"United States of America"}) {
		t.Fatalf("the film: %+v", title)
	}
	// The name as artwork is the one in the language asked for, and never a
	// drawing, whatever TMDB's people voted.
	if title.Logo != "w500/romanian.png" {
		t.Fatalf("its name as artwork: %q", title.Logo)
	}
	if rating, told := title.Rated(); !told || rating != 8.4 {
		t.Fatalf("its rating: %v, %v", rating, told)
	}
	last := internet.Fetched()[len(internet.Fetched())-1]
	if last.Address != "https://api.themoviedb.org/3/movie/550?language=ro&append_to_response=credits,images&include_image_language=ro,en,null" || last.Key != theKey {
		t.Fatalf("asked: %+v", last)
	}
}

func TestASeriesIsAskedForSeasonBySeasonAndFailsWhole(t *testing.T) {
	details := `{"id":1399,"name":"A Series","overview":"","episode_run_time":[60],"first_air_date":"2011-04-17","last_air_date":"2019-05-19","in_production":false,
	 "created_by":[{"name":"A Maker"}],"vote_average":8.4,"vote_count":12,"seasons":[{"season_number":1},{"season_number":0},{"season_number":1}]}`
	season := func(names ...string) string {
		var episodes []string
		for i, name := range names {
			episodes = append(episodes, `{"episode_number":`+string(rune('1'+i))+`,"name":"`+name+`","overview":"About it.","air_date":"2011-04-17","runtime":62,"still_path":"/still`+string(rune('1'+i))+`.jpg"}`)
		}
		return `{"episodes":[` + strings.Join(episodes, ",") + `]}`
	}
	bodies := map[string]string{"/3/find/tt0944947": foundASeries, "/3/tv/1399": details, "/3/tv/1399/season/0": season("A special"), "/3/tv/1399/season/1": season("One", "Two")}
	_, source := answers(t, bodies)
	found, err := source.Found(context.Background(), theKey, "tt0944947")
	if err != nil {
		t.Fatal(err)
	}
	title, err := source.Title(context.Background(), theKey, found, "en")
	if err != nil {
		t.Fatal(err)
	}
	if len(title.Seasons) != 2 || title.Seasons[0].Number != 0 || len(title.Seasons[1].Episodes) != 2 || title.Seasons[1].Episodes[1].Name != "Two" ||
		title.Seasons[1].Episodes[1].Still != "w300/still2.jpg" || title.Until != 2019 || title.Minutes != 60 || !slices.Equal(title.Writers, []string{"A Maker"}) {
		t.Fatalf("the series: %+v", title)
	}
	// Twelve votes say nothing: the rating is not told.
	if _, told := title.Rated(); told {
		t.Fatal("a rating of twelve votes is told")
	}
	// A season TMDB does not answer for: no half of a series is kept.
	delete(bodies, "/3/tv/1399/season/1")
	if _, err := source.Title(context.Background(), theKey, found, "en"); !errors.Is(err, domain.ErrCatalogueSilent) {
		t.Fatalf("a series with a season missing: %v", err)
	}
}

func TestWhatTMDBSaysIsHeldBeforeItLeaves(t *testing.T) {
	_, source := answers(t, map[string]string{
		"/3/find/tt0137523": `{"movie_results":[{"id":550,"title":"A\u202e Film","release_date":"1999-10-15","poster_path":"/../../etc/passwd","backdrop_path":"https://attacker.example.com/x.jpg"}]}`,
		"/3/find/tt0000001": `{"movie_results":[{"id":551,"title":"A Film","release_date":"0001-01-01","poster_path":"/a b.jpg","backdrop_path":"/ok.jpg?x=1"}]}`,
	})
	// A name that steers the text is no name: the title is none.
	if _, err := source.Found(context.Background(), theKey, "tt0137523"); !errors.Is(err, domain.ErrNoSuchTitle) {
		t.Fatalf("a name with a control in it: %v", err)
	}
	found, err := source.Found(context.Background(), theKey, "tt0000001")
	if err != nil {
		t.Fatal(err)
	}
	if found.Poster != "" || found.Wide != "" || found.Year != 0 {
		t.Fatalf("a path that is none was taken: %+v", found)
	}
}

func TestAPictureIsAskedOfThePicturesHostWithoutTheKey(t *testing.T) {
	jpeg := "\xff\xd8\xff\xe0 the rest of a picture"
	internet := &doubles.Internet{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		switch address {
		case "https://image.tmdb.org/t/p/w500/pOsTeR99.jpg":
			return domain.Fetched{Status: 200, Body: []byte(jpeg)}, nil
		case "https://image.tmdb.org/t/p/w1280/page.jpg":
			return domain.Fetched{Status: 200, Body: []byte("<!doctype html><script>1</script>")}, nil
		}
		return domain.Fetched{Status: 404}, nil
	}
	source := tmdb.New(internet)
	if picture, err := source.Picture(context.Background(), "w500/pOsTeR99.jpg"); err != nil || string(picture) != jpeg {
		t.Fatalf("a poster: %v", err)
	}
	if _, err := source.Picture(context.Background(), "w1280/page.jpg"); !errors.Is(err, domain.ErrNoSuchPicture) {
		t.Fatalf("a page in a picture's place: %v", err)
	}
	if _, err := source.Picture(context.Background(), "w300/gone.jpg"); !errors.Is(err, domain.ErrNoSuchPicture) {
		t.Fatalf("a picture that is gone: %v", err)
	}
	asked := len(internet.Fetched())
	// A word that this package did not make is asked of nobody.
	for _, reference := range []string{"", "w500", "w500/", "original/pOsTeR99.jpg", "w500/../../3/account", "w500/a.svg", "w500/a.jpg?b", "w500//a.jpg", "https://attacker.example.com/a.jpg"} {
		if _, err := source.Picture(context.Background(), reference); !errors.Is(err, domain.ErrNoSuchPicture) {
			t.Errorf("%q: %v", reference, err)
		}
	}
	if len(internet.Fetched()) != asked {
		t.Fatalf("asked for a word of somebody else's: %+v", internet.Fetched()[asked:])
	}
	for _, fetch := range internet.Fetched() {
		if fetch.Key != "" || !slices.Equal(fetch.Approved, []string{"image.tmdb.org"}) {
			t.Errorf("a picture asked with a key, or of another host: %+v", fetch)
		}
	}
}

func TestWhatGoesWrongIsOneOfTheDomainsSentences(t *testing.T) {
	const theirs = "a word of TMDB's own that no error may carry"
	for name, c := range map[string]struct {
		answer domain.Fetched
		err    error
		want   error
	}{
		"the key is refused":    {answer: domain.Fetched{Status: 401, Body: []byte(`{"status_code":7,"status_message":"` + theirs + `"}`)}, want: domain.ErrCatalogueKeyRefused},
		"too many asks":         {answer: domain.Fetched{Status: 429, Body: []byte(theirs)}, want: domain.ErrCatalogueSilent},
		"no JSON":               {answer: domain.Fetched{Status: 200, Body: []byte(theirs)}, want: domain.ErrCatalogueSilent},
		"the host is not there": {err: domain.ErrFetchNoSuchHost, want: domain.ErrCatalogueSilent},
	} {
		internet := &doubles.Internet{Answer: func([]string, string) (domain.Fetched, error) { return c.answer, c.err }}
		source := tmdb.New(internet)
		for _, err := range []error{source.Answers(context.Background(), theKey), func() error { _, err := source.Found(context.Background(), theKey, "tt0137523"); return err }()} {
			if err != c.want || strings.Contains(err.Error(), theirs) || strings.Contains(err.Error(), theKey) {
				t.Errorf("%s: %v", name, err)
			}
		}
	}
	// A key TMDB takes.
	internet := &doubles.Internet{Answer: func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: []byte(`{"images":{"secure_base_url":"https://image.tmdb.org/t/p/"}}`)}, nil
	}}
	if err := tmdb.New(internet).Answers(context.Background(), theKey); err != nil {
		t.Fatal(err)
	}
	if asked := internet.Fetched(); len(asked) != 1 || asked[0].Address != "https://api.themoviedb.org/3/configuration" || asked[0].Key != theKey {
		t.Fatalf("asked: %+v", asked)
	}
}
