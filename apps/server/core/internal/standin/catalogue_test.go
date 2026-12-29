package standin

import (
	"context"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// The days a series' episodes were first shown, a season a line.
func days(t *testing.T, c Catalogue, imdb string) [][]string {
	t.Helper()
	found, err := c.Found(context.Background(), "a-key", imdb)
	if err != nil {
		t.Fatal(err)
	}
	title, err := c.Title(context.Background(), "a-key", found, "en")
	if err != nil {
		t.Fatal(err)
	}
	if title.Kind != domain.Series {
		t.Fatalf("%s is no series", imdb)
	}
	var said [][]string
	for _, season := range title.Seasons {
		var one []string
		for _, episode := range season.Episodes {
			one = append(one, episode.Aired)
		}
		said = append(said, one)
	}
	return said
}

func TestOneSeriesIsStillBeingShownAndEveryOtherWasShownLongAgo(t *testing.T) {
	// Late on the last day of a month, where the stand-in is: the days are
	// that place's, and tomorrow is another month's.
	place := time.FixedZone("a place", 3*3600)
	c := Catalogue{Now: func() time.Time { return time.Date(2031, 1, 31, 23, 30, 0, 0, place) }}

	going := days(t, c, SeriesGoingOn)
	if len(going) != 2 || len(going[0]) != 3 || len(going[1]) != 3 {
		t.Fatalf("the series that goes on has %v", going)
	}
	if want := []string{"1954-10-01", "1954-10-02", "1954-10-03"}; !equal(going[0], want) {
		t.Errorf("its first season was shown %v, not long ago: %v", going[0], want)
	}
	if want := []string{"2031-01-30", "2031-01-31", "2031-02-01"}; !equal(going[1], want) {
		t.Errorf("its second season is shown %v, not yesterday, today and tomorrow: %v", going[1], want)
	}

	for _, imdb := range []string{standinSeries, "tt0000042"} {
		for _, season := range days(t, c, imdb) {
			for _, day := range season {
				if day >= "1956" {
					t.Errorf("%s has an episode shown %s: only one series goes on", imdb, day)
				}
			}
		}
	}
	if found, err := c.Found(context.Background(), "a-key", SeriesGoingOn); err != nil || found.Name != "A series that goes on" {
		t.Errorf("the series that goes on is called %q, %v", found.Name, err)
	}
}

func TestWithNoClockHandedInTheDaysAreTheMachines(t *testing.T) {
	before := time.Now().AddDate(0, 0, -1).Format("2006-01-02")
	second := days(t, Catalogue{}, SeriesGoingOn)[1]
	after := time.Now().AddDate(0, 0, -1).Format("2006-01-02")
	if second[0] != before && second[0] != after {
		t.Errorf("its second season began %s, not yesterday (%s)", second[0], after)
	}
}

func equal(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}
