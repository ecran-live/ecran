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

// What is feared of the history of a person's plays: a guest's device reads
// what the home played, or another guest; what a device knew from before, or
// was told from elsewhere, is a line that names it; a device that is gone
// stays named; the file is written twice a minute for a play that goes on;
// a line that was forgotten is still told; a history outlives its profile
// or its guest; the owner is told what anybody played.

// playsAt is a film that the device plays itself, left at a second.
func playsAt(imdb string, position float64) acts.StandingSaid {
	said := leftAt(imdb, position, 0)
	said.Here = true
	return said
}

// history is what a device is told of a profile's history, from the newest:
// each line as its title, how far it went, and the device it was on.
func (p *peopleBench) history(t *testing.T, device domain.Device, profile string) string {
	t.Helper()
	told, err := p.watched.History(device, profile, "")
	if err != nil {
		t.Fatal(err)
	}
	var all []string
	for _, line := range told.Lines {
		on := "a device that is gone"
		if line.On != nil {
			on = line.On.Name
		}
		if line.Here {
			on += " (here)"
		}
		far := fmt.Sprintf("%g", line.Position)
		if line.State == domain.StandsWatched {
			far = "watched"
		}
		all = append(all, fmt.Sprintf("%s %s on %s", line.IMDb, far, on))
	}
	return strings.Join(all, ", ")
}

// A play makes a line, on the device that says it plays it; what a device
// only knows makes none.
func TestAPlayIsALineOnTheDeviceThatPlaysItAndNothingElseIs(t *testing.T) {
	p, _, _ := withWatchers(t)
	second := p.deviceOf(t, "", "the-homes-second")
	// What a device knew before, or was told from elsewhere: a place, and
	// no line.
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(theFilm, 100, 86400), leftAt(anotherFilm, 50, 0)}); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != "" {
		t.Fatalf("what a device only knew is a line: %s", got)
	}
	if err := p.watched.Tell(second, "everyone", []acts.StandingSaid{playsAt(theFilm, 300)}); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, second, "everyone"); got != theFilm+" 300 on Theirs (here)" {
		t.Fatalf("to the device that played it: %s", got)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 300 on Theirs" {
		t.Fatalf("to another device of the home's: %s", got)
	}
	// A play that is no later than what is kept of the film is a line all
	// the same: the place is the later one's, the play was played.
	p.clock.Advance(time.Second)
	late := playsAt(anotherFilm, 20)
	*late.Ago = 3600
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{late}); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 300 on Theirs, "+anotherFilm+" 20 on Theirs (here)" {
		t.Fatalf("a play told late: %s", got)
	}
	if got := p.stands(t, p.home, "everyone"); !strings.Contains(got, anotherFilm+" left 50") {
		t.Fatalf("the place of a play told late: %s", got)
	}
	// Nobody plays what was forgotten: the whole of it is refused.
	gone := forgotten(theFilm)
	gone.Here = true
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 900), gone}); !errors.Is(err, domain.ErrNotAStanding) {
		t.Fatalf("a forgetting that says it plays: %v", err)
	}
	if got := p.history(t, p.home, "everyone"); !strings.HasPrefix(got, theFilm+" 300") {
		t.Fatalf("what was refused changed the history: %s", got)
	}
}

// A history is read by the devices of whose it is alone: every device calls
// its first profile by the same id, and each is its own home's or guest's.
func TestAHistoryIsReadByTheDevicesOfWhoseItIsAlone(t *testing.T) {
	p, _, anas := withWatchers(t)
	_, ions := p.guest(t, "Ion")
	if err := p.people.Keep(ions, said("everyone", "Ion's")); err != nil {
		t.Fatal(err)
	}
	if err := errors.Join(p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{playsAt(anotherFilm, 20)})); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone") + " / " + p.history(t, anas, "everyone") + " / " + p.history(t, ions, "everyone"); got != theFilm+" 100 on Theirs (here) / "+anotherFilm+" 20 on Theirs (here) / " {
		t.Fatalf("each their own: %s", got)
	}
	// A profile that is none of whose the device is.
	if err := p.people.Keep(p.home, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	if _, err := p.watched.History(anas, "second", ""); !errors.Is(err, domain.ErrNoSuchProfile) {
		t.Errorf("a guest's device asked for one of the home's: %v", err)
	}
	if err := p.watched.ForgetHistory(anas, "second"); !errors.Is(err, domain.ErrNoSuchProfile) {
		t.Errorf("a guest's device forgot one of the home's: %v", err)
	}
	if err := p.watched.Tell(anas, "second", []acts.StandingSaid{playsAt(theFilm, 5)}); !errors.Is(err, domain.ErrNoSuchProfile) {
		t.Errorf("a guest's device played as one of the home's: %v", err)
	}
	// A line of the home's is the home's to forget: a guest's device that
	// says its id takes nothing out.
	homes, _ := p.records.History("", "everyone")
	if err := p.watched.ForgetLine(anas, "everyone", homes.Lines[0].ID); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone") + " / " + p.history(t, anas, "everyone"); got != theFilm+" 100 on Theirs (here) / "+anotherFilm+" 20 on Theirs (here)" {
		t.Fatalf("after a guest's device said the id of a line of the home's: %s", got)
	}
	if _, err := p.watched.History(p.home, "../x", ""); !errors.Is(err, domain.ErrNotAProfile) {
		t.Errorf("a profile that is no id: %v", err)
	}
	if _, err := p.watched.History(p.home, "everyone", "Page-2"); !errors.Is(err, domain.ErrNotAMark) {
		t.Errorf("a mark that is none: %v", err)
	}
	// A guest whose last day is over reads nothing, and forgets nothing.
	p.past()
	if _, err := p.watched.History(anas, "everyone", ""); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("asked after the last day: %v", err)
	}
	lines, _ := p.records.History(anas.Guest, "everyone")
	if err := errors.Join(p.watched.ForgetHistory(anas, "everyone"), p.watched.ForgetLine(anas, "everyone", lines.Lines[0].ID)); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("forgot after the last day: %v", err)
	}
	if kept, _ := p.records.History(anas.Guest, "everyone"); len(kept.Lines) != 1 {
		t.Fatalf("kept, after the last day: %+v", kept)
	}
}

// A line says its device by the name the device has today, and of a device
// that is gone it says none: nothing is kept of it to say. A line names no
// device of anybody else's.
func TestALineSaysItsDeviceAsItIsCalledToday(t *testing.T) {
	p, guest, _ := withWatchers(t)
	second := p.deviceOf(t, "", "the-homes-second")
	if err := p.watched.Tell(second, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)}); err != nil {
		t.Fatal(err)
	}
	// It is called another name: paired again under its id, which a test
	// alone can do.
	renamed := second
	renamed.Name = "The television"
	if err := errors.Join(p.records.RemoveDevice(second.ID), p.records.AddDevice(renamed)); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 100 on The television" {
		t.Fatalf("after it was called another name: %s", got)
	}
	if err := p.records.RemoveDevice(second.ID); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 100 on a device that is gone" {
		t.Fatalf("after it was taken back: %s", got)
	}
	// An id that is now a guest's device is no name to the home.
	theirs := second
	theirs.Guest, theirs.Name = guest, "A guest's own"
	if err := p.records.AddDevice(theirs); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 100 on a device that is gone" {
		t.Fatalf("a device of somebody else's is named: %s", got)
	}
}

// A play that goes on says where it is twice a minute, and its line is
// written when it begins, when it stands, and now and again in between.
func TestAPlayThatGoesOnIsNotWrittenForEachWord(t *testing.T) {
	p, _, _ := withWatchers(t)
	tell := func(position float64) {
		t.Helper()
		if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, position)}); err != nil {
			t.Fatal(err)
		}
	}
	tell(30)
	if writes := p.records.HistoryWrites(); writes != 1 {
		t.Fatalf("a line that began: %d writes", writes)
	}
	for word := range 10 {
		p.clock.Advance(30 * time.Second)
		tell(60 + 30*float64(word))
		if err := p.watched.Rest(); err != nil {
			t.Fatal(err)
		}
	}
	if writes := p.records.HistoryWrites(); writes != 1 {
		t.Fatalf("ten words of a play that goes on: %d writes", writes)
	}
	// A device that asks is told how far it is now, written or not.
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 330 on Theirs (here)" {
		t.Fatalf("while it goes on: %s", got)
	}
	// It stands: a moment before its time nothing is written, at it, once.
	p.clock.Advance(domain.LineStands - time.Second)
	if err := p.watched.Rest(); err != nil || p.records.HistoryWrites() != 1 {
		t.Fatalf("a moment before it stood its time: %d writes, %v", p.records.HistoryWrites(), err)
	}
	p.clock.Advance(time.Second)
	if err := errors.Join(p.watched.Rest(), p.watched.Rest()); err != nil || p.records.HistoryWrites() != 2 {
		t.Fatalf("once it stood: %d writes, %v", p.records.HistoryWrites(), err)
	}
	if kept, _ := p.records.History("", "everyone"); len(kept.Lines) != 1 || kept.Lines[0].Position != 330 {
		t.Fatalf("what was written: %+v", kept)
	}
	// A play that never stands is written once it was held its longest.
	for word := 0; time.Duration(word)*30*time.Second <= domain.LineHeldMost; word++ {
		p.clock.Advance(30 * time.Second)
		tell(400 + 30*float64(word))
		if err := p.watched.Rest(); err != nil {
			t.Fatal(err)
		}
	}
	if writes := p.records.HistoryWrites(); writes != 3 {
		t.Fatalf("a play that went on for its longest: %d writes", writes)
	}
	// Coming to its credits is written at once, and the server's end
	// writes what is held.
	p.clock.Advance(30 * time.Second)
	tell(5000)
	ago := int64(0)
	p.clock.Advance(30 * time.Second)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{{Kind: "movie", IMDb: theFilm, State: "watched", Length: 6000, Ago: &ago, Here: true}}); err != nil {
		t.Fatal(err)
	}
	if writes := p.records.HistoryWrites(); writes != 4 {
		t.Fatalf("a play that came to its credits: %d writes", writes)
	}
	p.clock.Advance(30 * time.Second)
	tell(5900)
	if err := p.watched.Settle(); err != nil || p.records.HistoryWrites() != 5 {
		t.Fatalf("at the server's end: %d writes, %v", p.records.HistoryWrites(), err)
	}
	if err := p.watched.Settle(); err != nil || p.records.HistoryWrites() != 5 {
		t.Fatalf("with nothing held: %d writes, %v", p.records.HistoryWrites(), err)
	}
	if kept, _ := p.records.History("", "everyone"); len(kept.Lines) != 1 || kept.Lines[0].State != domain.StandsWatched {
		t.Fatalf("what was written at the end: %+v", kept)
	}
}

// A line that is forgotten is that play alone, at once: where the film
// stands is another thing, and stays.
func TestALineForgottenIsGoneAndWhereTheFilmStandsStays(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)}); err != nil {
		t.Fatal(err)
	}
	p.clock.Advance(time.Minute)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(anotherFilm, 50), playsAt(theFilm, 130)}); err != nil {
		t.Fatal(err)
	}
	told, _ := p.watched.History(p.home, "everyone", "")
	if len(told.Lines) != 2 || told.Lines[0].IMDb != anotherFilm {
		t.Fatalf("two plays: %+v", told.Lines)
	}
	// The film's line is held in memory, moved by its second word: a
	// forgetting takes it as it is now, and writes.
	for range 2 {
		if err := p.watched.ForgetLine(p.home, "everyone", told.Lines[0].ID); err != nil {
			t.Fatal(err)
		}
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 130 on Theirs (here)" {
		t.Fatalf("without the one: %s", got)
	}
	if kept, _ := p.records.History("", "everyone"); len(kept.Lines) != 1 || kept.Lines[0].Position != 130 {
		t.Fatalf("what is kept, without the one: %+v", kept)
	}
	if got := p.stands(t, p.home, "everyone"); got != anotherFilm+" left 50, "+theFilm+" left 130" {
		t.Fatalf("where the films stand, after a line was forgotten: %s", got)
	}
	for _, none := range []string{"", "the-first-play", "00000000000000AA", "../x"} {
		if err := p.watched.ForgetLine(p.home, "everyone", none); !errors.Is(err, domain.ErrNotALine) {
			t.Errorf("a line that is no id, %q: %v", none, err)
		}
	}
	// All of them, twice, what a play is moving among them; and a play that
	// goes on begins a line anew.
	p.clock.Advance(30 * time.Second)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 140)}); err != nil {
		t.Fatal(err)
	}
	for range 2 {
		if err := p.watched.ForgetHistory(p.home, "everyone"); err != nil {
			t.Fatal(err)
		}
	}
	if got := p.history(t, p.home, "everyone"); got != "" {
		t.Fatalf("after all were forgotten: %s", got)
	}
	if err := p.watched.Settle(); err != nil || p.history(t, p.home, "everyone") != "" {
		t.Fatalf("what a play was moving came back after all were forgotten: %v", err)
	}
	if got := p.stands(t, p.home, "everyone"); got != anotherFilm+" left 50, "+theFilm+" left 140" {
		t.Fatalf("where the films stand, after all were forgotten: %s", got)
	}
	p.clock.Advance(30 * time.Second)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 160)}); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 160 on Theirs (here)" {
		t.Fatalf("a play that went on after: %s", got)
	}
}

// A guest's forgetting is counted with their tells: each is a write.
func TestAGuestsForgettingIsCounted(t *testing.T) {
	p, _, anas := withWatchers(t)
	for i := range domain.StandingTells {
		if err := p.watched.ForgetHistory(anas, "everyone"); err != nil {
			t.Fatalf("the %d.: %v", i+1, err)
		}
		// What is refused is no write, and is not counted.
		if err := p.watched.ForgetLine(anas, "everyone", "no-line"); !errors.Is(err, domain.ErrNotALine) {
			t.Fatal(err)
		}
	}
	var wait *domain.TooMany
	if err := p.watched.ForgetLine(anas, "everyone", "00000000000000aa"); !errors.As(err, &wait) {
		t.Fatalf("one more than a guest may: %v", err)
	}
	if err := p.watched.Tell(anas, "everyone", []acts.StandingSaid{playsAt(theFilm, 5)}); !errors.As(err, &wait) {
		t.Fatalf("a tell after as many forgettings: %v", err)
	}
	// Asking is no write, and the home is not counted.
	if _, err := p.watched.History(anas, "everyone", ""); err != nil {
		t.Fatalf("asked past the count: %v", err)
	}
	for i := range 2 * domain.StandingTells {
		if err := p.watched.ForgetHistory(p.home, "everyone"); err != nil {
			t.Fatalf("the home's %d.: %v", i+1, err)
		}
	}
}

// A profile takes its history along, whoever takes it out, what a play is
// moving with what is written; and a guest who goes takes theirs.
func TestAProfileThatGoesTakesItsHistoryAlong(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := p.people.Keep(p.home, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	play := func() {
		t.Helper()
		for _, c := range []struct {
			device  domain.Device
			profile string
		}{{p.home, "everyone"}, {p.home, "second"}, {anas, "everyone"}} {
			// Two words each: the second is held, and not written.
			for word := range 2 {
				p.clock.Advance(time.Second)
				if err := p.watched.Tell(c.device, c.profile, []acts.StandingSaid{playsAt(theFilm, float64(100+word))}); err != nil {
					t.Fatal(err)
				}
			}
		}
	}
	play()
	// A device takes one out; made again, it has no history, and what was
	// held of it is written by nobody.
	if err := errors.Join(p.people.Remove(p.home, "second"), p.people.Keep(p.home, said("second", "Maria")), p.watched.Settle()); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "second"); got != "" {
		t.Fatalf("a profile made again has the plays of the one before it: %s", got)
	}
	// The owner forgets one.
	play()
	if err := errors.Join(p.people.Forget(p.token, "", "everyone"), p.people.Keep(p.home, said("everyone", "The home")), p.watched.Settle()); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != "" {
		t.Fatalf("a profile the owner forgot, made again: %s", got)
	}
	// A guest is taken back, while a play of theirs is moving its line.
	play()
	if err := errors.Join(p.guests.TakeBack(p.token, guest), p.watched.Settle()); err != nil {
		t.Fatal(err)
	}
	if kept, _ := p.records.History(guest, "everyone"); len(kept.Lines) != 0 {
		t.Fatalf("left of a guest who was taken back: %+v", kept)
	}
	kept, _ := p.records.StandingsKept()
	if slices.ContainsFunc(kept, func(of domain.StandingsOf) bool { return of.Guest == guest }) {
		t.Fatalf("somebody something is kept of, after the guest went: %+v", kept)
	}
}

// The owner is told how many plays each profile's history has, signed in,
// and nothing else of them.
func TestTheOwnerIsToldHowManyPlaysAndNeverWhich(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(
		p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 100), playsAt(anotherFilm, 50), leftAt("tt0000001", 5, 0)}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)})); err != nil {
		t.Fatal(err)
	}
	// A play that goes on is counted as it is now, written or not.
	p.clock.Advance(30 * time.Second)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 130)}); err != nil {
		t.Fatal(err)
	}
	many, err := p.watched.HowMany(p.token)
	if err != nil || len(many) != 2 || many[domain.StandingsOf{Profile: "everyone"}] != (acts.Watched{Titles: 3, Plays: 2}) || many[domain.StandingsOf{Guest: guest, Profile: "everyone"}] != (acts.Watched{Titles: 1, Plays: 1}) {
		t.Fatalf("%+v %v", many, err)
	}
	// Of a history that cannot be read no number is said, and the places'
	// is; asking sets nothing aside.
	if err := p.watched.Settle(); err != nil {
		t.Fatal(err)
	}
	p.records.BreakHistory("", "everyone")
	many, err = p.watched.HowMany(p.token)
	if err != nil || many[domain.StandingsOf{Profile: "everyone"}] != (acts.Watched{Titles: 3}) {
		t.Fatalf("with a history that cannot be read: %+v %v", many, err)
	}
	if _, err := p.records.History("", "everyone"); !errors.Is(err, domain.ErrHistoryUnreadable) {
		t.Fatalf("the owner's look set it aside: %v", err)
	}
}

// A history that is kept and cannot be read is not written over: a device
// that asks is told that it failed, and the next play, or the server's own
// look, sets it aside as it is.
func TestAHistoryThatCannotBeReadIsSetAsideAndNotWrittenOver(t *testing.T) {
	p, _, _ := withWatchers(t)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)}); err != nil {
		t.Fatal(err)
	}
	p.records.BreakHistory("", "everyone")
	for range 2 {
		if _, err := p.watched.History(p.home, "everyone", ""); !errors.Is(err, domain.ErrHistoryUnreadable) {
			t.Fatalf("asked of what cannot be read: %v", err)
		}
	}
	// What a device only knows is no word of a play, and touches nothing.
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{leftAt(anotherFilm, 5, 0)}); err != nil {
		t.Fatal(err)
	}
	if _, err := p.watched.History(p.home, "everyone", ""); !errors.Is(err, domain.ErrHistoryUnreadable) {
		t.Fatalf("after a tell that was no play: %v", err)
	}
	p.clock.Advance(time.Second)
	if err := p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(anotherFilm, 50)}); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != anotherFilm+" 50 on Theirs (here)" {
		t.Fatalf("after it was set aside: %s", got)
	}
	// A forgetting sets one aside too, and so does the server's own look.
	p.records.BreakHistory("", "everyone")
	if err := p.watched.ForgetLine(p.home, "everyone", "00000000000000aa"); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != "" {
		t.Fatalf("after a forgetting found it unreadable: %s", got)
	}
	p.records.BreakHistory("", "everyone")
	if err := p.watched.Sweep(); err != nil {
		t.Fatal(err)
	}
	if got := p.history(t, p.home, "everyone"); got != "" {
		t.Fatalf("after the server's own look: %s", got)
	}
}

// A history of a profile, or under a guest, that the records no longer have
// is nobody's: the server's look takes it out.
func TestAHistoryThatIsNobodysIsTakenOut(t *testing.T) {
	p, guest, anas := withWatchers(t)
	if err := errors.Join(p.watched.Tell(p.home, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)}),
		p.watched.Tell(anas, "everyone", []acts.StandingSaid{playsAt(theFilm, 100)})); err != nil {
		t.Fatal(err)
	}
	left, _ := p.records.History("", "everyone")
	for _, of := range []domain.StandingsOf{{Profile: "gone"}, {Guest: guest, Profile: "gone"}, {Guest: "a-guest-who-went", Profile: "everyone"}} {
		if err := p.records.KeepHistory(of.Guest, of.Profile, left); err != nil {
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
	if got := p.history(t, p.home, "everyone"); got != theFilm+" 100 on Theirs (here)" {
		t.Fatalf("what was somebody's, after the look: %s", got)
	}
}
