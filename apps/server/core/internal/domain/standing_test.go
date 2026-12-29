package domain_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of where a film stands: what a device says is kept as it
// came (a second outside the film, a moment of the future); what a device
// says late takes away what another said later; a title that was forgotten
// stays named for good; a profile's places grow without end.

var (
	theFilm    = domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}}
	theEpisode = domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: 2, Episode: 5}
	noon       = time.Date(2030, 1, 5, 12, 0, 0, 0, time.UTC)
)

func ago(seconds int64) *int64 { return &seconds }

// left is the film left at a second, so long ago.
func left(t *testing.T, of domain.Asked, position float64, secondsAgo int64) domain.Standing {
	t.Helper()
	standing, err := domain.ReadStanding(of, "left", position, 6000, ago(secondsAgo), noon)
	if err != nil {
		t.Fatal(err)
	}
	return standing
}

func TestAPlaceIsHeldToItsBounds(t *testing.T) {
	longest := domain.StandingLongest.Seconds()
	for name, c := range map[string]struct {
		state            string
		position, length float64
		ago              *int64
		good             bool
	}{
		"left inside its length":             {"left", 2710.5, 5760, ago(40), true},
		"left at its last second":            {"left", 5760, 5760, ago(0), true},
		"left in the longest there is":       {"left", 1, longest, ago(0), true},
		"watched":                            {"watched", 0, 1320, ago(86400), true},
		"watched, of no known length":        {"watched", 0, 0, ago(0), true},
		"forgotten":                          {"forgotten", 0, 0, ago(3), true},
		"as long ago as may be":              {"forgotten", 0, 0, ago(int64(domain.StandingAgoMost / time.Second)), true},
		"left past its length":               {"left", 5761, 5760, ago(40), false},
		"left at no second":                  {"left", 0, 5760, ago(40), false},
		"left before its beginning":          {"left", -5, 5760, ago(40), false},
		"left with no length":                {"left", 100, 0, ago(40), false},
		"left in what is longer than any":    {"left", 100, longest + 1, ago(40), false},
		"watched with a second to go on":     {"watched", 1300, 1320, ago(40), false},
		"watched, of a length below none":    {"watched", 0, -1, ago(40), false},
		"watched in what is longer than any": {"watched", 0, longest + 1, ago(40), false},
		"forgotten with a second":            {"forgotten", 100, 0, ago(3), false},
		"forgotten with a length":            {"forgotten", 0, 5760, ago(3), false},
		"a state there is none of":           {"paused", 100, 5760, ago(3), false},
		"no state":                           {"", 100, 5760, ago(3), false},
		"not said how long ago":              {"left", 100, 5760, nil, false},
		"of the future":                      {"left", 100, 5760, ago(-1), false},
		"longer ago than may be":             {"left", 100, 5760, ago(int64(domain.StandingAgoMost/time.Second) + 1), false},
	} {
		standing, err := domain.ReadStanding(theFilm, c.state, c.position, c.length, c.ago, noon)
		if c.good != (err == nil) || (err != nil && !errors.Is(err, domain.ErrNotAStanding)) {
			t.Errorf("%s: %+v %v", name, standing, err)
		}
		if c.good && (standing.Asked != theFilm || string(standing.State) != c.state || standing.Position != c.position || standing.Length != c.length) {
			t.Errorf("%s: kept as %+v", name, standing)
		}
	}
}

// The moment is the server's own: a device says how long ago, and nothing
// it says is of the future or carries its clock.
func TestAPlacesMomentIsTheServersOwn(t *testing.T) {
	standing := left(t, theFilm, 100, 90)
	if !standing.At.Equal(noon.Add(-90 * time.Second)) {
		t.Fatalf("90 seconds ago at noon: %s", standing.At)
	}
	if now := left(t, theFilm, 100, 0); !now.At.Equal(noon) || now.At.After(noon) {
		t.Fatalf("now: %s", now.At)
	}
	// And it is told as how long ago, never before now.
	if got := standing.Ago(noon.Add(10 * time.Second)); got != 100 {
		t.Errorf("told ten seconds on: %d", got)
	}
	if got := standing.Ago(noon.Add(-time.Hour)); got != 0 {
		t.Errorf("told by a clock that went back: %d", got)
	}
}

// The later moment stands: what is said late, or twice, takes nothing newer
// away, whichever of the three it says.
func TestTheLaterMomentStands(t *testing.T) {
	var kept domain.Standings
	kept, changed := kept.Told([]domain.Standing{left(t, theFilm, 1000, 60)})
	if !changed || len(kept.All) != 1 || kept.Changes != 1 || kept.All[0].Change != 1 {
		t.Fatalf("the first: %+v", kept)
	}
	// An older word of the same film, said after: nothing changes.
	if next, changed := kept.Told([]domain.Standing{left(t, theFilm, 200, 600)}); changed || next.Changes != 1 || next.All[0].Position != 1000 {
		t.Fatalf("an older place took a newer one's: %+v", next)
	}
	// The same word again: nothing changes, and nothing is counted.
	if next, changed := kept.Told([]domain.Standing{left(t, theFilm, 1000, 60)}); changed || next.Changes != 1 {
		t.Fatalf("said twice, kept twice: %+v", next)
	}
	// A later one stands in its place, and another title beside it.
	watched, _ := domain.ReadStanding(theFilm, "watched", 0, 6000, ago(10), noon)
	kept, changed = kept.Told([]domain.Standing{watched, left(t, theEpisode, 300, 20)})
	if !changed || len(kept.All) != 2 || kept.Changes != 3 {
		t.Fatalf("a later one, and another title: %+v", kept)
	}
	// A forgotten one that is older than what is kept forgets nothing; a
	// later one does, and stays as a line.
	old, _ := domain.ReadStanding(theFilm, "forgotten", 0, 0, ago(30), noon)
	if next, changed := kept.Told([]domain.Standing{old}); changed || next.Count() != 2 {
		t.Fatalf("an older forgetting took a newer place: %+v", next)
	}
	forgotten, _ := domain.ReadStanding(theFilm, "forgotten", 0, 0, ago(0), noon)
	kept, changed = kept.Told([]domain.Standing{forgotten})
	if !changed || len(kept.All) != 2 || kept.Count() != 1 {
		t.Fatalf("forgotten: %+v", kept)
	}
	// And a play after it stands again.
	later, _ := domain.ReadStanding(theFilm, "left", 50, 6000, ago(0), noon.Add(time.Minute))
	if kept, _ = kept.Told([]domain.Standing{later}); kept.Count() != 2 {
		t.Fatalf("played again after it was forgotten: %+v", kept)
	}
}

// A profile has no more places than StandingsMost: the oldest go, by when
// they were so and not by when they were said.
func TestAProfilesPlacesHaveAMost(t *testing.T) {
	var kept domain.Standings
	episode := func(n int) domain.Asked {
		return domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: 1, Episode: n}
	}
	// The newest is said first, and the oldest last.
	for n := 1; n <= domain.StandingsMost+10; n++ {
		kept, _ = kept.Told([]domain.Standing{left(t, episode(n), 100, int64(n)*3600)})
	}
	if len(kept.All) != domain.StandingsMost {
		t.Fatalf("kept %d", len(kept.All))
	}
	for _, standing := range kept.All {
		if standing.Episode > domain.StandingsMost {
			t.Fatalf("an older one stayed, and a newer one went: episode %d", standing.Episode)
		}
	}
	for i := 1; i < len(kept.All); i++ {
		if kept.All[i].Change <= kept.All[i-1].Change {
			t.Fatal("not the first changed first")
		}
	}
}

// A place that was forgotten is said to be so for ForgottenKept, and then
// the line goes: the title is named nowhere.
func TestAForgottenPlaceGoesAfterItsTime(t *testing.T) {
	forgotten, _ := domain.ReadStanding(theFilm, "forgotten", 0, 0, ago(0), noon)
	kept, _ := domain.Standings{ID: "00112233aabbccdd"}.Told([]domain.Standing{forgotten, left(t, theEpisode, 100, 0)})
	if same, changed := kept.Swept(noon.Add(domain.ForgottenKept - time.Second)); changed || len(same.All) != 2 {
		t.Fatalf("a second before its time: %+v", same)
	}
	swept, changed := kept.Swept(noon.Add(domain.ForgottenKept))
	if !changed || len(swept.All) != 1 || swept.All[0].Asked != theEpisode {
		t.Fatalf("at its time: %+v", swept)
	}
	// The count of changes stays: a device's mark is still one of these.
	if swept.Changes != kept.Changes || swept.ID != kept.ID {
		t.Fatalf("the keeping is another after a sweep: %+v", swept)
	}
	// A place that was left, or watched, stays however old.
	if same, changed := swept.Swept(noon.Add(100 * domain.ForgottenKept)); changed || len(same.All) != 1 {
		t.Fatalf("a place that was left went by itself: %+v", same)
	}
}

// A device is told what changed since its mark, and everything where its
// mark is none of this keeping's.
func TestWhatChangedSinceAMark(t *testing.T) {
	var none domain.Standings
	if mark := none.Mark(); !domain.IsMark(mark) {
		t.Fatalf("the mark of nothing kept: %q", mark)
	}
	if changed, whole := none.Since(none.Mark()); !whole || len(changed) != 0 {
		t.Fatalf("nothing kept: %v %v", changed, whole)
	}
	kept, _ := domain.Standings{ID: "00112233aabbccdd"}.Told([]domain.Standing{left(t, theFilm, 100, 50)})
	first := kept.Mark()
	kept, _ = kept.Told([]domain.Standing{left(t, theEpisode, 100, 40), left(t, theFilm, 200, 30)})
	if !domain.IsMark(first) || !domain.IsMark(kept.Mark()) || first == kept.Mark() {
		t.Fatalf("the marks: %q %q", first, kept.Mark())
	}
	changed, whole := kept.Since(first)
	if whole || len(changed) != 2 || changed[0].Asked != theEpisode || changed[1].Position != 200 {
		t.Fatalf("since the first: %+v %v", changed, whole)
	}
	if changed, whole := kept.Since(kept.Mark()); whole || len(changed) != 0 {
		t.Fatalf("since now: %+v %v", changed, whole)
	}
	for name, mark := range map[string]string{
		"no mark":                         "",
		"the mark of nothing kept":        none.Mark(),
		"another keeping's":               "ffeeddccbbaa0099-1",
		"a change these have not come to": fmt.Sprintf("%s-%d", kept.ID, kept.Changes+1),
		"no count":                        kept.ID + "-",
		"a count that is no number":       kept.ID + "-x",
	} {
		if changed, whole := kept.Since(mark); !whole || len(changed) != 2 {
			t.Errorf("%s: %d places, whole %v", name, len(changed), whole)
		}
	}
	for mark, is := range map[string]bool{
		"0": true, kept.Mark(): true, "a-b-9": true,
		"": false, "A": false, "a b": false, "a/b": false, "../x": false, strings.Repeat("a", 65): false, strings.Repeat("a", 64): true,
	} {
		if domain.IsMark(mark) != is {
			t.Errorf("%q a mark: %v", mark, !is)
		}
	}
}
