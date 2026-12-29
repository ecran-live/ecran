package domain_test

import (
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// What the catalogue's source says is somebody else's text, and what a
// device or an owner hands the catalogue is theirs: each is held here.

func TestAKeyIsWhatATokenIsWrittenWith(t *testing.T) {
	if key, err := domain.ReadCatalogueKey(" eyJhbGciOiJIUzI1NiJ9.eyJhdWQiOiJhIn0.abc_DEF-123\n"); err != nil || key != "eyJhbGciOiJIUzI1NiJ9.eyJhdWQiOiJhIn0.abc_DEF-123" {
		t.Fatalf("a token: %q, %v", key, err)
	}
	for _, given := range []string{"", "0123456789abcde", "a key 0123456789abcdef", "a-key\r\nHost: elsewhere-0123456789", "a-key\x00-0123456789abcdef", "Bearer:0123456789abcdef", strings.Repeat("k", domain.CatalogueKeyMost+1)} {
		if _, err := domain.ReadCatalogueKey(given); err == nil {
			t.Errorf("%q was taken for a key", given)
		}
	}
}

func TestAPictureIsKnownByItsOwnBytes(t *testing.T) {
	for kind, begins := range map[string]string{"image/jpeg": "\xff\xd8\xff\xe0....", "image/png": "\x89PNG\r\n\x1a\n....", "image/webp": "RIFF\x10\x00\x00\x00WEBPVP8 "} {
		if got, is := domain.PictureType([]byte(begins)); !is || got != kind {
			t.Errorf("%s: %q, %v", kind, got, is)
		}
	}
	for name, bytes := range map[string]string{
		"nothing": "", "a drawing": `<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>`, "a page": "<!doctype html><script>1</script>",
		"a GIF": "GIF89a....", "a RIFF that is no WebP": "RIFF\x10\x00\x00\x00WAVEfmt ", "more than a picture is": "\xff\xd8\xff" + strings.Repeat("x", domain.PictureMost),
	} {
		if _, is := domain.PictureType([]byte(bytes)); is {
			t.Errorf("%s was taken for a picture", name)
		}
	}
}

func TestAPictureIsAskedForByAnIdAndAWordOfThree(t *testing.T) {
	if asked, err := domain.ReadPictureAsked("tt0063350", "wide"); err != nil || asked.Name() != "tt0063350.wide" {
		t.Fatalf("a wide picture: %+v, %v", asked, err)
	}
	if asked, err := domain.ReadEpisodePictureAsked("tt0046642", 0, 12); err != nil || asked.Name() != "tt0046642.0.12" {
		t.Fatalf("an episode's: %+v, %v", asked, err)
	}
	for _, c := range []struct{ id, which string }{{"tt0063350", ""}, {"tt0063350", "backdrop"}, {"tt0063350", "../poster"}, {"../tt0063350", "poster"}, {"550", "poster"}, {"tt0063350/..", "poster"}} {
		if _, err := domain.ReadPictureAsked(c.id, c.which); err == nil {
			t.Errorf("%q %q was taken", c.id, c.which)
		}
	}
	for _, c := range []struct{ season, episode int }{{-1, 1}, {1, 0}, {domain.MaxSeason + 1, 1}, {1, domain.MaxEpisode + 1}} {
		if _, err := domain.ReadEpisodePictureAsked("tt0046642", c.season, c.episode); err == nil {
			t.Errorf("season %d episode %d was taken", c.season, c.episode)
		}
	}
}

func TestALanguageIsTwoSmallLetters(t *testing.T) {
	for given, want := range map[string]string{"": "en", "ro": "ro", "en": "en"} {
		if got, err := domain.ReadAppLanguage(given); err != nil || got != want {
			t.Errorf("%q: %q, %v", given, got, err)
		}
	}
	for _, given := range []string{"r", "RO", "ro-RO", "r&", "../", "eng"} {
		if _, err := domain.ReadAppLanguage(given); err == nil {
			t.Errorf("%q was taken for a language", given)
		}
	}
}

func TestWhatASourceSaysOfATitleIsHeldToBounds(t *testing.T) {
	said := domain.CatalogueTitle{
		CatalogueFound: domain.CatalogueFound{Title: domain.Title{Kind: domain.Series, IMDb: "tt0046642"}, Source: "tv/1", Name: "  A   Series ", Year: 1954,
			Poster: "w500/a.jpg", Wide: "a word with a space"},
		Until: 1900, Words: "One.\r\nTwo.\tThree.", Minutes: -4, Rating: 12, Votes: 900,
		Genres:   []string{"Drama", "Drama", "", "A\u202egenre", "Mystery"},
		Cast:     make([]string, 40),
		Released: "1954-10-18T00:00:00Z", Logo: strings.Repeat("l", domain.CatalogueReferenceMost+1),
		Seasons: []domain.CatalogueSeason{{Number: 1, Episodes: []domain.CatalogueEpisode{
			{Number: 0, Name: "Numbered nought"}, {Number: 1, Name: "One\u0007", Words: "About\nit.", Aired: "not a day", Minutes: 27, Still: "w300/s.jpg"}}},
			{Number: -1}},
	}
	for i := range said.Cast {
		said.Cast[i] = "Person " + strings.Repeat("i", i+1)
	}
	title, err := domain.ReadCatalogueTitle(said)
	if err != nil {
		t.Fatal(err)
	}
	if title.Name != "A   Series" || title.Wide != "" || title.Poster != "w500/a.jpg" || title.Until != 0 || title.Words != "One. Two. Three." || title.Minutes != 0 ||
		title.Rating != 0 || title.Released != "" || title.Logo != "" || strings.Join(title.Genres, ",") != "Drama,Mystery" || len(title.Cast) != domain.CataloguePeopleMost {
		t.Fatalf("the title as it is held: %+v", title)
	}
	if len(title.Seasons) != 1 || len(title.Seasons[0].Episodes) != 1 {
		t.Fatalf("its seasons: %+v", title.Seasons)
	}
	if one := title.Seasons[0].Episodes[0]; one.Number != 1 || one.Name != "" || one.Words != "About it." || one.Aired != "" || one.Still != "w300/s.jpg" {
		t.Fatalf("its episode: %+v", one)
	}
	// A film has no seasons, whatever a source says; a title without a name,
	// or of no kind, is none.
	film := said
	film.Kind = domain.Movie
	if held, err := domain.ReadCatalogueTitle(film); err != nil || held.Seasons != nil {
		t.Fatalf("a film with seasons: %+v, %v", held.Seasons, err)
	}
	for _, change := range []func(*domain.CatalogueTitle){
		func(t *domain.CatalogueTitle) { t.Name = "\n" }, func(t *domain.CatalogueTitle) { t.Kind = "channel" },
		func(t *domain.CatalogueTitle) { t.IMDb = "550" }, func(t *domain.CatalogueTitle) { t.Source = "" },
	} {
		none := said
		change(&none)
		if _, err := domain.ReadCatalogueTitle(none); err == nil {
			t.Errorf("a title that is none was taken: %+v", none.CatalogueFound)
		}
	}
}

func TestARatingIsToldOnlyWhereEnoughVoted(t *testing.T) {
	for _, c := range []struct {
		rating float64
		votes  int
		told   bool
		as     float64
	}{{7.649, domain.RatingVotesLeast, true, 7.6}, {7.65, 5000, true, 7.7}, {9.9, domain.RatingVotesLeast - 1, false, 0}, {0, 5000, false, 0}, {10.5, 5000, false, 0}} {
		if as, told := (domain.CatalogueTitle{Rating: c.rating, Votes: c.votes}).Rated(); told != c.told || as != c.as {
			t.Errorf("%v of %d votes: %v, %v", c.rating, c.votes, as, told)
		}
	}
}
