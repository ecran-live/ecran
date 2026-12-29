package acts

import (
	"errors"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Places are the acts on where a person's films and episodes stand, on the
// history of their plays (history.go), and on their list and what they
// chose (chosen.go). A device's: it tells the places
// of a profile of whose it is, and is told what changed of them since it
// last asked. The owner's: how many each profile has, and never which.
//
// What a device may do here is looked up at every use, as everything of a
// guest's is, and a profile is one of whose the device is or it is none.
type Standings struct {
	owner    *Owner
	profiles domain.ProfileRecords
	kept     domain.WatchedRecords
	devices  domain.DeviceRecords
	guests   *Guests
	clock    domain.Clock
	random   domain.Random
	report   func(format string, args ...any)

	// mu holds one change of what is kept at a time: a tell reads a
	// profile's places, takes in what was told and writes them, and a
	// profile that goes takes its places in the same hold, so that no tell
	// lands between the two.
	mu sync.Mutex
	// told is what each guest told lately, in memory alone.
	told map[string]*standingTells
	// held are the histories a play is moving, in memory until the play
	// stands: a play says where it is twice a minute, and its line is not
	// written for each.
	held map[domain.StandingsOf]*heldHistory
}

// standingTells is how many tells a guest's devices made that are not given
// back yet, counted at a moment.
type standingTells struct {
	spent int
	at    time.Time
}

// NewStandings puts the acts together. report is told, in the server's own
// words and by a file's name on the disk, of what was kept and could not be
// read.
func NewStandings(owner *Owner, profiles domain.ProfileRecords, kept domain.WatchedRecords, devices domain.DeviceRecords, guests *Guests, clock domain.Clock, random domain.Random, report func(format string, args ...any)) *Standings {
	return &Standings{owner: owner, profiles: profiles, kept: kept, devices: devices, guests: guests, clock: clock, random: random, report: report,
		told: map[string]*standingTells{}, held: map[domain.StandingsOf]*heldHistory{}}
}

// StandingSaid is what a device says of a place.
type StandingSaid struct {
	Kind, IMDb       string
	Season, Episode  *int
	State            string
	Position, Length float64
	// Ago is how long ago it was so, in seconds.
	Ago *int64
	// Here: the device plays it itself. A line of the profile's history is
	// made of it.
	Here bool
}

// Tell is a device saying where films and episodes stand for a profile of
// whose it is: each is kept unless what is kept of it is as late or later.
// What the device says it plays itself is a word of a play, and the
// profile's history hears it.
func (p *Standings) Tell(device domain.Device, profile string, said []StandingSaid) error {
	guest, err := p.guests.held(device)
	if err != nil {
		return err
	}
	if _, err := domain.ReadProfileID(profile); err != nil {
		return err
	}
	if len(said) == 0 || len(said) > domain.StandingsToldMost {
		return domain.ErrNotAStanding
	}
	now := p.clock.Now()
	told := make([]domain.Standing, 0, len(said))
	var played []domain.Standing
	for _, one := range said {
		asked, err := domain.ReadAsked(one.Kind, one.IMDb, one.Season, one.Episode)
		if err != nil {
			return domain.ErrNotAStanding
		}
		place, err := domain.ReadStanding(asked, one.State, one.Position, one.Length, one.Ago, now)
		if err != nil {
			return err
		}
		if one.Here {
			// Nobody plays what was forgotten.
			if place.State == domain.StandsForgotten {
				return domain.ErrNotAStanding
			}
			played = append(played, place)
		}
		told = append(told, place)
	}
	if err := p.count(guest, now); err != nil {
		return err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return domain.ErrNoSuchProfile
	}
	places, err := p.kept.Standings(device.Guest, profile)
	if errors.Is(err, domain.ErrStandingsUnreadable) {
		// What cannot be read is not written over: it is moved out of the
		// way as it is, and the profile begins again with what its devices
		// tell.
		p.report("%v", err)
		places, err = domain.Standings{}, p.kept.SetStandingsAside(device.Guest, profile)
	}
	if err != nil {
		return err
	}
	if places.ID == "" {
		if places.ID, err = domain.NewStandingsID(p.random); err != nil {
			return err
		}
	}
	if next, changed := places.Told(told); changed {
		if err := p.kept.KeepStandings(device.Guest, profile, next); err != nil {
			return err
		}
	}
	return p.hear(device, profile, played, now)
}

// StandingsSince is what a device is told of a profile's places.
type StandingsSince struct {
	// Changed are the places that changed since the device's mark, the
	// first changed first; all of them where Whole.
	Changed []domain.Standing
	// Mark is what the device says next time.
	Mark string
	// Whole: the device's mark was none this server knows, and it is told
	// everything.
	Whole bool
	// Now is the moment it is so, against which a place says how long ago
	// it was left.
	Now time.Time
}

// Since is a device asking what changed of a profile's places since a mark
// it was handed, or for all of them with none. It changes nothing.
func (p *Standings) Since(device domain.Device, profile, mark string) (StandingsSince, error) {
	if _, err := p.guests.held(device); err != nil {
		return StandingsSince{}, err
	}
	if _, err := domain.ReadProfileID(profile); err != nil {
		return StandingsSince{}, err
	}
	if mark != "" && !domain.IsMark(mark) {
		return StandingsSince{}, domain.ErrNotAMark
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return StandingsSince{}, domain.ErrNoSuchProfile
	}
	places, err := p.kept.Standings(device.Guest, profile)
	if err != nil {
		return StandingsSince{}, err
	}
	now := p.clock.Now()
	// A line that has said "forgotten" its time is no longer said, whether
	// it was taken out yet or not.
	places, _ = places.Swept(now)
	changed, whole := places.Since(mark)
	return StandingsSince{Changed: changed, Mark: places.Mark(), Whole: whole, Now: now}, nil
}

// has says whether a profile is one of the home's, where guest is nothing,
// or one under a guest.
func (p *Standings) has(guest, profile string) bool {
	return slices.ContainsFunc(p.profiles.Profiles(guest), func(kept domain.Profile) bool { return kept.ID == profile })
}

// count counts one tell of a guest's: so many in a row, and then one now
// and again. Of the home's devices nothing is counted.
func (p *Standings) count(guest *domain.Guest, now time.Time) error {
	if guest == nil {
		return nil
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	made := p.told[guest.ID]
	if made == nil {
		made = &standingTells{at: now}
		p.told[guest.ID] = made
	}
	// What was given back since it was last counted.
	back := int(now.Sub(made.at) / domain.StandingTellEvery)
	made.at = made.at.Add(time.Duration(back) * domain.StandingTellEvery)
	if made.spent = max(0, made.spent-back); made.spent == 0 {
		made.at = now
	}
	if made.spent >= domain.StandingTells {
		return &domain.TooMany{Wait: made.at.Add(domain.StandingTellEvery).Sub(now)}
	}
	made.spent++
	return nil
}

// Watched is how much is kept of what a profile watched, as the owner is
// told it: numbers, and never which.
type Watched struct {
	// Titles is how many films and episodes have a place kept.
	Titles int
	// Plays is how many lines its history has.
	Plays int
	// Listed is how many titles are on its list.
	Listed int
}

// HowMany is, for the owner, how many films and episodes each profile has a
// place kept of, how many plays its history has and how many titles are on
// its list: three numbers a profile, and never which, when or on what. Of
// what a profile chose nothing is said. Of what cannot be read no number is
// said.
func (p *Standings) HowMany(token string) (map[domain.StandingsOf]Watched, error) {
	if err := p.owner.SignedIn(token); err != nil {
		return nil, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	watched := map[domain.StandingsOf]Watched{}
	for _, profile := range p.profiles.AllProfiles() {
		of := domain.StandingsOf{Guest: profile.Guest, Profile: profile.ID}
		var kept Watched
		if places, err := p.kept.Standings(profile.Guest, profile.ID); err == nil {
			places, _ = places.Swept(now)
			kept.Titles = places.Count()
		}
		if history, err := p.historyAsItIs(of); err == nil {
			kept.Plays = len(history.Lines)
		}
		if list, err := p.kept.MyList(profile.Guest, profile.ID); err == nil {
			kept.Listed = list.Count()
		}
		watched[of] = kept
	}
	return watched, nil
}

// without takes a profile out with its places, its history, its list and
// what it chose, in one hold. remove takes the profile out of the records and says whether there
// was one.
func (p *Standings) without(guest, profile string, remove func() (bool, error)) (bool, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	had, err := remove()
	if err != nil {
		return had, err
	}
	delete(p.held, domain.StandingsOf{Guest: guest, Profile: profile})
	return had, p.removeKept(guest, profile)
}

// removeKept takes out everything that is kept of a profile beside the
// records.
func (p *Standings) removeKept(guest, profile string) error {
	return errors.Join(p.kept.RemoveStandings(guest, profile), p.kept.RemoveHistory(guest, profile),
		p.kept.RemoveMyList(guest, profile), p.kept.RemoveChoices(guest, profile))
}

// withoutUnder takes out everything kept under a guest, with whatever
// remove takes out of the records.
func (p *Standings) withoutUnder(guest string, remove func() error) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	delete(p.told, guest)
	if err := remove(); err != nil {
		return err
	}
	for of := range p.held {
		if of.Guest == guest {
			delete(p.held, of)
		}
	}
	return p.kept.RemoveStandingsUnder(guest)
}

// Sweep takes out what has stayed its time or is nobody's: the lines that
// have said "forgotten" for ForgottenKept, of places and of a list, and
// what is kept of a profile, or under a guest, that the records no longer
// have: its history, its list and what it chose with its places. Such a
// thing is reached by nobody from the moment its profile or its guest went;
// it is still there only where the server stopped between the two. What
// cannot be read is set aside as it is.
func (p *Standings) Sweep() error {
	p.mu.Lock()
	defer p.mu.Unlock()
	kept, err := p.kept.StandingsKept()
	if err != nil {
		return err
	}
	guests := map[string]bool{"": true}
	for _, guest := range p.guests.records.Guests() {
		guests[guest.ID] = true
	}
	for id := range p.told {
		if !guests[id] {
			delete(p.told, id)
		}
	}
	profiles := map[domain.StandingsOf]bool{}
	for _, profile := range p.profiles.AllProfiles() {
		profiles[domain.StandingsOf{Guest: profile.Guest, Profile: profile.ID}] = true
	}
	now := p.clock.Now()
	var failed error
	note := func(err error) {
		if err != nil && failed == nil {
			failed = err
		}
	}
	for _, of := range kept {
		switch {
		case !guests[of.Guest]:
			note(p.kept.RemoveStandingsUnder(of.Guest))
			guests[of.Guest] = true
		case of.Profile == "":
			// A guest's folder with nothing in it: it goes with the guest.
		case !profiles[of]:
			note(p.removeKept(of.Guest, of.Profile))
		default:
			p.sweepChosen(of, now, note)
			// A history that cannot be read is set aside as it is, as places
			// are.
			if _, held := p.held[of]; !held {
				if _, err := p.historyToChange(of); err != nil {
					note(err)
				}
			}
			places, err := p.kept.Standings(of.Guest, of.Profile)
			if errors.Is(err, domain.ErrStandingsUnreadable) {
				p.report("%v", err)
				note(p.kept.SetStandingsAside(of.Guest, of.Profile))
				continue
			}
			if err != nil {
				note(err)
				continue
			}
			if swept, changed := places.Swept(now); changed {
				note(p.kept.KeepStandings(of.Guest, of.Profile, swept))
			}
		}
	}
	return failed
}

// latest are the last plays of a profile of whose a device is, each title's
// one: what the rules of what a press does read (next.go). The device was
// held already.
func (p *Standings) latest(device domain.Device, profile string) ([]domain.Standing, error) {
	if _, err := domain.ReadProfileID(profile); err != nil {
		return nil, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return nil, domain.ErrNoSuchProfile
	}
	places, err := p.kept.Standings(device.Guest, profile)
	if err != nil {
		return nil, err
	}
	return places.Latest(), nil
}
