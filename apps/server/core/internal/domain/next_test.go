package domain_test

import (
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of what a press does: two devices of one person show
// another row; a film that was finished is offered to go on with, or a
// series is offered an episode that was not shown yet; a title is both to go
// on with and watched; a place that was forgotten still says where somebody
// is; a series with hundreds of places has the catalogue asked without end.

var nextNow = time.Date(2030, 3, 10, 12, 0, 0, 0, time.UTC)

func film(n int) domain.Title {
	return domain.Title{Kind: domain.Movie, IMDb: fmt.Sprintf("tt%07d", n)}
}

func show(n int) domain.Title {
	return domain.Title{Kind: domain.Series, IMDb: fmt.Sprintf("tt%07d", 9000+n)}
}

// stood is a place: of a film, or of an episode, so many hours ago.
func stood(title domain.Title, season, episode int, state domain.StandingState, hoursAgo int) domain.Standing {
	place := domain.Standing{Asked: domain.Asked{Title: title, Season: season, Episode: episode}, State: state, At: nextNow.Add(-time.Duration(hoursAgo) * time.Hour)}
	if state == domain.StandsLeft {
		place.Position, place.Length = 600, 1500
	}
	return place
}

// listing is a series as the catalogue says it: seasons of episodes, each
// with the day it was first shown, written "season:day day day".
func listing(title domain.Title, seasons ...string) domain.CatalogueTitle {
	of := domain.CatalogueTitle{CatalogueFound: domain.CatalogueFound{Title: title, Name: "A series"}}
	for _, written := range seasons {
		number, days, _ := strings.Cut(written, ":")
		season := domain.CatalogueSeason{}
		fmt.Sscan(number, &season.Number)
		for i, day := range strings.Fields(days) {
			if day == "-" {
				day = ""
			}
			season.Episodes = append(season.Episodes, domain.CatalogueEpisode{Number: i + 1, Aired: day})
		}
		of.Seasons = append(of.Seasons, season)
	}
	return of
}

func knowing(titles ...domain.CatalogueTitle) domain.CatalogueKnown {
	return func(title domain.Title) (domain.CatalogueTitle, bool) {
		for _, of := range titles {
			if of.Title == title {
				return of, true
			}
		}
		return domain.CatalogueTitle{}, false
	}
}

func said(lines []domain.ContinuingLine) string {
	var out []string
	for _, line := range lines {
		one := line.IMDb[len(line.IMDb)-4:] + " " + string(line.Why)
		if line.Kind == domain.Series {
			one += fmt.Sprintf(" %d.%d", line.Season, line.Episode)
		}
		out = append(out, one)
	}
	return strings.Join(out, ", ")
}

func TestOfATitleItsLastPlayAloneSaysWhereItsViewerIs(t *testing.T) {
	places := domain.Standings{All: []domain.Standing{
		stood(show(1), 1, 1, domain.StandsWatched, 50),
		stood(show(1), 1, 2, domain.StandsLeft, 20),
		stood(show(1), 1, 3, domain.StandsForgotten, 1),
		stood(film(1), 0, 0, domain.StandsWatched, 30),
		stood(film(2), 0, 0, domain.StandsForgotten, 2),
		stood(film(3), 0, 0, domain.StandsLeft, 5),
	}}
	latest := places.Latest()
	if len(latest) != 3 || latest[0].Title != film(3) || latest[1].Title != show(1) || latest[1].Episode != 2 || latest[2].Title != film(1) {
		t.Fatalf("the last plays: %+v", latest)
	}
	// The same places in another order say the same.
	places.All[0], places.All[5] = places.All[5], places.All[0]
	if again := places.Latest(); fmt.Sprint(again) != fmt.Sprint(latest) {
		t.Fatalf("in another order: %+v", again)
	}
}

func TestWhatThereIsToGoOnWith(t *testing.T) {
	// Season 2 of the first series began after its first season was
	// finished; the second series' next episode was shown before; the
	// third's is not shown yet; the fourth has no episode after.
	catalogue := knowing(
		listing(show(1), "1:2029-01-01 2029-01-08", "2:2030-03-09 2030-03-16", "0:2029-06-01"),
		listing(show(2), "1:2029-01-01 2029-01-08 2029-01-15"),
		listing(show(3), "1:2030-03-01 2030-03-11"),
		listing(show(4), "1:2029-01-01"),
		listing(show(5), "1:2029-01-01 -"),
		listing(show(6), "1:2029-01-01 2030-03-10"),
	)
	latest := domain.Standings{All: []domain.Standing{
		stood(film(1), 0, 0, domain.StandsLeft, 1),
		stood(film(2), 0, 0, domain.StandsWatched, 2),
		stood(show(1), 1, 2, domain.StandsWatched, 24*30),
		stood(show(2), 1, 2, domain.StandsWatched, 3),
		stood(show(3), 1, 1, domain.StandsWatched, 4),
		stood(show(4), 1, 1, domain.StandsWatched, 5),
		stood(show(5), 1, 1, domain.StandsWatched, 6),
		stood(show(6), 1, 1, domain.StandsWatched, 24*3),
		stood(show(7), 1, 1, domain.StandsWatched, 7),
		stood(show(7), 1, 2, domain.StandsLeft, 8),
		stood(show(1), 0, 1, domain.StandsLeft, 24*40),
		stood(film(3), 0, 0, domain.StandsLeft, 9),
	}}.Latest()
	got := said(domain.Continuing(latest, catalogue, nextNow))
	// The new ones first, the one shown last first; then by the last play.
	// A finished film, a series whose next episode is not shown yet, one
	// with none after, and one the catalogue says nothing of, are not here.
	want := "9006 new 1.2, 9001 new 2.1, 0001 left, 9002 next 1.3, 9005 next 1.2, 0003 left"
	if got != want {
		t.Fatalf("to go on with:\n got  %s\n want %s", got, want)
	}
	// An episode shown on the day the one before it was finished is not new.
	sameDay := []domain.Standing{stood(show(6), 1, 1, domain.StandsWatched, 1)}
	if got := said(domain.Continuing(sameDay, catalogue, nextNow)); got != "9006 next 1.2" {
		t.Fatalf("shown the same day: %s", got)
	}
	// A special leads nowhere, and what the catalogue does not know of a
	// title that was left still goes on.
	special := []domain.Standing{stood(show(1), 0, 1, domain.StandsWatched, 1), stood(show(8), 3, 4, domain.StandsLeft, 2)}
	lines := domain.Continuing(special, catalogue, nextNow)
	if said(lines) != "9008 left 3.4" || lines[0].Known || lines[0].Position != 600 || lines[0].Length != 1500 {
		t.Fatalf("a special, and a title unknown: %s %+v", said(lines), lines)
	}
}

func TestTheLinesAndTheAsksAreBounded(t *testing.T) {
	var places []domain.Standing
	var known []domain.CatalogueTitle
	for n := 1; n <= 60; n++ {
		places = append(places, stood(show(n), 1, 1, domain.StandsWatched, n), stood(film(n), 0, 0, domain.StandsWatched, 100+n))
		days := "1:2029-01-01 2029-01-08"
		if n == 45 {
			// A new episode, of a series that is not among the thirty
			// played last: were it looked at, it would lead.
			days = "1:2029-01-01 2030-03-09"
		}
		known = append(known, listing(show(n), days))
	}
	latest := domain.Standings{All: places}.Latest()
	asks := domain.ContinuingAsks(latest)
	if len(asks) != domain.ContinuingLooked || asks[0] != show(1) {
		t.Fatalf("%d titles are asked of", len(asks))
	}
	lines := domain.Continuing(latest, knowing(known...), nextNow)
	if len(lines) != domain.ContinuingMost || lines[0].Title != show(1) || lines[11].Title != show(12) {
		t.Fatalf("%d lines: %s", len(lines), said(lines))
	}
	// A finished film is asked of by nobody for the row.
	films := domain.Standings{All: []domain.Standing{stood(film(1), 0, 0, domain.StandsWatched, 1), stood(film(2), 0, 0, domain.StandsLeft, 2)}}.Latest()
	if asks := domain.ContinuingAsks(films); len(asks) != 1 || asks[0] != film(2) {
		t.Fatalf("asked of: %v", asks)
	}
	var many []domain.Standing
	for n := 1; n <= 150; n++ {
		many = append(many, stood(film(n), 0, 0, domain.StandsWatched, n))
	}
	finished := domain.Standings{All: many}.Latest()
	if asks, told := domain.WatchedAsks(finished), domain.Watched(finished, knowing(), nextNow); len(asks) != domain.WatchedMost || len(told) != domain.WatchedMost || told[0].Title != film(1) {
		t.Fatalf("%d asked of, %d told", len(asks), len(told))
	}
}

func TestWhatATitlesPlayMeans(t *testing.T) {
	of := listing(show(1), "0:2029-06-01", "2:2030-03-09 2030-03-16", "1:2029-01-01 2029-01-08")
	play := func(places ...domain.Standing) string {
		next := domain.PlayOfSeries(of, domain.Standings{All: places}.Latest(), nextNow)
		return fmt.Sprintf("%s %d.%d %v/%v", next.Why, next.Season, next.Episode, next.Position, next.Length)
	}
	for _, c := range []struct {
		what   string
		places []domain.Standing
		want   string
	}{
		{"nothing played", nil, "first 1.1 0/0"},
		{"an episode left", []domain.Standing{stood(show(1), 1, 2, domain.StandsLeft, 1), stood(show(1), 1, 1, domain.StandsWatched, 2)}, "left 1.2 600/1500"},
		{"one finished, the next of its season", []domain.Standing{stood(show(1), 1, 1, domain.StandsWatched, 1)}, "next 1.2 0/0"},
		{"a season finished, the first of the next", []domain.Standing{stood(show(1), 1, 2, domain.StandsWatched, 1)}, "next 2.1 0/0"},
		{"the last one shown finished, though another is listed", []domain.Standing{stood(show(1), 2, 1, domain.StandsWatched, 1)}, "again 1.1 0/0"},
		{"an episode the catalogue does not list", []domain.Standing{stood(show(1), 7, 1, domain.StandsLeft, 1)}, "first 1.1 0/0"},
		{"a special left", []domain.Standing{stood(show(1), 0, 1, domain.StandsLeft, 1)}, "left 0.1 600/1500"},
		{"another series' play", []domain.Standing{stood(show(2), 1, 2, domain.StandsLeft, 1)}, "first 1.1 0/0"},
		{"a play that was forgotten", []domain.Standing{stood(show(1), 1, 2, domain.StandsForgotten, 1)}, "first 1.1 0/0"},
	} {
		if got := play(c.places...); got != c.want {
			t.Errorf("%s: %s, and not %s", c.what, got, c.want)
		}
	}
	if next := domain.PlayOfSeries(listing(show(3)), nil, nextNow); next != (domain.NextPlay{}) {
		t.Errorf("a series with no episode: %+v", next)
	}
	if next := domain.PlayOfSeries(listing(show(3), "0:2029-06-01"), nil, nextNow); next.Why != domain.WhyFirst || next.Season != 0 || next.Episode != 1 {
		t.Errorf("a series of specials alone: %+v", next)
	}
	// A film: left, watched, or neither.
	for _, c := range []struct {
		places []domain.Standing
		want   domain.NextPlay
	}{
		{nil, domain.NextPlay{Why: domain.WhyFirst}},
		{[]domain.Standing{stood(film(1), 0, 0, domain.StandsLeft, 1)}, domain.NextPlay{Why: domain.WhyLeft, Position: 600, Length: 1500}},
		{[]domain.Standing{stood(film(1), 0, 0, domain.StandsWatched, 1)}, domain.NextPlay{Why: domain.WhyAgain}},
		{[]domain.Standing{stood(film(1), 0, 0, domain.StandsForgotten, 1), stood(film(2), 0, 0, domain.StandsLeft, 1)}, domain.NextPlay{Why: domain.WhyFirst}},
	} {
		if got := domain.PlayOfFilm(film(1), domain.Standings{All: c.places}.Latest()); got != c.want {
			t.Errorf("a film: %+v, and not %+v", got, c.want)
		}
	}
}

func TestWhatFollowsAnEpisode(t *testing.T) {
	of := listing(show(1), "0:2029-06-01 2029-06-02", "1:2029-01-01 2029-01-08", "3:2030-03-10 2030-03-11 -", "5:")
	for _, c := range []struct {
		season, episode int
		want            string
	}{
		{1, 1, "next 1.2"},
		{1, 2, "next 3.1"}, // the season after, though no season 2 is listed, shown today
		{3, 1, " 0.0"},     // tomorrow's
		{3, 2, "next 3.3"}, // one with no day is taken as shown
		{3, 3, " 0.0"},     // the season after has no episode
		{0, 1, " 0.0"},     // a special leads nowhere
		{9, 9, " 0.0"},     // an episode nobody lists
	} {
		next := domain.PlayAfter(of, c.season, c.episode, nextNow)
		if got := fmt.Sprintf("%s %d.%d", next.Why, next.Season, next.Episode); got != c.want {
			t.Errorf("after %d.%d: %q, and not %q", c.season, c.episode, got, c.want)
		}
	}
	// A day is the day where the server is: an hour before midnight there
	// tomorrow's episode is not shown, though it is tomorrow elsewhere.
	west := time.FixedZone("west", -8*3600)
	evening := time.Date(2030, 3, 10, 23, 0, 0, 0, west)
	if next := domain.PlayAfter(of, 3, 1, evening); next.Why != "" {
		t.Errorf("an hour before midnight where the server is: %+v", next)
	}
	if next := domain.PlayAfter(of, 3, 1, evening.Add(2*time.Hour)); next.Why != domain.WhyNext {
		t.Errorf("an hour after midnight where the server is: %+v", next)
	}
}

func TestWhatWasWatchedIsNeverAlsoToGoOnWith(t *testing.T) {
	catalogue := knowing(
		listing(show(1), "1:2029-01-01 2029-01-08"),
		listing(show(2), "1:2029-01-01 2029-01-08", "2:2030-06-01"),
		listing(show(3), "1:2029-01-01 2029-01-08"),
		listing(show(4), "1:2029-01-01", "0:2029-02-01"),
		listing(show(5), "1:2029-01-01"),
	)
	latest := domain.Standings{All: []domain.Standing{
		stood(film(1), 0, 0, domain.StandsWatched, 3),
		stood(film(2), 0, 0, domain.StandsLeft, 1),
		stood(film(3), 0, 0, domain.StandsWatched, 9),
		stood(show(1), 1, 2, domain.StandsWatched, 2),  // its last episode: finished
		stood(show(2), 1, 2, domain.StandsWatched, 4),  // the next is not shown yet: finished so far
		stood(show(3), 1, 1, domain.StandsWatched, 5),  // one is left to watch
		stood(show(4), 0, 1, domain.StandsWatched, 6),  // a special is nobody's last episode
		stood(show(5), 4, 4, domain.StandsWatched, 7),  // an episode the catalogue does not list
		stood(show(6), 1, 1, domain.StandsWatched, 8),  // a series the catalogue says nothing of
		stood(show(1), 1, 1, domain.StandsWatched, 20), // an older play of a series
	}}.Latest()
	var got []string
	watched := domain.Watched(latest, catalogue, nextNow)
	for _, title := range watched {
		got = append(got, title.IMDb[len(title.IMDb)-4:])
	}
	if want := "9001, 0001, 9002, 0003"; strings.Join(got, ", ") != want {
		t.Fatalf("watched: %v, and not %s", got, want)
	}
	if watched[0].Of.Name != "A series" || !watched[0].Known || watched[1].Known {
		t.Fatalf("what the catalogue says of them: %+v", watched[:2])
	}
	going := map[domain.Title]bool{}
	for _, line := range domain.Continuing(latest, catalogue, nextNow) {
		going[line.Title] = true
	}
	for _, title := range watched {
		if going[title.Title] {
			t.Errorf("%s is watched and to go on with", title.IMDb)
		}
	}
	if !going[show(3)] || !going[film(2)] {
		t.Fatalf("to go on with: %v", going)
	}
}

func TestWhatADeviceAsksOfWhatPlaysNextIsHeld(t *testing.T) {
	one, three, nought, far := 1, 3, 0, 100000
	if asked, err := domain.ReadNextAsked("series", "tt0046642", true, &one, &three); err != nil || !asked.After || asked.Season != 1 || asked.Episode != 3 || asked.Kind != domain.Series {
		t.Fatalf("after an episode: %+v, %v", asked, err)
	}
	if asked, err := domain.ReadNextAsked("series", "tt0046642", true, &nought, &one); err != nil || asked.Season != 0 {
		t.Fatalf("after a special: %+v, %v", asked, err)
	}
	if asked, err := domain.ReadNextAsked("movie", "tt0063350", false, nil, nil); err != nil || asked.After || asked.Kind != domain.Movie {
		t.Fatalf("a film: %+v, %v", asked, err)
	}
	for what, read := range map[string]func() (domain.NextAsked, error){
		"after a film": func() (domain.NextAsked, error) {
			return domain.ReadNextAsked("movie", "tt0063350", true, &one, &three)
		},
		"after no episode": func() (domain.NextAsked, error) { return domain.ReadNextAsked("series", "tt0046642", true, &one, nil) },
		"after episode nought": func() (domain.NextAsked, error) {
			return domain.ReadNextAsked("series", "tt0046642", true, &one, &nought)
		},
		"after an episode too far": func() (domain.NextAsked, error) { return domain.ReadNextAsked("series", "tt0046642", true, &one, &far) },
		"an episode with no after": func() (domain.NextAsked, error) {
			return domain.ReadNextAsked("series", "tt0046642", false, &one, &three)
		},
		"a title by its name": func() (domain.NextAsked, error) {
			return domain.ReadNextAsked("series", "Sherlock Holmes", false, nil, nil)
		},
		"a kind the server knows no": func() (domain.NextAsked, error) { return domain.ReadNextAsked("channel", "tt0046642", false, nil, nil) },
	} {
		if _, err := read(); err != domain.ErrNotATitle {
			t.Errorf("%s: %v", what, err)
		}
	}
}
