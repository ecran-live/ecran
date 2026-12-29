package domain_test

import (
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of a title said from the server's own files: a file of
// another title, or of the same id as another kind, is counted among its
// episodes; an episode is said twice, or out of its order; a name is made
// up where no file has one; one file named for a hundred thousand episodes
// makes a title of as many.

// heldFile is a file of the collection: of a film, or of an episode with
// last the last episode it holds, changed so many hours after a first.
func heldFile(title domain.Title, season, episode, last int, name string, year, changed int) domain.Found {
	file := domain.Found{Folder: "/films", Name: name, Year: year}
	file.Title, file.Season, file.Episode, file.Last = title, season, episode, last
	file.Path = fmt.Sprintf("%s/%d-%d-%d.mkv", title.IMDb, season, episode, changed)
	file.Changed = time.Date(2030, 1, 1, changed, 0, 0, 0, time.UTC)
	return file
}

// episodesOf writes a title's seasons out: "1: 1 2 4; 2: 1".
func episodesOf(title domain.CatalogueTitle) string {
	var seasons []string
	for _, season := range title.Seasons {
		var numbers []string
		for _, episode := range season.Episodes {
			numbers = append(numbers, fmt.Sprint(episode.Number))
		}
		seasons = append(seasons, fmt.Sprintf("%d: %s", season.Number, strings.Join(numbers, " ")))
	}
	return strings.Join(seasons, "; ")
}

func TestATitleIsSaidFromTheFilesThereAre(t *testing.T) {
	series, other := show(1), show(2)
	files := []domain.Found{
		heldFile(series, 2, 1, 1, "A series", 1994, 5),
		heldFile(series, 1, 4, 4, "A series", 1994, 1),
		heldFile(series, 1, 1, 2, "A series", 1994, 2),
		// The same episode in another file is one episode.
		heldFile(series, 1, 2, 2, "A series", 1994, 3),
		heldFile(series, 0, 1, 1, "A series", 1994, 4),
		// Another series' file, and a film that has the series' id.
		heldFile(other, 1, 3, 3, "Another", 2001, 6),
		heldFile(domain.Title{Kind: domain.Movie, IMDb: series.IMDb}, 0, 0, 0, "A film", 1968, 7),
	}
	held, has := domain.HeldTitle(series, files)
	if !has || held.Title != series || held.Name != "A series" || held.Year != 1994 {
		t.Fatalf("the series: %+v, %v", held.CatalogueFound, has)
	}
	if got, want := episodesOf(held), "0: 1; 1: 1 2 4; 2: 1"; got != want {
		t.Fatalf("its episodes: %q, want %q", got, want)
	}
	// Nothing of it is anybody else's: no word, no picture, no day.
	if held.Source != "" || held.Poster != "" || held.Wide != "" || held.Logo != "" || held.Words != "" {
		t.Fatalf("more is said than the files say: %+v", held)
	}
	for _, season := range held.Seasons {
		for _, episode := range season.Episodes {
			if episode != (domain.CatalogueEpisode{Number: episode.Number}) {
				t.Fatalf("an episode says more than its number: %+v", episode)
			}
		}
	}
	// A film has no seasons, and is the files of its own kind alone.
	film, has := domain.HeldTitle(domain.Title{Kind: domain.Movie, IMDb: series.IMDb}, files)
	if !has || film.Name != "A film" || film.Year != 1968 || len(film.Seasons) != 0 {
		t.Fatalf("the film: %+v, %v", film, has)
	}
	if _, has := domain.HeldTitle(show(3), files); has {
		t.Fatal("a title no file is of was said")
	}
	if _, has := domain.HeldTitle(domain.Title{Kind: domain.Series}, []domain.Found{heldFile(domain.Title{Kind: domain.Series}, 1, 1, 1, "No id", 0, 1)}); has {
		t.Fatal("a file with no id was said as a title")
	}
}

func TestAHeldTitlesNameIsTheNewestFilesThatHasOne(t *testing.T) {
	series := show(1)
	files := []domain.Found{
		heldFile(series, 1, 1, 1, "The older name", 1990, 1),
		heldFile(series, 1, 2, 2, "The newer name", 0, 2),
		heldFile(series, 1, 3, 3, "", 0, 3),
	}
	held, has := domain.HeldTitle(series, files)
	if !has || held.Name != "The newer name" || held.Year != 1990 {
		t.Fatalf("named %q, %d, %v", held.Name, held.Year, has)
	}
	// The order the files come in changes nothing.
	files[0], files[2] = files[2], files[0]
	if again, _ := domain.HeldTitle(series, files); again.Name != held.Name || again.Year != held.Year || episodesOf(again) != episodesOf(held) {
		t.Fatalf("another order of the files said another title: %+v", again)
	}
	// No name is made up, and one that is no line is no name.
	for _, name := range []string{"", "two\nlines"} {
		if said, has := domain.HeldTitle(series, []domain.Found{heldFile(series, 1, 1, 1, name, 1994, 1)}); has {
			t.Fatalf("a title with the name %q was said: %+v", name, said)
		}
	}
	// A year that is none is not said.
	if held, _ := domain.HeldTitle(series, []domain.Found{heldFile(series, 1, 1, 1, "A series", 12, 1)}); held.Year != 0 {
		t.Fatalf("the year %d was said", held.Year)
	}
}

func TestAHeldTitleIsWithinWhatATitleHolds(t *testing.T) {
	series := show(1)
	// One file named for every episode there could be.
	held, has := domain.HeldTitle(series, []domain.Found{heldFile(series, 1, 1, domain.MaxEpisode, "A series", 0, 1)})
	if !has || len(held.Seasons) != 1 || len(held.Seasons[0].Episodes) != domain.CatalogueEpisodesMost {
		t.Fatalf("%d seasons, %v", len(held.Seasons), has)
	}
	// The same episode in file after file is one episode, and takes the room
	// of one: the episode of the file changed first is still said.
	again := []domain.Found{heldFile(series, 1, 2, 2, "A series", 0, 0)}
	for range domain.CatalogueEpisodesMost + 10 {
		again = append(again, heldFile(series, 1, 1, 1, "A series", 0, 1))
	}
	if held, _ := domain.HeldTitle(series, again); episodesOf(held) != "1: 1 2" {
		t.Fatalf("an episode in many files: %q", episodesOf(held))
	}
	// A file of every season there could be, and numbers that are none.
	var files []domain.Found
	for season := 1; season <= domain.CatalogueSeasonsMost+50; season++ {
		files = append(files, heldFile(series, season, 1, 1, "A series", 0, 1))
	}
	files = append(files, heldFile(series, -1, 1, 1, "A series", 0, 1), heldFile(series, domain.MaxSeason+1, 1, 1, "A series", 0, 1),
		heldFile(series, 1, 0, 0, "A series", 0, 1), heldFile(series, 1, domain.MaxEpisode+1, 0, "A series", 0, 1))
	held, _ = domain.HeldTitle(series, files)
	if len(held.Seasons) != domain.CatalogueSeasonsMost {
		t.Fatalf("%d seasons", len(held.Seasons))
	}
	for _, season := range held.Seasons {
		if season.Number < 1 || season.Number > domain.MaxSeason || len(season.Episodes) != 1 || season.Episodes[0].Number != 1 {
			t.Fatalf("a season that is none: %+v", season)
		}
	}
}

// The rules of what a press does read a held title as the catalogue's: what
// follows an episode is the next there is a file of.
func TestWhatFollowsAnEpisodeIsTheNextThereIsAFileOf(t *testing.T) {
	series := show(1)
	held, _ := domain.HeldTitle(series, []domain.Found{
		heldFile(series, 1, 1, 3, "A series", 0, 1), heldFile(series, 1, 5, 5, "A series", 0, 1), heldFile(series, 3, 2, 2, "A series", 0, 1),
	})
	for _, c := range []struct {
		season, episode int
		want            string
	}{{1, 1, "next 1.2"}, {1, 3, "next 1.5"}, {1, 5, "next 3.2"}, {3, 2, " 0.0"}} {
		after := domain.PlayAfter(held, c.season, c.episode, nextNow)
		if got := fmt.Sprintf("%s %d.%d", after.Why, after.Season, after.Episode); got != c.want {
			t.Errorf("after %d.%d: %q, want %q", c.season, c.episode, got, c.want)
		}
	}
	// The last file's episode played to its credits: the series is watched,
	// and its Play is the first episode again.
	latest := []domain.Standing{stood(series, 3, 2, domain.StandsWatched, 1)}
	known := func(domain.Title) (domain.CatalogueTitle, bool) { return held, true }
	if watched := domain.Watched(latest, known, nextNow); len(watched) != 1 || watched[0].Of.Name != "A series" {
		t.Fatalf("watched: %+v", watched)
	}
	if lines := domain.Continuing(latest, known, nextNow); len(lines) != 0 {
		t.Fatalf("to go on with: %+v", lines)
	}
	if play := domain.PlayOfSeries(held, latest, nextNow); play.Why != domain.WhyAgain || play.Season != 1 || play.Episode != 1 {
		t.Fatalf("its Play: %+v", play)
	}
	// With one more file it is to go on with, and never new: no file says a day.
	more, _ := domain.HeldTitle(series, []domain.Found{heldFile(series, 3, 2, 3, "A series", 0, 1)})
	known = func(domain.Title) (domain.CatalogueTitle, bool) { return more, true }
	lines := domain.Continuing(latest, known, nextNow)
	if len(lines) != 1 || lines[0].Why != domain.WhyNext || lines[0].Season != 3 || lines[0].Episode != 3 {
		t.Fatalf("to go on with: %+v", lines)
	}
	if watched := domain.Watched(latest, known, nextNow); len(watched) != 0 {
		t.Fatalf("watched and to go on with: %+v", watched)
	}
}
