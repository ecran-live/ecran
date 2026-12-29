package acts_test

import (
	"errors"
	"fmt"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// What is feared of where a person's films stand: a guest's device is told
// what the home watched, or another guest; a device of a guest who is let in
// no longer still tells and is told; what a device says late takes away what
// another said later; a guest has the server write without end; what was
// forgotten stays named for good; what is kept of somebody outlives them;
// the owner is told what anybody watched.

const theFilm, anotherFilm = "tt0063350", "tt0025316"

// leftAt is a film left at a second of 6,000, so many seconds ago.
func leftAt(imdb string, position float64, ago int64) acts.StandingSaid {
	return acts.StandingSaid{Kind: "movie", IMDb: imdb, State: "left", Position: position, Length: 6000, Ago: &ago}
}

func forgotten(imdb string) acts.StandingSaid {
	ago := int64(0)
	return acts.StandingSaid{Kind: "movie", IMDb: imdb, State: "forgotten", Ago: &ago}
}

// withWatchers is a home and a guest, each with a first profile.
func withWatchers(t *testing.T) (p *peopleBench, guest string, anas domain.Device) {
	t.Helper()
	p = withPeople(t)
	guest, anas = p.guest(t, "Ana")
	if err := errors.Join(p.people.Keep(p.home, said("everyone", "The home")), p.people.Keep(anas, said("everyone", "Ana's"))); err != nil {
		t.Fatal(err)
	}
	return p, guest, anas
}

// stands is what a device is told of a profile's places, with no mark: each
// as its title, its state and its second.
func (p *peopleBench) stands(t *testing.T, device domain.Device, profile string) string {
	t.Helper()
	since, err := p.watched.Since(device, profile, "")
	if err != nil {
		t.Fatal(err)
	}
	if !since.Whole {
		t.Fatal("asked with no mark, and not told everything")
	}
	var all []string
	for _, standing := range since.Changed {
		all = append(all, fmt.Sprintf("%s %s %g", standing.IMDb, standing.State, standing.Position))
	}
	return strings.Join(all, ", ")
}

// A device tells, and is told, the places of a profile of whose it is, and
// of no other: every device calls its first profile by the same id.
func TestADeviceTellsAndIsToldThePlacesOfWhoseItIsAlone(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 1000, 0)}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(anotherFilm, 20, 0)})); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone") + " / " + p.stands(t, anas, "everyone"); got != theFilm+" left 1000 / "+anotherFilm+" left 20" {
		t.Fatalf("each their own: %s", got)
	}
	// Another device of the home's is told what the first said.
	second := p.deviceOf(t, "", "the-homes-second")
	if got := p.stands(t, second, "everyone"); got != theFilm+" left 1000" {
		t.Fatalf("the home's second device: %s", got)
	}
	// A profile that is none of whose the device is: the home's second
	// profile is none of the guest's, and one nobody made is nobody's.
	if err := p.people.Keep(p.home, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		device  domain.Device
		profile string
	}{{anas, "second"}, {p.home, "nobody"}, {anas, "nobody"}} {
		if err := p.watched.Tell(c.device, c.profile, []acts.StandingSaid{leftAt(theFilm, 5, 0)}); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("told of %s: %v", c.profile, err)
		}
		if _, err := p.watched.Since(c.device, c.profile, ""); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("asked of %s: %v", c.profile, err)
		}
	}
	if kept, _ := p.records.StandingsKept(); len(kept) != 2 || !slices.Contains(kept, domain.StandingsOf{Guest: guest, Profile: "everyone"}) {
		t.Fatalf("kept of: %+v", kept)
	}
}

// What a device says of a place is held before anything is kept, and one
// that is none keeps nothing of what came with it.
func TestWhatADeviceSaysOfAPlaceIsHeld(t *testing.T) {
	p, _, _ := withWatchers(t)
	good := leftAt(theFilm, 100, 0)
	many := make([]acts.StandingSaid, domain.StandingsToldMost+1)
	for i := range many {
		many[i] = leftAt(fmt.Sprintf("tt00%05d", i+1), 100, 0)
	}
	season := 1
	for name, said := range map[string][]acts.StandingSaid{
		"none":                             {},
		"more than are told at once":       many,
		"past its length":                  {good, leftAt(theFilm, 6001, 0)},
		"of the future":                    {good, leftAt(theFilm, 100, -5)},
		"not said how long ago":            {good, {Kind: "movie", IMDb: theFilm, State: "left", Position: 100, Length: 6000}},
		"a state there is none of":         {good, {Kind: "movie", IMDb: theFilm, State: "paused", Position: 100, Length: 6000, Ago: good.Ago}},
		"a title that is none":             {good, leftAt("the-film", 100, 0)},
		"an episode with half its numbers": {good, {Kind: "series", IMDb: theFilm, Season: &season, State: "watched", Ago: good.Ago}},
	} {
		if err := p.watched.Tell(p.home, "everyone", said); !errors.Is(err, domain.ErrNotAStanding) {
			t.Errorf("%s: %v", name, err)
		}
	}
	if kept, _ := p.records.StandingsKept(); len(kept) != 0 {
		t.Fatalf("something of what was refused is kept: %+v", kept)
	}
	if err := p.watched.Tell(p.home, "every/one", []acts.StandingSaid{good}); !errors.Is(err, domain.ErrNotAProfile) {
		t.Errorf("a profile's id that is a path: %v", err)
	}
	for _, mark := range []string{"A", "../x", strings.Repeat("a", 65), "a b"} {
		if _, err := p.watched.Since(p.home, "everyone", mark); !errors.Is(err, domain.ErrNotAMark) {
			t.Errorf("a mark %q: %v", mark, err)
		}
	}
	// As many as are told at once are kept.
	if err := p.watched.Tell(p.home, "everyone", many[:domain.StandingsToldMost]); err != nil {
		t.Fatal(err)
	}
	if since, _ := p.watched.Since(p.home, "everyone", ""); len(since.Changed) != domain.StandingsToldMost {
		t.Fatalf("kept %d", len(since.Changed))
	}
}

// The later moment stands between two devices, and the moment is the
// server's own: a device says how long ago, whatever its clock says.
func TestTheLaterMomentStandsBetweenTwoDevices(t *testing.T) {
	p, _, _ := withWatchers(t)
	second := p.deviceOf(t, "", "the-homes-second")
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 1000, 0)}); err != nil {
		t.Fatal(err)
	}
	first, err := p.watched.Since(second, "everyone", "")
	if err != nil || len(first.Changed) != 1 {
		t.Fatalf("%+v %v", first, err)
	}
	p.clock.Advance(10 * time.Minute)
	// The second device says what it knew from an hour ago: it is older
	// than what the first said ten minutes ago, and changes nothing.
	if err := p.watched.Tell(second, "everyone", []acts.StandingSaid{leftAt(theFilm, 200, 3600)}); err != nil {
		t.Fatal(err)
	}
	since, _ := p.watched.Since(second, "everyone", first.Mark)
	if len(since.Changed) != 0 || since.Whole || since.Mark != first.Mark {
		t.Fatalf("an older place took a newer one's: %+v", since)
	}
	if got := p.stands(t, p.home, "everyone"); got != theFilm+" left 1000" {
		t.Fatalf("after it: %s", got)
	}
	// What it is told is how long ago, by the server's clock.
	all, _ := p.watched.Since(second, "everyone", "")
	if ago := all.Changed[0].Ago(all.Now); ago != 600 {
		t.Fatalf("told ten minutes on: %d seconds ago", ago)
	}
	// It plays on, and its place now stands on both: the first is told what
	// changed since its mark and no more.
	if err := p.watched.Tell(second, "everyone", []acts.StandingSaid{leftAt(theFilm, 1500, 0), leftAt(anotherFilm, 30, 5)}); err != nil {
		t.Fatal(err)
	}
	since, _ = p.watched.Since(p.home, "everyone", first.Mark)
	if len(since.Changed) != 2 || since.Whole || since.Changed[0].Position != 1500 || since.Mark == first.Mark {
		t.Fatalf("since the first mark: %+v", since)
	}
	if again, _ := p.watched.Since(p.home, "everyone", since.Mark); len(again.Changed) != 0 || again.Whole || again.Mark != since.Mark {
		t.Fatalf("a look where nothing changed: %+v", again)
	}
}

// A guest's device is held at every use: after their last day it tells and
// is told nothing, and a guest who is taken back takes along what was kept
// of them, at once.
func TestAGuestWhoIsLetInNoLongerTellsAndIsToldNothing(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0)}),
		p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 900, 0)})); err != nil {
		t.Fatal(err)
	}
	p.past()
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 200, 0)}); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("told after the last day: %v", err)
	}
	if _, err := p.watched.Since(anas, "everyone", ""); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("asked after the last day: %v", err)
	}
	if kept, _ := p.records.Standings(guest, "everyone"); len(kept.All) != 1 || kept.All[0].Position != 100 {
		t.Fatalf("kept, after the last day: %+v", kept)
	}
	if err := p.guests.TakeBack(p.token, guest); err != nil {
		t.Fatal(err)
	}
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 200, 0)}); !errors.Is(err, domain.ErrNotPaired) {
		t.Errorf("told after the guest was taken back: %v", err)
	}
	if _, err := p.watched.Since(anas, "everyone", ""); !errors.Is(err, domain.ErrNotPaired) {
		t.Errorf("asked after the guest was taken back: %v", err)
	}
	if kept, _ := p.records.StandingsKept(); !slices.Equal(kept, []domain.StandingsOf{{Profile: "everyone"}}) {
		t.Fatalf("left of a guest who was taken back: %+v", kept)
	}
}

// A guest's tells are counted, and the home's are not: every tell is a
// write.
func TestAGuestsTellsAreCounted(t *testing.T) {
	p, _, anas := withWatchers(t)
	for i := range domain.StandingTells {
		// Each a second later than the one before: the test's clock stands.
		if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, float64(i+1), int64(domain.StandingTells-i))}); err != nil {
			t.Fatalf("the %d.: %v", i+1, err)
		}
		// What is refused as no place is no write, and is not counted.
		if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 7000, 0)}); !errors.Is(err, domain.ErrNotAStanding) {
			t.Fatal(err)
		}
	}
	var wait *domain.TooMany
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 5000, 0)}); !errors.As(err, &wait) || wait.Wait <= 0 || wait.Wait > domain.StandingTellEvery {
		t.Fatalf("one more than a guest may: %v", err)
	}
	if got := p.stands(t, anas, "everyone"); got != fmt.Sprintf("%s left %d", theFilm, domain.StandingTells) {
		t.Fatalf("what was told past the count was kept: %s", got)
	}
	// Asking is no write, and the home is not kept waiting by a guest.
	for i := range 2 * domain.StandingTells {
		if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, float64(i+1), 0)}); err != nil {
			t.Fatalf("the home's %d.: %v", i+1, err)
		}
	}
	// One is given back now and again.
	p.clock.Advance(domain.StandingTellEvery)
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 5000, 0)}); err != nil {
		t.Fatalf("after one was given back: %v", err)
	}
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 5001, 0)}); !errors.As(err, &wait) {
		t.Fatalf("a second one, with one given back: %v", err)
	}
}

// A place that was forgotten is said to be so to every device that asks
// for ForgottenKept, and then the line goes from what is kept: the title is
// named nowhere.
func TestAPlaceThatWasForgottenIsSaidSoForItsTime(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0), leftAt(anotherFilm, 50, 0)}); err != nil {
		t.Fatal(err)
	}
	p.clock.Advance(time.Minute)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{forgotten(theFilm)}); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone"); got != anotherFilm+" left 50, "+theFilm+" forgotten 0" {
		t.Fatalf("after it was forgotten: %s", got)
	}
	p.clock.Advance(domain.ForgottenKept - time.Second)
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone"); !strings.Contains(got, theFilm+" forgotten") {
		t.Fatalf("a second before its time: %s", got)
	}
	// From the moment its time is over no device is told of it, whether it
	// was taken out yet or not; and then it is taken out.
	p.clock.Advance(time.Second)
	if got := p.stands(t, p.home, "everyone"); got != anotherFilm+" left 50" {
		t.Fatalf("at its time: %s", got)
	}
	if kept, _ := p.records.Standings("", "everyone"); len(kept.All) != 2 {
		t.Fatal("asking changed what is kept")
	}
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	kept, _ := p.records.Standings("", "everyone")
	if len(kept.All) != 1 || kept.All[0].IMDb != anotherFilm {
		t.Fatalf("left after its time: %+v", kept)
	}
}

// A profile that goes takes its places along, whoever takes it out, and one
// that is made again under its id begins with none.
func TestAProfileThatGoesTakesItsPlacesAlong(t *testing.T) {
	p, guest, anas := withWatchers(t)
	stays, ions := p.guest(t, "Ion")
	if err := errors.Join(p.people.Keep(p.home, said("second", "Maria")), p.people.Keep(ions, said("everyone", "Ion's"))); err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		device  domain.Device
		profile string
	}{{p.home, "everyone"}, {p.home, "second"}, {anas, "everyone"}, {ions, "everyone"}} {
		if err := p.watched.Tell(c.device, c.profile, []acts.StandingSaid{leftAt(theFilm, 100, 0)}); err != nil {
			t.Fatal(err)
		}
	}
	keptOf := func() string {
		kept, _ := p.records.StandingsKept()
		var all []string
		for _, of := range kept {
			all = append(all, strings.Replace(strings.Replace(of.Guest, guest, "ana", 1), stays, "ion", 1)+"/"+of.Profile)
		}
		slices.Sort(all)
		return strings.Join(all, " ")
	}
	// A device takes one out.
	if err := p.people.Remove(p.home, "second"); err != nil {
		t.Fatal(err)
	}
	if got := keptOf(); got != "/everyone ana/everyone ion/everyone" {
		t.Fatalf("after a device took one out: %s", got)
	}
	// The owner forgets one, and a device makes it again: it has no places.
	if err := p.people.Forget(p.token, "", "everyone"); err != nil {
		t.Fatal(err)
	}
	if err := p.people.Keep(p.home, said("everyone", "The home")); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone"); got != "" {
		t.Fatalf("a profile made again has what the one before it left: %s", got)
	}
	// A guest's last day comes and goes, and 30 days after it what is kept
	// of them goes by itself; another guest's stays.
	if err := p.guests.Change(p.token, stays, acts.GuestGiven{Name: "Ion", Collection: true, LastDay: "2030-12-01"}); err != nil {
		t.Fatal(err)
	}
	theirs, _ := p.records.Guest(guest)
	p.clock.Advance(theirs.Until.Sub(p.clock.Now()) + domain.KeptAfterLastDay - time.Minute)
	if err := errors.Join(p.people.Sweep(), p.watched.Sweep()); err != nil {
		t.Fatal(err)
	}
	if got := keptOf(); got != "ana/everyone ion/everyone" {
		t.Fatalf("a minute before its time: %s", got)
	}
	// What goes with a guest's profiles goes in the same hold as they do,
	// and waits for no other look.
	p.clock.Advance(time.Minute)
	if err := p.people.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := keptOf(); got != "ion/everyone" {
		t.Fatalf("after its time: %s", got)
	}
}

// The owner is told how many films and episodes each profile left or
// watched, signed in, and nothing else of them: a forgotten one is none.
func TestTheOwnerIsToldHowManyAndNeverWhich(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(
		p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0), leftAt(anotherFilm, 50, 0), forgotten("tt0000001")}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0)})); err != nil {
		t.Fatal(err)
	}
	if _, err := p.watched.HowMany("no token"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("told without a sign-in: %v", err)
	}
	many, err := p.watched.HowMany(p.token)
	if err != nil || len(many) != 2 || many[domain.StandingsOf{Profile: "everyone"}].Titles != 2 || many[domain.StandingsOf{Guest: guest, Profile: "everyone"}].Titles != 1 {
		t.Fatalf("%+v %v", many, err)
	}
}

// What is kept and cannot be read is not written over: a device that asks
// is told that it failed and nothing is changed; one that tells has it set
// aside as it is, and the profile begins again with what is told.
func TestWhatCannotBeReadIsSetAsideAndNotWrittenOver(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0)}); err != nil {
		t.Fatal(err)
	}
	before, _ := p.watched.Since(p.home, "everyone", "")
	p.records.BreakStandings("", "everyone")
	for range 2 {
		if _, err := p.watched.Since(p.home, "everyone", ""); !errors.Is(err, domain.ErrStandingsUnreadable) {
			t.Fatalf("asked of what cannot be read: %v", err)
		}
	}
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(anotherFilm, 50, 0)}); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone"); got != anotherFilm+" left 50" {
		t.Fatalf("after it was set aside: %s", got)
	}
	// It is another keeping: the mark a device had is none of it, and the
	// device is told everything, to say back what it has.
	since, err := p.watched.Since(p.home, "everyone", before.Mark)
	if err != nil || !since.Whole || since.Mark == before.Mark {
		t.Fatalf("with the mark of what was set aside: %+v %v", since, err)
	}
	// A look by the server itself sets one aside too.
	p.records.BreakStandings("", "everyone")
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := p.stands(t, p.home, "everyone"); got != "" {
		t.Fatalf("after the server's own look: %s", got)
	}
}

// What is kept of a profile, or under a guest, that the records no longer
// have is nobody's: the server's look takes it out. It is there only where
// the server stopped between a profile's going and its places'.
func TestWhatIsNobodysIsTakenOut(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0)}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 0)})); err != nil {
		t.Fatal(err)
	}
	left := domain.Standings{ID: "00112233aabbccdd"}
	for _, of := range []domain.StandingsOf{{Profile: "gone"}, {Guest: guest, Profile: "gone"}, {Guest: "a-guest-who-went", Profile: "everyone"}} {
		if err := p.records.KeepStandings(of.Guest, of.Profile, left); err != nil {
			t.Fatal(err)
		}
	}
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	kept, _ := p.records.StandingsKept()
	slices.SortFunc(kept, func(a, b domain.StandingsOf) int { return strings.Compare(a.Guest, b.Guest) })
	if !slices.Equal(kept, []domain.StandingsOf{{Profile: "everyone"}, {Guest: guest, Profile: "everyone"}}) {
		t.Fatalf("after the look: %+v", kept)
	}
}
