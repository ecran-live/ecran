package acts_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
)

// What is feared of the profiles: a guest's device is shown the people of
// the home, or of another guest, or writes among them; a guest has the
// server write without end; what is kept of a guest outlives the guest.

type peopleBench struct {
	*bench
	token  string
	people *acts.Profiles
	// watched is where the profiles' films and episodes stand.
	watched *acts.Standings
	// home is a device of the home's own.
	home domain.Device
}

func withPeople(t *testing.T) *peopleBench {
	t.Helper()
	b, token := owned(t)
	watched := acts.NewStandings(b.owner, b.records, b.records, b.records, b.guests, b.clock, system.Random{}, t.Logf)
	b.guests.TakeAlong(watched)
	p := &peopleBench{bench: b, token: token, watched: watched, people: acts.NewProfiles(b.owner, b.records, b.guests, watched, b.clock)}
	p.home = b.deviceOf(t, "", "the-homes")
	return p
}

func (p *peopleBench) guest(t *testing.T, name string) (string, domain.Device) {
	t.Helper()
	id, err := p.guests.LetIn(p.token, acts.GuestGiven{Name: name, Collection: true, LastDay: lastDay})
	if err != nil {
		t.Fatal(err)
	}
	return id, p.deviceOf(t, id, "device-of-"+id)
}

func (p *peopleBench) shown(t *testing.T, device domain.Device) string {
	t.Helper()
	profiles, err := p.people.Of(device)
	if err != nil {
		t.Fatal(err)
	}
	var said []string
	for _, profile := range profiles {
		said = append(said, profile.Name)
	}
	return strings.Join(said, ",")
}

func said(id, name string) acts.ProfileSaid { return acts.ProfileSaid{ID: id, Name: name, Colour: 1} }

// A device is shown the profiles of whose it is, and makes, changes and
// removes among those alone: every device calls its first profile by the
// same id, and each stays its own home's or its own guest's.
func TestADeviceIsShownAndChangesTheProfilesOfWhoseItIsAlone(t *testing.T) {
	p := withPeople(t)
	_, anas := p.guest(t, "Ana")
	_, ions := p.guest(t, "Ion")
	for device, name := range map[domain.Device]string{p.home: "The home", anas: "Ana's", ions: "Ion's"} {
		if err := p.people.Keep(device, said("everyone", name)); err != nil {
			t.Fatal(err)
		}
	}
	if err := p.people.Keep(p.home, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	if got := p.shown(t, p.home) + "/" + p.shown(t, anas) + "/" + p.shown(t, ions); got != "The home,Maria/Ana's/Ion's" {
		t.Fatalf("shown: %s", got)
	}
	// A guest's device says the home's second profile's id: it makes one of
	// its own, and the home's is as it was. A name the home has is free
	// under a guest.
	if err := p.people.Keep(anas, said("second", "Maria")); err != nil {
		t.Fatal(err)
	}
	if err := p.people.Remove(anas, "everyone"); err != nil {
		t.Fatal(err)
	}
	if got := p.shown(t, p.home) + "/" + p.shown(t, anas) + "/" + p.shown(t, ions); got != "The home,Maria/Maria/Ion's" {
		t.Fatalf("after a guest's changes: %s", got)
	}
	// Taking out what is not there is what was asked for.
	if err := p.people.Remove(anas, "everyone"); err != nil {
		t.Fatalf("twice: %v", err)
	}
}

// What a device says is held to what a profile is, and to how many and
// which names there may be.
func TestWhatADeviceSaysOfAProfileIsHeld(t *testing.T) {
	p := withPeople(t)
	for name, wrong := range map[string]acts.ProfileSaid{
		"no id": {Name: "Ana"}, "a path for an id": {ID: "../x", Name: "Ana"}, "no name": {ID: "x"},
		"a colour there is none of": {ID: "x", Name: "Ana", Colour: domain.ProfileColours}, "a picture that is none": {ID: "x", Name: "Ana", Picture: "A/B"},
	} {
		if err := p.people.Keep(p.home, wrong); !errors.Is(err, domain.ErrNotAProfile) {
			t.Errorf("%s: %v", name, err)
		}
	}
	if err := p.people.Remove(p.home, "../x"); !errors.Is(err, domain.ErrNotAProfile) {
		t.Errorf("taking out a path: %v", err)
	}
	for i := range domain.ProfilesMost {
		if err := p.people.Keep(p.home, said(fmt.Sprint("p", i), fmt.Sprint("Person ", i))); err != nil {
			t.Fatal(err)
		}
	}
	if err := p.people.Keep(p.home, said("one-more", "One more")); !errors.Is(err, domain.ErrTooManyProfiles) {
		t.Errorf("one more: %v", err)
	}
	if err := p.people.Keep(p.home, said("p0", "person 1")); !errors.Is(err, domain.ErrProfileNameTaken) {
		t.Errorf("another's name: %v", err)
	}
	if got := len(p.records.Profiles("")); got != domain.ProfilesMost {
		t.Fatalf("kept: %d", got)
	}
}

// A guest's device is held at every use: once their last day has ended it
// is shown nobody and changes nothing, and a device of a guest who is gone
// is nobody's.
func TestAGuestWhoIsLetInNoLongerReadsAndChangesNothing(t *testing.T) {
	p := withPeople(t)
	id, anas := p.guest(t, "Ana")
	if err := p.people.Keep(anas, said("everyone", "Ana's")); err != nil {
		t.Fatal(err)
	}
	p.past()
	if _, err := p.people.Of(anas); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("shown after the last day: %v", err)
	}
	if err := p.people.Keep(anas, said("everyone", "Changed")); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("changed after the last day: %v", err)
	}
	if err := p.people.Remove(anas, "everyone"); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("removed after the last day: %v", err)
	}
	if kept := p.records.Profiles(id); len(kept) != 1 || kept[0].Name != "Ana's" {
		t.Fatalf("kept: %+v", kept)
	}
	if err := p.guests.TakeBack(p.token, id); err != nil {
		t.Fatal(err)
	}
	if _, err := p.people.Of(anas); !errors.Is(err, domain.ErrNotPaired) {
		t.Errorf("shown after the guest was taken back: %v", err)
	}
	// The guest took their profiles with them, in the same step.
	if kept := p.records.AllProfiles(); len(kept) != 0 {
		t.Fatalf("left of a guest who was taken back: %+v", kept)
	}
}

// Every change is a write of the records: a guest's are counted, so many in
// a row and then one now and again, and the home's own are not.
func TestAGuestsChangesAreCounted(t *testing.T) {
	p := withPeople(t)
	_, anas := p.guest(t, "Ana")
	_, ions := p.guest(t, "Ion")
	for i := range domain.ProfileChanges {
		if err := p.people.Keep(anas, said("everyone", fmt.Sprint("Name ", i))); err != nil {
			t.Fatalf("the %d.: %v", i, err)
		}
	}
	var tooMany *domain.TooMany
	if err := p.people.Keep(anas, said("everyone", "One more")); !errors.As(err, &tooMany) || tooMany.Wait <= 0 || tooMany.Wait > domain.ProfileChangeEvery {
		t.Fatalf("past what a guest may: %v", err)
	}
	if err := p.people.Remove(anas, "everyone"); !errors.As(err, &tooMany) {
		t.Fatalf("a removal past what a guest may: %v", err)
	}
	if kept := p.records.Profiles(anas.Guest); len(kept) != 1 || kept[0].Name != fmt.Sprint("Name ", domain.ProfileChanges-1) {
		t.Fatalf("what a refused change left: %+v", kept)
	}
	// Another guest, and the home, are not kept waiting by it.
	if err := p.people.Keep(ions, said("everyone", "Ion's")); err != nil {
		t.Errorf("another guest: %v", err)
	}
	for i := range domain.ProfileChanges * 2 {
		if err := p.people.Keep(p.home, said("everyone", fmt.Sprint("Home ", i))); err != nil {
			t.Fatalf("the home's %d.: %v", i, err)
		}
	}
	// One is given back after a while, and one alone.
	p.clock.Advance(domain.ProfileChangeEvery)
	if err := p.people.Keep(anas, said("everyone", "Later")); err != nil {
		t.Errorf("after a while: %v", err)
	}
	if err := p.people.Keep(anas, said("everyone", "And again")); !errors.As(err, &tooMany) {
		t.Errorf("a second one at once: %v", err)
	}
	// What is not a profile is no write, and spends nothing.
	p.clock.Advance(domain.ProfileChangeEvery)
	if err := p.people.Keep(anas, acts.ProfileSaid{ID: "everyone"}); !errors.Is(err, domain.ErrNotAProfile) {
		t.Fatal(err)
	}
	if err := p.people.Keep(anas, said("everyone", "Still one")); err != nil {
		t.Errorf("after what was no profile: %v", err)
	}
}

// The owner is told who is kept, and forgets one; both want a sign-in.
func TestTheOwnerIsToldWhoIsKeptAndForgetsOne(t *testing.T) {
	p := withPeople(t)
	id, anas := p.guest(t, "Ana")
	if err := errors.Join(p.people.Keep(p.home, said("everyone", "The home")), p.people.Keep(anas, said("everyone", "Ana's"))); err != nil {
		t.Fatal(err)
	}
	if _, err := p.people.All("made-up"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("the list without a sign-in: %v", err)
	}
	if err := p.people.Forget("made-up", id, "everyone"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Errorf("forgetting without a sign-in: %v", err)
	}
	all, err := p.people.All(p.token)
	if err != nil || len(all) != 2 || all[0].Name != "The home" || all[1].Guest != id {
		t.Fatalf("everybody's: %+v %v", all, err)
	}
	if err := p.people.Forget(p.token, id, "everyone"); err != nil {
		t.Fatal(err)
	}
	if err := p.people.Forget(p.token, id, "everyone"); !errors.Is(err, domain.ErrNoSuchProfile) {
		t.Errorf("twice: %v", err)
	}
	if got := p.shown(t, p.home) + "/" + p.shown(t, anas); got != "The home/" {
		t.Fatalf("after one was forgotten: %s", got)
	}
}

// What is kept of a guest stays for a time after their last day, so that
// one who is given another day finds it, and then goes by itself. Their
// devices stay paired. The owner is not told of what has stayed its time,
// whether it was taken out yet or not.
func TestWhatIsKeptOfAGuestGoesByItselfAfterTheirLastDay(t *testing.T) {
	p := withPeople(t)
	id, anas := p.guest(t, "Ana")
	stays, theirs := p.guest(t, "Ion")
	if err := errors.Join(p.people.Keep(p.home, said("everyone", "The home")), p.people.Keep(anas, said("everyone", "Ana's")), p.people.Keep(theirs, said("everyone", "Ion's"))); err != nil {
		t.Fatal(err)
	}
	// Ion is given another year; Ana's last day comes and goes.
	if err := p.guests.Change(p.token, stays, acts.GuestGiven{Name: "Ion", Collection: true, LastDay: "2030-12-01"}); err != nil {
		t.Fatal(err)
	}
	guest, _ := p.records.Guest(id)
	p.clock.Advance(guest.Until.Sub(p.clock.Now()) + domain.KeptAfterLastDay - time.Minute)
	if err := p.people.Sweep(); err != nil {
		t.Fatal(err)
	}
	if kept := p.records.Profiles(id); len(kept) != 1 {
		t.Fatalf("taken out before its time: %+v", kept)
	}
	// The owner's sign-in of a month ago is over: they sign in again.
	token, err := p.owner.SignIn(password, home)
	if err != nil {
		t.Fatal(err)
	}
	if all, _ := p.people.All(token); len(all) != 3 {
		t.Fatalf("the owner is told, before its time: %+v", all)
	}
	p.clock.Advance(time.Minute)
	if all, _ := p.people.All(token); len(all) != 2 || all[1].Guest != stays {
		t.Fatalf("the owner is told of what has stayed its time: %+v", all)
	}
	if err := p.people.Sweep(); err != nil {
		t.Fatal(err)
	}
	if kept := p.records.Profiles(id); len(kept) != 0 {
		t.Fatalf("left after its time: %+v", kept)
	}
	if got := p.shown(t, p.home) + "/" + p.shown(t, theirs); got != "The home/Ion's" {
		t.Fatalf("somebody else's went with it: %s", got)
	}
	if _, paired := p.records.Device(anas.ID); !paired {
		t.Fatal("the guest's device went with what was kept of them")
	}
	if _, has := p.records.Guest(id); !has {
		t.Fatal("the guest went with what was kept of them")
	}
}
