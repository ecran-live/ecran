package domain_test

import (
	"regexp"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// What is feared of the shelves and of a search: a device's word for a
// shelf goes on as a file's name or into an address; a line of the source's
// list reaches a device unheld; what somebody typed is cut and searched for
// as something else.

func TestAShelfIsOneOfAPagesAndNothingElse(t *testing.T) {
	id := regexp.MustCompile(`^[a-z][a-z0-9-]{1,63}$`)
	seen := map[string]bool{}
	for _, page := range domain.CataloguePages() {
		shelves, err := domain.CataloguePage(page, 2031)
		if err != nil || len(shelves) == 0 || len(shelves) > domain.CatalogueShelvesMost {
			t.Fatalf("%s: %d shelves, %v", page, len(shelves), err)
		}
		for _, shelf := range shelves {
			if !id.MatchString(shelf.ID) || seen[shelf.ID] {
				t.Errorf("%s: the id %q is no id, or is another shelf's too", page, shelf.ID)
			}
			seen[shelf.ID] = true
			read, err := domain.ReadCatalogueShelf(shelf.ID, 2031)
			if err != nil || read != shelf {
				t.Errorf("%s read back: %+v, %v", shelf.ID, read, err)
			}
			if (shelf.Order == domain.ShelfNew) != (shelf.Year == 2031) {
				t.Errorf("%s: its year is %d", shelf.ID, shelf.Year)
			}
		}
	}
	home, _ := domain.CataloguePage(domain.PageHome, 2031)
	if len(home) != 2 || home[0].ID != "series-trending" || home[1].ID != "movies-trending" {
		t.Fatalf("the home page: %+v", home)
	}
	anime, _ := domain.CataloguePage(domain.PageAnime, 2031)
	if slices.ContainsFunc(anime, func(s domain.CatalogueShelf) bool { return !s.Anime }) || !strings.HasPrefix(anime[0].ID, "anime-") {
		t.Fatalf("the anime page: %+v", anime)
	}
	for _, none := range []string{"", "Series", "search", "home/../series", "collection"} {
		if _, err := domain.CataloguePage(none, 2031); err != domain.ErrNoSuchShelf {
			t.Errorf("the page %q: %v", none, err)
		}
	}
	for _, none := range []string{"", "series", "series-popular ", "Series-Popular", "series-popular/../../found", "series-genre-", "series-genre-horror",
		"movies-genre-comedy&with_cast=1", "movies-new-2031", "anime-movies-trending", "collection/new"} {
		if _, err := domain.ReadCatalogueShelf(none, 2031); err != domain.ErrNoSuchShelf {
			t.Errorf("the shelf %q: %v", none, err)
		}
	}
}

func TestALineOfTheSourcesListIsHeldToBounds(t *testing.T) {
	good := domain.CatalogueListed{Kind: domain.Movie, Source: "movie/550", Name: " A Film ", Year: 1999, Poster: "w500/p.jpg", Wide: "w1280/w.jpg",
		Words: "One line.\nAnother.", Rating: 8.4, Votes: 26000}
	held, is := domain.ReadCatalogueListed(good)
	if !is || held.Name != "A Film" || held.Words != "One line. Another." || held.Year != 1999 || held.Rating != 8.4 {
		t.Fatalf("a line: %+v, %v", held, is)
	}
	for name, change := range map[string]func(*domain.CatalogueListed){
		"no kind":             func(l *domain.CatalogueListed) { l.Kind = "channel" },
		"no word":             func(l *domain.CatalogueListed) { l.Source = "" },
		"a word with a space": func(l *domain.CatalogueListed) { l.Source = "movie/550 x" },
		"no name":             func(l *domain.CatalogueListed) { l.Name = " " },
		"a name that steers":  func(l *domain.CatalogueListed) { l.Name = "A\u202e Film" },
		"a name of two lines": func(l *domain.CatalogueListed) { l.Name = "A\nFilm" },
	} {
		bad := good
		change(&bad)
		if _, is := domain.ReadCatalogueListed(bad); is {
			t.Errorf("%s: taken as a title", name)
		}
	}
	// What is no year, no picture's word, no words and no rating is left
	// out, and the title stands.
	odd := good
	odd.Year, odd.Poster, odd.Wide, odd.Words, odd.Rating, odd.Votes = 12, "a b", strings.Repeat("x", domain.CatalogueReferenceMost+1), "\x00", 11, 5
	if held, is := domain.ReadCatalogueListed(odd); !is || held.Year != 0 || held.Poster != "" || held.Wide != "" || held.Words != "" || held.Rating != 0 || held.Votes != 0 {
		t.Fatalf("an odd line: %+v, %v", held, is)
	}
	// Told to a device, it is by IMDb's id, and says that there is a picture
	// and not what the source calls it.
	title, is := domain.ShelfTitleOf(held, "tt0137523")
	if !is || title.IMDb != "tt0137523" || title.Kind != domain.Movie || !title.Poster || !title.Wide || title.Name != "A Film" {
		t.Fatalf("as a device is told: %+v, %v", title, is)
	}
	for _, none := range []string{"", "550", "tt12", "nm0000093", "tt0137523/../x"} {
		if _, is := domain.ShelfTitleOf(held, none); is {
			t.Errorf("an id of IMDb's that is none was taken: %q", none)
		}
		if _, err := held.Found(none); err == nil {
			t.Errorf("found by an id that is none: %q", none)
		}
	}
	if found, err := held.Found("tt0137523"); err != nil || found.Source != "movie/550" || found.Poster != "w500/p.jpg" || found.IMDb != "tt0137523" {
		t.Fatalf("as it is found: %+v, %v", found, err)
	}
}

func TestAShelfsTitlesAreEachOnceAndNoMoreThanMost(t *testing.T) {
	one := domain.ShelfTitle{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0000001"}, Name: "One", Rating: 8, Votes: domain.RatingVotesLeast}
	two := domain.ShelfTitle{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0000002"}, Name: "Two", Rating: 8, Votes: domain.RatingVotesLeast - 1}
	none := domain.ShelfTitle{Title: domain.Title{Kind: domain.Movie, IMDb: "2"}, Name: "None"}
	nameless := domain.ShelfTitle{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0000003"}}
	titles := domain.ReadShelfTitles([]domain.ShelfTitle{one, none, two, one, nameless}, 10)
	if len(titles) != 2 || titles[0].Name != "One" || titles[1].Name != "Two" {
		t.Fatalf("the titles: %+v", titles)
	}
	if rating, told := titles[0].Rated(); !told || rating != 8 {
		t.Fatalf("a rating enough voted for: %v, %v", rating, told)
	}
	if _, told := titles[1].Rated(); told {
		t.Fatal("a rating too few voted for is told")
	}
	if titles := domain.ReadShelfTitles([]domain.ShelfTitle{one, two}, 1); len(titles) != 1 {
		t.Fatalf("more than most: %+v", titles)
	}
}

func TestWhatWasTypedIsOneLineOfALength(t *testing.T) {
	for typed, want := range map[string]string{
		"sh":                     "sh",
		"  sherlock  holmes ":    "sherlock  holmes",
		"noaptea morților vii":   "noaptea morților vii",
		"sherlock\u00a0holmes":   "sherlock holmes",
		strings.Repeat("ș", 100): strings.Repeat("ș", 100),
	} {
		if words, err := domain.ReadSearchWords(typed); err != nil || words != want {
			t.Errorf("%q: %q, %v", typed, words, err)
		}
	}
	for _, typed := range []string{"", " ", "s", " s ", "two\nlines", "a\x00b", "a\u202eb", strings.Repeat("s", 101), strings.Repeat("s", 5000), "\xff\xfe"} {
		if words, err := domain.ReadSearchWords(typed); err != domain.ErrNotSearchWords {
			t.Errorf("%.20q: %q, %v", typed, words, err)
		}
	}
	// The same letters, small or capital, are held as one search; another
	// language is another.
	if domain.SearchHeldAs("Sherlock", "en") != domain.SearchHeldAs("sherlock", "en") || domain.SearchHeldAs("sherlock", "en") == domain.SearchHeldAs("sherlock", "ro") {
		t.Fatal("what a search is held as")
	}
}
