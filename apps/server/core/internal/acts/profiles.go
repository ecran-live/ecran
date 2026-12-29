package acts

import (
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Profiles are the acts on the people who watch. A device's: it is shown
// the profiles of whose it is, the home's or its guest's, and makes, changes
// and removes among those and no others. The owner's: who is kept, and
// forgetting one.
//
// What a device may do here is looked up at every use, as everything of a
// guest's is: a device of a guest who is let in no longer reads and changes
// nothing.
type Profiles struct {
	owner   *Owner
	records domain.ProfileRecords
	guests  *Guests
	// places is what is kept of where a profile's films and episodes
	// stand: a profile that goes takes it along.
	places *Standings
	clock  domain.Clock

	// mu holds what each guest changed lately, in memory alone.
	mu      sync.Mutex
	changed map[string]*profileChanges
}

// profileChanges is how many changes a guest's devices made that are not
// given back yet, counted at a moment.
type profileChanges struct {
	spent int
	at    time.Time
}

// NewProfiles puts the acts together.
func NewProfiles(owner *Owner, records domain.ProfileRecords, guests *Guests, places *Standings, clock domain.Clock) *Profiles {
	return &Profiles{owner: owner, records: records, guests: guests, places: places, clock: clock, changed: map[string]*profileChanges{}}
}

// Of are the profiles a device is shown: those of whose it is, the first
// kept first.
func (p *Profiles) Of(device domain.Device) ([]domain.Profile, error) {
	if _, err := p.guests.held(device); err != nil {
		return nil, err
	}
	return p.records.Profiles(device.Guest), nil
}

// ProfileSaid is what a device says of a profile.
type ProfileSaid struct {
	ID      string
	Name    string
	Colour  int
	Picture string
}

// Keep is a device making a profile, or saying anew what one is called and
// how it is drawn: among those of whose the device is, and under no other.
func (p *Profiles) Keep(device domain.Device, said ProfileSaid) error {
	guest, err := p.guests.held(device)
	if err != nil {
		return err
	}
	profile, err := domain.ReadProfile(said.ID, said.Name, said.Colour, said.Picture)
	if err != nil {
		return err
	}
	if err := p.count(guest); err != nil {
		return err
	}
	profile.Guest, profile.Since = device.Guest, p.clock.Now()
	return p.records.KeepProfile(profile)
}

// Remove is a device taking a profile out, among those of whose it is, with
// what is kept of where its films and episodes stand. One that is not there
// is no failure: the device asked for what is so.
func (p *Profiles) Remove(device domain.Device, id string) error {
	guest, err := p.guests.held(device)
	if err != nil {
		return err
	}
	if _, err := domain.ReadProfileID(id); err != nil {
		return err
	}
	if err := p.count(guest); err != nil {
		return err
	}
	_, err = p.places.without(device.Guest, id, func() (bool, error) { return p.records.RemoveProfile(device.Guest, id) })
	return err
}

// count counts one change of a guest's: so many in a row, and then one now
// and again. Of the home's devices nothing is counted.
func (p *Profiles) count(guest *domain.Guest) error {
	if guest == nil {
		return nil
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	made := p.changed[guest.ID]
	if made == nil {
		made = &profileChanges{at: now}
		p.changed[guest.ID] = made
	}
	// What was given back since it was last counted.
	back := int(now.Sub(made.at) / domain.ProfileChangeEvery)
	made.at = made.at.Add(time.Duration(back) * domain.ProfileChangeEvery)
	if made.spent = max(0, made.spent-back); made.spent == 0 {
		made.at = now
	}
	if made.spent >= domain.ProfileChanges {
		return &domain.TooMany{Wait: made.at.Add(domain.ProfileChangeEvery).Sub(now)}
	}
	made.spent++
	return nil
}

// All are everybody's profiles, for the owner: the home's first, then those
// under each guest. What has stayed its time after a guest's last day is
// not among them, whether it was taken out yet or not.
func (p *Profiles) All(token string) ([]domain.Profile, error) {
	if err := p.owner.SignedIn(token); err != nil {
		return nil, err
	}
	gone := p.keptNoLonger()
	var profiles []domain.Profile
	for _, profile := range p.records.AllProfiles() {
		if !gone[profile.Guest] {
			profiles = append(profiles, profile)
		}
	}
	return profiles, nil
}

// Forget is the owner taking a profile out, with what is kept of where its
// films and episodes stand: one of the home's, where guest is nothing, or
// one under a guest. It narrows what the server keeps, and wants a sign-in.
func (p *Profiles) Forget(token, guest, id string) error {
	if err := p.owner.SignedIn(token); err != nil {
		return err
	}
	had, err := p.places.without(guest, id, func() (bool, error) { return p.records.RemoveProfile(guest, id) })
	if err == nil && !had {
		return domain.ErrNoSuchProfile
	}
	return err
}

// keptNoLonger are the guests of whom nothing is kept any longer: their
// last day ended KeptAfterLastDay ago.
func (p *Profiles) keptNoLonger() map[string]bool {
	now := p.clock.Now()
	gone := map[string]bool{}
	for _, guest := range p.guests.records.Guests() {
		if guest.KeptNoLonger(now) {
			gone[guest.ID] = true
		}
	}
	return gone
}

// Sweep takes out what has stayed its time: the profiles under every guest
// whose last day ended KeptAfterLastDay ago, with what is kept of where
// their films and episodes stand. Their devices stay paired, and a guest
// who is given another day begins with nothing kept.
func (p *Profiles) Sweep() error {
	guests := map[string]bool{}
	for _, guest := range p.guests.records.Guests() {
		guests[guest.ID] = true
	}
	p.mu.Lock()
	for id := range p.changed {
		if !guests[id] {
			delete(p.changed, id)
		}
	}
	p.mu.Unlock()
	for id := range p.keptNoLonger() {
		if err := p.places.withoutUnder(id, func() error { return p.records.RemoveProfilesOf(id) }); err != nil {
			return err
		}
	}
	return nil
}
