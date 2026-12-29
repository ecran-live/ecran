package acts_test

import (
	"context"
	"errors"
	"fmt"
	"reflect"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/standin"
)

// What is feared of what a press does: a guest's device is told what the
// home has to go on with, or another guest's; asking writes something, or
// has the source asked for what the copy has; a server with no catalogue
// guesses an order of episodes; a source that fails takes away the films
// somebody left; a guest's device spends the owner's key without end.

const (
	seriesWithANewEpisode = "tt0000012"
	seriesToGoOnWith      = "tt0000022"
	seriesFinishedSoFar   = "tt0000032"
	seriesLeftInAnEpisode = "tt0046642"
)

// shownLately is a source whose series all have a second season shown these
// days: its first episode the day before the tests' clock, its second that
// day, and its third the day after.
type shownLately struct{ domain.CatalogueSource }

func (s shownLately) Title(ctx context.Context, key string, found domain.CatalogueFound, language string) (domain.CatalogueTitle, error) {
	title, err := s.CatalogueSource.Title(ctx, key, found, language)
	for i := range title.Seasons {
		if title.Seasons[i].Number == 2 {
			for j, day := range []string{"2029-12-31", "2030-01-01", "2030-01-02"} {
				title.Seasons[i].Episodes[j].Aired = day
			}
		}
	}
	return title, err
}

type nextBench struct {
	*peopleBench
	next      *acts.Next
	catalogue *acts.Catalogue
	source    *doubles.Source
	guest     string
	anas      domain.Device
}

// withNext is a home and a guest, each with a first profile, and a
// catalogue whose source asks nobody. keyed: its owner gave it a key.
func withNext(t *testing.T, on, keyed bool) *nextBench {
	t.Helper()
	p, guest, anas := withWatchers(t)
	n := &nextBench{peopleBench: p, guest: guest, anas: anas, source: &doubles.Source{Behind: shownLately{standin.Catalogue{}}}}
	keys := &doubles.CatalogueKeys{}
	n.catalogue = acts.NewCatalogue(on, p.owner, p.guests, keys, n.source, doubles.NewCopy(), p.clock, t.Logf)
	if keyed {
		if err := keys.KeepCatalogueKey(theKey, p.clock.Now()); err != nil {
			t.Fatal(err)
		}
	}
	n.next = acts.NewNext(p.watched, n.catalogue, p.clock)
	return n
}

// episodeAt is an episode as a device says it stands: watched, or left at a
// second of 1,500, so many seconds ago.
func episodeAt(imdb string, season, episode int, state string, ago int64) acts.StandingSaid {
	said := acts.StandingSaid{Kind: "series", IMDb: imdb, Season: &season, Episode: &episode, State: state, Ago: &ago}
	if state == "left" {
		said.Position, said.Length = 600, 1500
	}
	return said
}

func filmWatched(imdb string, ago int64) acts.StandingSaid {
	return acts.StandingSaid{Kind: "movie", IMDb: imdb, State: "watched", Ago: &ago}
}

const day = int64(24 * 3600)

// watching tells the home's first profile a film left, a film finished, and
// four series: one with an episode shown since its last was finished, one
// with an older episode next, one finished so far, one left in an episode.
func (n *nextBench) watching(t *testing.T, device domain.Device) {
	t.Helper()
	if err := n.watched.Tell(device, "everyone", []acts.StandingSaid{
		leftAt(theFilm, 100, 60),
		filmWatched(anotherFilm, 120),
		episodeAt(seriesWithANewEpisode, 1, 3, "watched", 5*day),
		episodeAt(seriesToGoOnWith, 1, 1, "watched", 300),
		episodeAt(seriesFinishedSoFar, 2, 2, "watched", 600),
		episodeAt(seriesLeftInAnEpisode, 2, 1, "watched", 7*day),
		episodeAt(seriesLeftInAnEpisode, 2, 2, "left", 900),
	}); err != nil {
		t.Fatal(err)
	}
}

func (n *nextBench) continuing(t *testing.T, device domain.Device) string {
	t.Helper()
	lines, err := n.next.Continuing(context.Background(), device, "everyone", "en")
	if err != nil {
		t.Fatal(err)
	}
	var out []string
	for _, line := range lines {
		one := fmt.Sprintf("%s %s", line.IMDb, line.Why)
		if line.Kind == domain.Series {
			one += fmt.Sprintf(" %d.%d", line.Season, line.Episode)
		}
		if line.Why == domain.WhyLeft {
			one += fmt.Sprintf(" at %g of %g", line.Position, line.Length)
		}
		if line.Known {
			one += " (" + line.Of.Name + ")"
		}
		out = append(out, one)
	}
	return strings.Join(out, "; ")
}

func (n *nextBench) finished(t *testing.T, device domain.Device) string {
	t.Helper()
	titles, err := n.next.Watched(context.Background(), device, "everyone", "en")
	if err != nil {
		t.Fatal(err)
	}
	var out []string
	for _, title := range titles {
		one := title.IMDb
		if title.Known {
			one += " (" + title.Of.Name + ")"
		}
		out = append(out, one)
	}
	return strings.Join(out, "; ")
}

func (n *nextBench) play(device domain.Device, kind, imdb string) (domain.NextPlay, error) {
	return n.next.Play(context.Background(), device, "everyone", acts.NextSaid{Kind: kind, IMDb: imdb})
}

func (n *nextBench) after(device domain.Device, imdb string, season, episode int) (domain.NextPlay, error) {
	return n.next.Play(context.Background(), device, "everyone", acts.NextSaid{Kind: "series", IMDb: imdb, After: true, Season: &season, Episode: &episode})
}

func TestTheServerSaysWhatAPressDoes(t *testing.T) {
	n := withNext(t, true, true)
	n.watching(t, n.home)
	// The new episode first; then by the last play. The finished film and
	// the series finished so far are not to go on with.
	want := seriesWithANewEpisode + " new 2.1 (A series, " + seriesWithANewEpisode + "); " +
		theFilm + " left at 100 of 6000 (Night of the Living Dead); " +
		seriesToGoOnWith + " next 1.2 (A series, " + seriesToGoOnWith + "); " +
		seriesLeftInAnEpisode + " left 2.2 at 600 of 1500 (Sherlock Holmes)"
	if got := n.continuing(t, n.home); got != want {
		t.Fatalf("to go on with:\n got  %s\n want %s", got, want)
	}
	if got, want := n.finished(t, n.home), anotherFilm+" (A film, "+anotherFilm+"); "+seriesFinishedSoFar+" (A series, "+seriesFinishedSoFar+")"; got != want {
		t.Fatalf("watched:\n got  %s\n want %s", got, want)
	}
	for _, c := range []struct {
		kind, imdb string
		want       domain.NextPlay
	}{
		{"series", seriesWithANewEpisode, domain.NextPlay{Why: domain.WhyNext, Season: 2, Episode: 1}},
		{"series", seriesLeftInAnEpisode, domain.NextPlay{Why: domain.WhyLeft, Season: 2, Episode: 2, Position: 600, Length: 1500}},
		{"series", seriesFinishedSoFar, domain.NextPlay{Why: domain.WhyAgain, Season: 1, Episode: 1}},
		{"series", "tt0000042", domain.NextPlay{Why: domain.WhyFirst, Season: 1, Episode: 1}},
		{"movie", theFilm, domain.NextPlay{Why: domain.WhyLeft, Position: 100, Length: 6000}},
		{"movie", anotherFilm, domain.NextPlay{Why: domain.WhyAgain}},
		{"movie", "tt0000001", domain.NextPlay{Why: domain.WhyFirst}},
	} {
		if got, err := n.play(n.home, c.kind, c.imdb); err != nil || got != c.want {
			t.Errorf("the play of %s: %+v, %v", c.imdb, got, err)
		}
	}
	// What follows an episode is the catalogue's order, whoever asks: today's
	// episode follows, tomorrow's does not.
	if got, err := n.after(n.home, seriesFinishedSoFar, 2, 1); err != nil || got != (domain.NextPlay{Why: domain.WhyNext, Season: 2, Episode: 2}) {
		t.Errorf("after an episode: %+v, %v", got, err)
	}
	if got, err := n.after(n.home, seriesFinishedSoFar, 2, 2); err != nil || got != (domain.NextPlay{}) {
		t.Errorf("after the last one shown: %+v, %v", got, err)
	}
	// The day after, that series has an episode to go on with, and is
	// watched no longer.
	n.clock.Advance(24 * time.Hour)
	if got := n.continuing(t, n.home); !strings.HasPrefix(got, seriesFinishedSoFar+" new 2.3") {
		t.Fatalf("the day after: %s", got)
	}
	if got := n.finished(t, n.home); strings.Contains(got, seriesFinishedSoFar) {
		t.Fatalf("watched, the day after: %s", got)
	}
}

func TestWhatAPressDoesIsToldOfWhoseTheDeviceIsAlone(t *testing.T) {
	n := withNext(t, true, true)
	n.watching(t, n.home)
	// Every device calls its first profile by the same id: a guest's is
	// another, and has nothing of the home's.
	if got := n.continuing(t, n.anas); got != "" {
		t.Fatalf("a guest's device is told what the home has to go on with: %s", got)
	}
	if got := n.finished(t, n.anas); got != "" {
		t.Fatalf("a guest's device is told what the home watched: %s", got)
	}
	if got, err := n.play(n.anas, "movie", theFilm); err != nil || got.Why != domain.WhyFirst {
		t.Fatalf("a guest's device is told where the home's film stands: %+v, %v", got, err)
	}
	if err := n.watched.Tell(n.anas, "everyone", []acts.StandingSaid{leftAt(anotherFilm, 7, 0)}); err != nil {
		t.Fatal(err)
	}
	if got := n.continuing(t, n.anas); !strings.HasPrefix(got, anotherFilm+" left at 7") {
		t.Fatalf("the guest's own: %s", got)
	}
	if got := n.continuing(t, n.home); strings.Contains(got, anotherFilm) {
		t.Fatalf("the home is told what a guest left: %s", got)
	}
	ctx := context.Background()
	asks := map[string]func(device domain.Device, profile, language string) error{
		"continuing": func(device domain.Device, profile, language string) error {
			_, err := n.next.Continuing(ctx, device, profile, language)
			return err
		},
		"watched": func(device domain.Device, profile, language string) error {
			_, err := n.next.Watched(ctx, device, profile, language)
			return err
		},
		"next": func(device domain.Device, profile, language string) error {
			_, err := n.next.Play(ctx, device, profile, acts.NextSaid{Kind: "movie", IMDb: theFilm, Language: language})
			return err
		},
	}
	for what, ask := range asks {
		if err := ask(n.home, "somebody-else", "en"); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("%s, of a profile that is none: %v", what, err)
		}
		if err := ask(n.home, "not a profile's id", "en"); !errors.Is(err, domain.ErrNotAProfile) {
			t.Errorf("%s, of what is no id: %v", what, err)
		}
		if err := ask(n.home, "everyone", "english"); !errors.Is(err, domain.ErrNotALanguage) {
			t.Errorf("%s, in what is no language: %v", what, err)
		}
	}
	if _, err := n.next.Play(ctx, n.home, "everyone", acts.NextSaid{Kind: "movie", IMDb: "Night of the Living Dead"}); !errors.Is(err, domain.ErrNotATitle) {
		t.Errorf("of a title by its name: %v", err)
	}
	// A guest who is let in no longer, and one who was taken back.
	n.past()
	for what, ask := range asks {
		if err := ask(n.anas, "everyone", "en"); !errors.Is(err, domain.ErrGuestOver) {
			t.Errorf("%s, after the last day: %v", what, err)
		}
	}
	if err := n.guests.TakeBack(n.token, n.guest); err != nil {
		t.Fatal(err)
	}
	for what, ask := range asks {
		if err := ask(n.anas, "everyone", "en"); !errors.Is(err, domain.ErrNotPaired) {
			t.Errorf("%s, after the guest was taken back: %v", what, err)
		}
	}
	// What is no title is not looked up for a device that is nobody's.
	if _, err := n.next.Play(ctx, n.anas, "everyone", acts.NextSaid{Kind: "movie", IMDb: "no title"}); !errors.Is(err, domain.ErrNotPaired) {
		t.Errorf("what is no title, from a device that is nobody's: %v", err)
	}
}

func TestAskingWhatAPressDoesChangesNothingAndAsksTheCopy(t *testing.T) {
	n := withNext(t, true, true)
	n.watching(t, n.home)
	before, err := n.records.Standings("", "everyone")
	if err != nil {
		t.Fatal(err)
	}
	first := n.continuing(t, n.home)
	n.finished(t, n.home)
	n.play(n.home, "series", seriesToGoOnWith)
	asked := len(n.source.Asked())
	// A finished film is asked of by nobody for the row; every other title
	// is found and asked of once.
	if asked == 0 || asked > 2*6 {
		t.Fatalf("the source was asked %d times: %v", asked, n.source.Asked())
	}
	if again := n.continuing(t, n.home); again != first {
		t.Fatalf("asked again:\n got  %s\n want %s", again, first)
	}
	n.finished(t, n.home)
	n.play(n.home, "series", seriesToGoOnWith)
	n.after(n.home, seriesToGoOnWith, 1, 1)
	if got := len(n.source.Asked()); got != asked {
		t.Fatalf("the source was asked for what the copy has: %v", n.source.Asked()[asked:])
	}
	after, err := n.records.Standings("", "everyone")
	if err != nil || !reflect.DeepEqual(before, after) {
		t.Fatalf("asking changed what is kept: %+v, %v", after, err)
	}
}

// A server with no catalogue to ask and no file of anything says what the
// places alone say, and no order of any series' episodes.
func TestAServerWithNoCatalogueSaysWhatThePlacesSayAndGuessesNothing(t *testing.T) {
	for name, n := range map[string]*nextBench{"no key": withNext(t, true, false), "switched off": withNext(t, false, true)} {
		n.watching(t, n.home)
		ctx := context.Background()
		// The film and the episode that were left, each with no name; no
		// episode that follows one.
		if got, want := n.continuing(t, n.home), theFilm+" left at 100 of 6000; "+seriesLeftInAnEpisode+" left 2.2 at 600 of 1500"; got != want {
			t.Errorf("%s, to go on with: %q", name, got)
		}
		// The film that was finished, and no series: whether one is
		// finished cannot be known.
		if got := n.finished(t, n.home); got != anotherFilm {
			t.Errorf("%s, watched: %q", name, got)
		}
		// A film's Play is what its place says; a series' has no answer.
		if got, err := n.play(n.home, "movie", theFilm); err != nil || got != (domain.NextPlay{Why: domain.WhyLeft, Position: 100, Length: 6000}) {
			t.Errorf("%s, the play of a film: %+v, %v", name, got, err)
		}
		if got, err := n.play(n.home, "series", seriesToGoOnWith); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s, the play of a series: %+v, %v", name, got, err)
		}
		if got, err := n.after(n.home, seriesToGoOnWith, 1, 1); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s, after an episode: %+v, %v", name, got, err)
		}
		// A profile that is none is none there too.
		if _, err := n.next.Continuing(ctx, n.home, "somebody-else", "en"); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("%s, of a profile that is none: %v", name, err)
		}
		if got := n.source.Asked(); len(got) != 0 {
			t.Errorf("%s: the source was asked: %v", name, got)
		}
	}
}

func TestASourceThatFailsTakesNoFilmAway(t *testing.T) {
	n := withNext(t, true, true)
	n.watching(t, n.home)
	n.source.Failing(domain.ErrCatalogueSilent)
	// What was left still goes on, without a name; what would follow an
	// episode, and whether a series is finished, cannot be known.
	if got, want := n.continuing(t, n.home), theFilm+" left at 100 of 6000; "+seriesLeftInAnEpisode+" left 2.2 at 600 of 1500"; got != want {
		t.Fatalf("to go on with, while the source fails:\n got  %s\n want %s", got, want)
	}
	if got := n.finished(t, n.home); got != anotherFilm {
		t.Fatalf("watched, while the source fails: %s", got)
	}
	if got, err := n.play(n.home, "movie", theFilm); err != nil || got.Why != domain.WhyLeft {
		t.Fatalf("a film's play, while the source fails: %+v, %v", got, err)
	}
	if _, err := n.play(n.home, "series", seriesToGoOnWith); !errors.Is(err, domain.ErrCatalogueSilent) {
		t.Fatalf("a series' play, while the source fails: %v", err)
	}
	// When it answers again, a minute later, the row is whole.
	n.source.Failing(nil)
	n.clock.Advance(domain.CatalogueAgain)
	if got := n.continuing(t, n.home); !strings.HasPrefix(got, seriesWithANewEpisode+" new 2.1") || !strings.Contains(got, "Night of the Living Dead") {
		t.Fatalf("to go on with, once the source answers: %s", got)
	}
}

func TestAGuestsAsksOfWhatAPressDoesAreCountedAtTheSource(t *testing.T) {
	n := withNext(t, true, true)
	ctx := context.Background()
	// The guest's devices spend what a guest may have the source asked.
	var refused error
	for i := 0; refused == nil && i < domain.GuestCatalogueAsks+10; i++ {
		_, refused = n.catalogue.Title(ctx, n.anas, "movie", fmt.Sprintf("tt%06d1", i), "en")
	}
	var tooMany *domain.TooMany
	if !errors.As(refused, &tooMany) {
		t.Fatalf("a guest's asks were not counted: %v", refused)
	}
	// What the copy has is told for nothing.
	if err := n.watched.Tell(n.anas, "everyone", []acts.StandingSaid{leftAt("tt0000001", 7, 0), filmWatched("tt0000011", 10)}); err != nil {
		t.Fatal(err)
	}
	if got := n.continuing(t, n.anas); got != "tt0000001 left at 7 of 6000 (A film, tt0000001)" {
		t.Fatalf("what the copy has: %s", got)
	}
	if got := n.finished(t, n.anas); got != "tt0000011 (A film, tt0000011)" {
		t.Fatalf("what the copy has, watched: %s", got)
	}
	// What the source would be asked for is not: the guest's device waits.
	asked := len(n.source.Asked())
	if err := n.watched.Tell(n.anas, "everyone", []acts.StandingSaid{leftAt("tt7777777", 7, 0), filmWatched("tt8888881", 0), episodeAt("tt9999992", 1, 1, "watched", 0)}); err != nil {
		t.Fatal(err)
	}
	if _, err := n.next.Continuing(ctx, n.anas, "everyone", "en"); !errors.As(err, &tooMany) || tooMany.Wait <= 0 {
		t.Errorf("to go on with, past what a guest may: %v", err)
	}
	if _, err := n.next.Watched(ctx, n.anas, "everyone", "en"); !errors.As(err, &tooMany) {
		t.Errorf("watched, past what a guest may: %v", err)
	}
	if _, err := n.play(n.anas, "series", "tt9999992"); !errors.As(err, &tooMany) {
		t.Errorf("a series' play, past what a guest may: %v", err)
	}
	if got := n.source.Asked()[asked:]; len(got) != 0 {
		t.Fatalf("the source was asked for a guest past what a guest may: %v", got)
	}
	// The home's devices are not counted.
	if err := n.watched.Tell(n.home, "everyone", []acts.StandingSaid{leftAt("tt7777777", 7, 0)}); err != nil {
		t.Fatal(err)
	}
	if got := n.continuing(t, n.home); got != "tt7777777 left at 7 of 6000 (A film, tt7777777)" {
		t.Fatalf("a device of the home's, meanwhile: %s", got)
	}
}
