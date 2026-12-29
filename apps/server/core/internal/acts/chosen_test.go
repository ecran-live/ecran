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

// What is feared of a person's list and of what they chose: a guest's
// device is told the home's, or another guest's; a device of a guest who is
// let in no longer still tells and is told; what a device says is kept
// without being held; a guest has the server write without end; a title
// that was taken off stays named for good; what is kept of somebody
// outlives them; the owner is told what is on a list, or what was chosen.

// putOn is a film put on a list so many seconds ago, and tookOff one taken
// off it.
func putOn(imdb string, ago int64) acts.ListSaid {
	return acts.ListSaid{Kind: "movie", IMDb: imdb, State: "on", Ago: &ago}
}

func tookOff(imdb string, ago int64) acts.ListSaid {
	return acts.ListSaid{Kind: "movie", IMDb: imdb, State: "off", Ago: &ago}
}

// heard is the sound of a language chosen for a title, so many seconds ago.
func heard(imdb, language string, ago int64) acts.ChoicesSaid {
	return acts.ChoicesSaid{Tracks: []acts.TracksSaid{{IMDb: imdb, Audio: &domain.WishSaid{Language: &language}, Ago: &ago}}}
}

// reads is the subtitles of a language on by themselves, chosen so many
// seconds ago.
func reads(language string, ago int64) acts.ChoicesSaid {
	return acts.ChoicesSaid{Subtitles: &acts.SubtitlesSaid{Language: &language, Ago: &ago}}
}

// onList is what a device is told of a profile's list, with no mark: each
// line as its title and its state.
func (p *peopleBench) onList(t *testing.T, device domain.Device, profile string) string {
	t.Helper()
	since, err := p.watched.ListSince(device, profile, "")
	if err != nil {
		t.Fatal(err)
	}
	if !since.Whole {
		t.Fatal("asked with no mark, and not told everything")
	}
	var all []string
	for _, line := range since.Changed {
		all = append(all, line.IMDb+" "+string(line.State))
	}
	return strings.Join(all, ", ")
}

// chose is what a device is told of a profile's choices, with no mark: the
// subtitles' language, and each title with the language of its sound.
func (p *peopleBench) chose(t *testing.T, device domain.Device, profile string) string {
	t.Helper()
	since, err := p.watched.ChoicesSince(device, profile, "")
	if err != nil {
		t.Fatal(err)
	}
	if !since.Whole {
		t.Fatal("asked with no mark, and not told everything")
	}
	var all []string
	if since.Changed.Subtitles != nil {
		all = append(all, "reads "+since.Changed.Subtitles.Language)
	}
	for _, track := range since.Changed.Tracks {
		all = append(all, track.IMDb+" "+track.Audio.Language)
	}
	return strings.Join(all, ", ")
}

// A device tells, and is told, the list and the choices of a profile of
// whose it is, and of no other: every device calls its first profile by the
// same id.
func TestADeviceTellsAndIsToldTheListAndTheChoicesOfWhoseItIsAlone(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(
		p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0)}), p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(anotherFilm, 0)}),
		p.watched.TellChoices(p.home, "everyone", heard(theFilm, "en", 0)), p.watched.TellChoices(anas, "everyone", reads("ro", 0))); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone") + " / " + p.onList(t, anas, "everyone"); got != theFilm+" on / "+anotherFilm+" on" {
		t.Fatalf("each their own list: %s", got)
	}
	if got := p.chose(t, p.home, "everyone") + " / " + p.chose(t, anas, "everyone"); got != theFilm+" en / reads ro" {
		t.Fatalf("each their own choices: %s", got)
	}
	// Another device of the home's is told what the first said.
	second := p.deviceOf(t, "", "the-homes-second")
	if got := p.onList(t, second, "everyone") + " / " + p.chose(t, second, "everyone"); got != theFilm+" on / "+theFilm+" en" {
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
		if err := p.watched.TellList(c.device, c.profile, []acts.ListSaid{putOn(theFilm, 0)}); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("a list told of %s: %v", c.profile, err)
		}
		if _, err := p.watched.ListSince(c.device, c.profile, ""); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("a list asked of %s: %v", c.profile, err)
		}
		if err := p.watched.TellChoices(c.device, c.profile, reads("de", 0)); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("choices told of %s: %v", c.profile, err)
		}
		if _, err := p.watched.ChoicesSince(c.device, c.profile, ""); !errors.Is(err, domain.ErrNoSuchProfile) {
			t.Errorf("choices asked of %s: %v", c.profile, err)
		}
	}
	if list, _ := p.records.MyList(guest, "everyone"); list.Count() != 1 || list.Lines[0].IMDb != anotherFilm {
		t.Fatalf("kept of the guest's list: %+v", list)
	}
	if list, _ := p.records.MyList("", "second"); len(list.Lines) != 0 {
		t.Fatalf("kept of a list nobody told: %+v", list)
	}
}

// What a device says of a list and of choices is held before anything is
// kept, and one that is none keeps nothing of what came with it.
func TestWhatADeviceSaysOfAListAndOfChoicesIsHeld(t *testing.T) {
	p, _, _ := withWatchers(t)
	good := putOn(theFilm, 0)
	many := make([]acts.ListSaid, domain.MyListToldMost+1)
	for i := range many {
		many[i] = putOn(fmt.Sprintf("tt00%05d", i+1), int64(i))
	}
	for name, said := range map[string][]acts.ListSaid{
		"none":                       {},
		"more than are told at once": many,
		"of the future":              {good, putOn(anotherFilm, -5)},
		"not said how long ago":      {good, {Kind: "movie", IMDb: anotherFilm, State: "on"}},
		"a state there is none of":   {good, {Kind: "movie", IMDb: anotherFilm, State: "wanted", Ago: good.Ago}},
		"a title that is none":       {good, putOn("the-film", 0)},
		"a kind there is none of":    {good, {Kind: "episode", IMDb: anotherFilm, State: "on", Ago: good.Ago}},
	} {
		if err := p.watched.TellList(p.home, "everyone", said); !errors.Is(err, domain.ErrNotAListLine) {
			t.Errorf("a list, %s: %v", name, err)
		}
	}
	language, far, so, not := "ro", int64(-1), true, false
	four := heard("tt0000001", "en", 0)
	for i := range domain.TrackChoicesToldMost {
		four.Tracks = append(four.Tracks, heard(fmt.Sprintf("tt00%05d", i+2), "en", 0).Tracks...)
	}
	for name, said := range map[string]acts.ChoicesSaid{
		"nothing":                       {},
		"tracks said, and none of them": {Tracks: []acts.TracksSaid{}},
		"a look, and no tracks in them": {Look: &acts.LookSaid{Size: "large", Background: &so, Ago: good.Ago}, Tracks: []acts.TracksSaid{}},
		"more than are told at once":    four,
		"a size there is none of":       {Look: &acts.LookSaid{Size: "huge", Background: &so, Ago: good.Ago}},
		"a good language, a bad look":   {Subtitles: &acts.SubtitlesSaid{Language: &language, Ago: good.Ago}, Look: &acts.LookSaid{Size: "large", Ago: good.Ago}},
		"intros, nothing said":          {Intros: &acts.IntrosSaid{Ago: good.Ago}},
		"subtitles off said as not so":  {Subtitles: &acts.SubtitlesSaid{Off: &not, Ago: good.Ago}},
		"cleared in the future":         {Cleared: &acts.ClearedSaid{Ago: &far}},
		"good tracks, and bad ones":     {Tracks: append(heard(theFilm, "en", 0).Tracks, heard(anotherFilm, "EN", 0).Tracks...)},
		"a title that is none":          heard("the-film", "en", 0),
	} {
		if err := p.watched.TellChoices(p.home, "everyone", said); !errors.Is(err, domain.ErrNotAChoice) {
			t.Errorf("choices, %s: %v", name, err)
		}
	}
	if kept, _ := p.records.StandingsKept(); len(kept) != 0 {
		t.Fatalf("something of what was refused is kept: %+v", kept)
	}
	if err := errors.Join(p.watched.TellList(p.home, "every/one", []acts.ListSaid{good}), p.watched.TellChoices(p.home, "every/one", reads("ro", 0))); !errors.Is(err, domain.ErrNotAProfile) {
		t.Errorf("a profile's id that is a path: %v", err)
	}
	for _, mark := range []string{"A", "../x", strings.Repeat("a", 65), "a b"} {
		if _, err := p.watched.ListSince(p.home, "everyone", mark); !errors.Is(err, domain.ErrNotAMark) {
			t.Errorf("a list's mark %q: %v", mark, err)
		}
		if _, err := p.watched.ChoicesSince(p.home, "everyone", mark); !errors.Is(err, domain.ErrNotAMark) {
			t.Errorf("the choices' mark %q: %v", mark, err)
		}
	}
	// As many as are told at once are kept.
	four.Tracks = four.Tracks[:domain.TrackChoicesToldMost]
	if err := errors.Join(p.watched.TellList(p.home, "everyone", many[:domain.MyListToldMost]), p.watched.TellChoices(p.home, "everyone", four)); err != nil {
		t.Fatal(err)
	}
	if since, _ := p.watched.ListSince(p.home, "everyone", ""); len(since.Changed) != domain.MyListToldMost {
		t.Fatalf("kept %d lines", len(since.Changed))
	}
	if since, _ := p.watched.ChoicesSince(p.home, "everyone", ""); len(since.Changed.Tracks) != domain.TrackChoicesToldMost {
		t.Fatalf("kept %d titles' tracks", len(since.Changed.Tracks))
	}
}

// The later word stands between two devices, and the moment is the
// server's own; a device is told what changed since its mark, and no more.
func TestTheLaterWordOfAListAndOfChoicesStandsBetweenTwoDevices(t *testing.T) {
	p, _, _ := withWatchers(t)
	second := p.deviceOf(t, "", "the-homes-second")
	if err := errors.Join(p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0)}), p.watched.TellChoices(p.home, "everyone", reads("ro", 0))); err != nil {
		t.Fatal(err)
	}
	list, _ := p.watched.ListSince(second, "everyone", "")
	choices, _ := p.watched.ChoicesSince(second, "everyone", "")
	p.clock.Advance(10 * time.Minute)
	// The second device says what was done on it an hour ago: it is older
	// than what the first said ten minutes ago, and changes nothing.
	if err := errors.Join(p.watched.TellList(second, "everyone", []acts.ListSaid{tookOff(theFilm, 3600)}), p.watched.TellChoices(second, "everyone", reads("de", 3600))); err != nil {
		t.Fatal(err)
	}
	if since, _ := p.watched.ListSince(second, "everyone", list.Mark); len(since.Changed) != 0 || since.Whole || since.Mark != list.Mark {
		t.Fatalf("an older line took a newer one's: %+v", since)
	}
	if since, _ := p.watched.ChoicesSince(second, "everyone", choices.Mark); !since.Changed.Nothing() || since.Whole || since.Mark != choices.Mark {
		t.Fatalf("an older choice took a newer one's: %+v", since)
	}
	// What it is told is how long ago, by the server's clock.
	all, _ := p.watched.ListSince(second, "everyone", "")
	if ago := all.Changed[0].Ago(all.Now); ago != 600 {
		t.Fatalf("a line told ten minutes on: %d seconds ago", ago)
	}
	chosen, _ := p.watched.ChoicesSince(second, "everyone", "")
	if ago := chosen.Changed.Subtitles.Ago(chosen.Now); ago != 600 {
		t.Fatalf("a choice told ten minutes on: %d seconds ago", ago)
	}
	// Done now, it stands on both; and the first is told what changed.
	if err := errors.Join(p.watched.TellList(second, "everyone", []acts.ListSaid{tookOff(theFilm, 0), putOn(anotherFilm, 5)}), p.watched.TellChoices(second, "everyone", heard(theFilm, "ja", 0))); err != nil {
		t.Fatal(err)
	}
	since, _ := p.watched.ListSince(p.home, "everyone", list.Mark)
	if len(since.Changed) != 2 || since.Whole || since.Changed[0].State != domain.ListOff || since.Mark == list.Mark {
		t.Fatalf("the list since the first mark: %+v", since)
	}
	if again, _ := p.watched.ListSince(p.home, "everyone", since.Mark); len(again.Changed) != 0 || again.Whole || again.Mark != since.Mark {
		t.Fatalf("a look at the list where nothing changed: %+v", again)
	}
	after, _ := p.watched.ChoicesSince(p.home, "everyone", choices.Mark)
	if len(after.Changed.Tracks) != 1 || after.Changed.Subtitles != nil || after.Whole || after.Mark == choices.Mark {
		t.Fatalf("the choices since the first mark: %+v", after)
	}
}

// A guest's device is held at every use: after their last day it tells and
// is told nothing, and a guest who is taken back takes along what was kept
// of them, at once.
func TestAGuestWhoIsLetInNoLongerTellsAndIsToldNothingOfAListOrOfChoices(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(theFilm, 0)}), p.watched.TellChoices(anas, "everyone", reads("ro", 0)),
		p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(anotherFilm, 0)})); err != nil {
		t.Fatal(err)
	}
	p.past()
	for name, err := range map[string]error{
		"a list told":   p.watched.TellList(anas, "everyone", []acts.ListSaid{tookOff(theFilm, 0)}),
		"choices told":  p.watched.TellChoices(anas, "everyone", reads("de", 0)),
		"a list asked":  second(p.watched.ListSince(anas, "everyone", "")),
		"choices asked": second(p.watched.ChoicesSince(anas, "everyone", "")),
	} {
		if !errors.Is(err, domain.ErrGuestOver) {
			t.Errorf("%s after the last day: %v", name, err)
		}
	}
	if list, _ := p.records.MyList(guest, "everyone"); list.Count() != 1 {
		t.Fatalf("the list, after the last day: %+v", list)
	}
	if choices, _ := p.records.Choices(guest, "everyone"); choices.Subtitles == nil || choices.Subtitles.Language != "ro" {
		t.Fatalf("the choices, after the last day: %+v", choices)
	}
	if err := p.guests.TakeBack(p.token, guest); err != nil {
		t.Fatal(err)
	}
	for name, err := range map[string]error{
		"a list told":   p.watched.TellList(anas, "everyone", []acts.ListSaid{tookOff(theFilm, 0)}),
		"choices told":  p.watched.TellChoices(anas, "everyone", reads("de", 0)),
		"a list asked":  second(p.watched.ListSince(anas, "everyone", "")),
		"choices asked": second(p.watched.ChoicesSince(anas, "everyone", "")),
	} {
		if !errors.Is(err, domain.ErrNotPaired) {
			t.Errorf("%s after the guest was taken back: %v", name, err)
		}
	}
	if kept, _ := p.records.StandingsKept(); !slices.Equal(kept, []domain.StandingsOf{{Profile: "everyone"}}) {
		t.Fatalf("left of a guest who was taken back: %+v", kept)
	}
}

// second is the failure of two things answered.
func second[T any](_ T, err error) error { return err }

// A guest's words of a list and of choices are counted with their tells of
// places, and the home's are not: every one is a write.
func TestAGuestsListAndChoicesAreCountedWithTheirTells(t *testing.T) {
	p, _, anas := withWatchers(t)
	for i := range domain.StandingTells / 3 {
		ago := int64(domain.StandingTells - i)
		if err := errors.Join(
			p.watched.Tell(anas, "everyone", []acts.StandingSaid{leftAt(theFilm, float64(i+1), ago)}),
			p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(theFilm, ago)}),
			p.watched.TellChoices(anas, "everyone", reads("ro", ago))); err != nil {
			t.Fatalf("the %d.: %v", i+1, err)
		}
		// What is refused is no write, and is not counted.
		if err := p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn("the-film", 0)}); !errors.Is(err, domain.ErrNotAListLine) {
			t.Fatal(err)
		}
		if err := p.watched.TellChoices(anas, "everyone", acts.ChoicesSaid{}); !errors.Is(err, domain.ErrNotAChoice) {
			t.Fatal(err)
		}
	}
	var wait *domain.TooMany
	if err := p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(anotherFilm, 0)}); !errors.As(err, &wait) || wait.Wait <= 0 || wait.Wait > domain.StandingTellEvery {
		t.Fatalf("a line more than a guest may: %v", err)
	}
	if err := p.watched.TellChoices(anas, "everyone", reads("de", 0)); !errors.As(err, &wait) {
		t.Fatalf("a choice more than a guest may: %v", err)
	}
	if got := p.onList(t, anas, "everyone") + " / " + p.chose(t, anas, "everyone"); got != theFilm+" on / reads ro" {
		t.Fatalf("what was told past the count was kept: %s", got)
	}
	// Asking is no write, and the home is not kept waiting by a guest.
	for i := range 2 * domain.StandingTells {
		if err := p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0)}); err != nil {
			t.Fatalf("the home's %d.: %v", i+1, err)
		}
	}
	// One is given back now and again.
	p.clock.Advance(domain.StandingTellEvery)
	if err := p.watched.TellChoices(anas, "everyone", reads("de", 0)); err != nil {
		t.Fatalf("after one was given back: %v", err)
	}
	if err := p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(anotherFilm, 0)}); !errors.As(err, &wait) {
		t.Fatalf("a second one, with one given back: %v", err)
	}
}

// A title that was taken off is said to be so to every device that asks
// for ForgottenKept, and then the line goes from what is kept: the title is
// named nowhere. What was chosen for the titles is cleared in one word,
// which names none.
func TestATitleTakenOffIsSaidSoForItsTime(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0), putOn(anotherFilm, 0)}); err != nil {
		t.Fatal(err)
	}
	p.clock.Advance(time.Minute)
	if err := p.watched.TellList(p.home, "everyone", []acts.ListSaid{tookOff(theFilm, 0)}); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone"); got != anotherFilm+" on, "+theFilm+" off" {
		t.Fatalf("after it was taken off: %s", got)
	}
	p.clock.Advance(domain.ForgottenKept - time.Second)
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone"); !strings.Contains(got, theFilm+" off") {
		t.Fatalf("a second before its time: %s", got)
	}
	// From the moment its time is over no device is told of it, whether it
	// was taken out yet or not; and then it is taken out.
	p.clock.Advance(time.Second)
	if got := p.onList(t, p.home, "everyone"); got != anotherFilm+" on" {
		t.Fatalf("at its time: %s", got)
	}
	if kept, _ := p.records.MyList("", "everyone"); len(kept.Lines) != 2 {
		t.Fatal("asking changed what is kept")
	}
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if kept, _ := p.records.MyList("", "everyone"); len(kept.Lines) != 1 || kept.Lines[0].IMDb != anotherFilm {
		t.Fatalf("left after its time: %+v", kept)
	}

	// The tracks: cleared, they are gone for every device, and the word
	// that says so names no title.
	if err := errors.Join(p.watched.TellChoices(p.home, "everyone", heard(theFilm, "en", 0)), p.watched.TellChoices(p.home, "everyone", reads("ro", 0))); err != nil {
		t.Fatal(err)
	}
	before, _ := p.watched.ChoicesSince(p.home, "everyone", "")
	p.clock.Advance(time.Minute)
	if err := p.watched.TellChoices(p.home, "everyone", acts.ChoicesSaid{Cleared: &acts.ClearedSaid{Ago: putOn("", 0).Ago}}); err != nil {
		t.Fatal(err)
	}
	since, _ := p.watched.ChoicesSince(p.home, "everyone", before.Mark)
	if since.Changed.Cleared == nil || len(since.Changed.Tracks) != 0 || since.Changed.Subtitles != nil || since.Whole {
		t.Fatalf("since before it was cleared: %+v", since.Changed)
	}
	if got := p.chose(t, p.home, "everyone"); got != "reads ro" {
		t.Fatalf("after it was cleared: %s", got)
	}
	if kept, _ := p.records.Choices("", "everyone"); len(kept.Tracks) != 0 || kept.Cleared == nil {
		t.Fatalf("kept after it was cleared: %+v", kept)
	}
	// A device that chose before the clearing and says so after it brings
	// nothing back.
	if err := p.watched.TellChoices(p.home, "everyone", heard(anotherFilm, "de", 120)); err != nil {
		t.Fatal(err)
	}
	if got := p.chose(t, p.home, "everyone"); got != "reads ro" {
		t.Fatalf("what was chosen before the clearing came back: %s", got)
	}
}

// A profile that goes takes its list and what it chose along, whoever takes
// it out, and one that is made again under its id begins with none.
func TestAProfileThatGoesTakesItsListAndItsChoicesAlong(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := p.people.Keep(p.home, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		device  domain.Device
		profile string
	}{{p.home, "everyone"}, {p.home, "second"}, {anas, "everyone"}} {
		if err := errors.Join(p.watched.TellList(c.device, c.profile, []acts.ListSaid{putOn(theFilm, 0)}), p.watched.TellChoices(c.device, c.profile, reads("ro", 0))); err != nil {
			t.Fatal(err)
		}
	}
	kept := func(guest, profile string) string {
		list, _ := p.records.MyList(guest, profile)
		choices, _ := p.records.Choices(guest, profile)
		return fmt.Sprintf("%d on the list, subtitles chosen %v", list.Count(), choices.Subtitles != nil)
	}
	const all, none = "1 on the list, subtitles chosen true", "0 on the list, subtitles chosen false"
	// A device takes one out.
	if err := p.people.Remove(p.home, "second"); err != nil {
		t.Fatal(err)
	}
	if got := kept("", "second") + " / " + kept("", "everyone"); got != none+" / "+all {
		t.Fatalf("after a device took one out: %s", got)
	}
	// The owner forgets one, and a device makes it again: it has no list
	// and chose nothing.
	if err := p.people.Forget(p.token, "", "everyone"); err != nil {
		t.Fatal(err)
	}
	if err := p.people.Keep(p.home, said("everyone", "The home")); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone") + p.chose(t, p.home, "everyone"); got != "" {
		t.Fatalf("a profile made again has what the one before it left: %s", got)
	}
	// What is kept of a profile the records no longer have is nobody's: the
	// server's look takes it out.
	left, _ := p.records.MyList(guest, "everyone")
	chosen, _ := p.records.Choices(guest, "everyone")
	if err := errors.Join(p.records.KeepMyList("", "gone", left), p.records.KeepChoices("", "gone", chosen), p.records.KeepMyList("a-guest-who-went", "everyone", left)); err != nil {
		t.Fatal(err)
	}
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := kept("", "gone") + " / " + kept("a-guest-who-went", "everyone") + " / " + kept(guest, "everyone"); got != none+" / "+none+" / "+all {
		t.Fatalf("after the look: %s", got)
	}
	// A guest who is taken back takes theirs.
	if err := p.guests.TakeBack(p.token, guest); err != nil {
		t.Fatal(err)
	}
	if got := kept(guest, "everyone"); got != none {
		t.Fatalf("left of a guest who was taken back: %s", got)
	}
}

// What is kept and cannot be read is not written over: a device that asks
// is told that it failed and nothing is changed; one that tells has it set
// aside as it is, and the profile begins again with what is told.
func TestAListAndChoicesThatCannotBeReadAreSetAsideAndNotWrittenOver(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := errors.Join(p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0)}), p.watched.TellChoices(p.home, "everyone", reads("ro", 0))); err != nil {
		t.Fatal(err)
	}
	list, _ := p.watched.ListSince(p.home, "everyone", "")
	choices, _ := p.watched.ChoicesSince(p.home, "everyone", "")
	p.records.BreakMyList("", "everyone")
	p.records.BreakChoices("", "everyone")
	for range 2 {
		if _, err := p.watched.ListSince(p.home, "everyone", ""); !errors.Is(err, domain.ErrListUnreadable) {
			t.Fatalf("a list asked of what cannot be read: %v", err)
		}
		if _, err := p.watched.ChoicesSince(p.home, "everyone", ""); !errors.Is(err, domain.ErrChoicesUnreadable) {
			t.Fatalf("choices asked of what cannot be read: %v", err)
		}
	}
	// The owner is told no number of what cannot be read.
	if many, err := p.watched.HowMany(p.token); err != nil || many[domain.StandingsOf{Profile: "everyone"}].Listed != 0 {
		t.Fatalf("%+v %v", many, err)
	}
	if err := errors.Join(p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(anotherFilm, 0)}), p.watched.TellChoices(p.home, "everyone", reads("de", 0))); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone") + " / " + p.chose(t, p.home, "everyone"); got != anotherFilm+" on / reads de" {
		t.Fatalf("after they were set aside: %s", got)
	}
	// Each is another keeping: the mark a device had is none of it, and the
	// device is told everything, to say back what it has.
	if since, err := p.watched.ListSince(p.home, "everyone", list.Mark); err != nil || !since.Whole || since.Mark == list.Mark {
		t.Fatalf("with the mark of the list that was set aside: %+v %v", since, err)
	}
	if since, err := p.watched.ChoicesSince(p.home, "everyone", choices.Mark); err != nil || !since.Whole || since.Mark == choices.Mark {
		t.Fatalf("with the mark of the choices that were set aside: %+v %v", since, err)
	}
	// A look by the server itself sets them aside too.
	p.records.BreakMyList("", "everyone")
	p.records.BreakChoices("", "everyone")
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := p.onList(t, p.home, "everyone") + p.chose(t, p.home, "everyone"); got != "" {
		t.Fatalf("after the server's own look: %s", got)
	}
}

// The owner is told how many titles are on each profile's list, signed in,
// and nothing else of it: one that was taken off is none, and of what was
// chosen there is no number at all.
func TestTheOwnerIsToldHowManyAreOnAListAndNeverWhich(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(
		p.watched.TellList(p.home, "everyone", []acts.ListSaid{putOn(theFilm, 0), putOn(anotherFilm, 0), tookOff("tt0000001", 0)}),
		p.watched.TellList(anas, "everyone", []acts.ListSaid{putOn(theFilm, 0)}),
		p.watched.TellChoices(anas, "everyone", heard(theFilm, "en", 0))); err != nil {
		t.Fatal(err)
	}
	if _, err := p.watched.HowMany("no token"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("told without a sign-in: %v", err)
	}
	many, err := p.watched.HowMany(p.token)
	if err != nil || len(many) != 2 || many[domain.StandingsOf{Profile: "everyone"}].Listed != 2 || many[domain.StandingsOf{Guest: guest, Profile: "everyone"}].Listed != 1 {
		t.Fatalf("%+v %v", many, err)
	}
	if home := many[domain.StandingsOf{Profile: "everyone"}]; home.Titles != 0 || home.Plays != 0 {
		t.Fatalf("a list is counted as what was watched: %+v", home)
	}
}
