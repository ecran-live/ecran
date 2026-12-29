package acts

import (
	"errors"
	"time"

	"ecran.live/server/internal/domain"
)

// The history of a profile's plays: the acts of Standings that keep it. The
// server makes a line of what a device says it plays itself, as it tells
// where the film stands; a device of the profile's people asks for the
// lines, a page at a time, and forgets one or all. The owner is told how
// many there are (HowMany), and never which.
//
// They share the hold of the places: a profile that goes takes both in it.

// heldHistory is a history a play is moving, and since when it is held
// unwritten.
type heldHistory struct {
	history domain.History
	since   time.Time
}

// hear takes into a profile's history what a device said it plays itself.
// A line that begins, and one that comes to its credits, is written at
// once; a play that goes on is held until it stands.
func (p *Standings) hear(device domain.Device, profile string, played []domain.Standing, now time.Time) error {
	if len(played) == 0 {
		return nil
	}
	of := domain.StandingsOf{Guest: device.Guest, Profile: profile}
	history, err := p.historyToChange(of)
	if err != nil {
		return err
	}
	most := domain.LineUnchanged
	for _, one := range played {
		next, change, err := history.Heard(device.ID, one, p.random)
		if err != nil {
			return err
		}
		history, most = next, max(most, change)
	}
	switch most {
	case domain.LineBegan:
		return p.keepHistory(of, history)
	case domain.LineWentOn:
		if held := p.held[of]; held != nil {
			held.history = history
		} else {
			p.held[of] = &heldHistory{history: history, since: now}
		}
	}
	return nil
}

// historyAsItIs is a profile's history as it is now: what a play is moving,
// or what is kept. It changes nothing: what cannot be read is a failure,
// and stays where it is.
func (p *Standings) historyAsItIs(of domain.StandingsOf) (domain.History, error) {
	if held := p.held[of]; held != nil {
		return held.history, nil
	}
	return p.kept.History(of.Guest, of.Profile)
}

// historyToChange is a profile's history for what is about to change it.
// What cannot be read is not written over: it is moved out of the way as it
// is, and the history begins again.
func (p *Standings) historyToChange(of domain.StandingsOf) (domain.History, error) {
	history, err := p.historyAsItIs(of)
	if errors.Is(err, domain.ErrHistoryUnreadable) {
		p.report("%v", err)
		return domain.History{}, p.kept.SetHistoryAside(of.Guest, of.Profile)
	}
	return history, err
}

// keepHistory writes a profile's history, which is then held no longer.
func (p *Standings) keepHistory(of domain.StandingsOf, history domain.History) error {
	if err := p.kept.KeepHistory(of.Guest, of.Profile, history); err != nil {
		return err
	}
	delete(p.held, of)
	return nil
}

// Rest writes the histories whose plays stand, and those that were held
// their longest: it is looked for now and again, so that a play that goes
// on is not written twice a minute.
func (p *Standings) Rest() error {
	return p.rest(false)
}

// Settle writes every history that is held: the server ends.
func (p *Standings) Settle() error {
	return p.rest(true)
}

func (p *Standings) rest(all bool) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	var failed error
	for of, held := range p.held {
		if !all && !held.history.Stands(now) && now.Before(held.since.Add(domain.LineHeldMost)) {
			continue
		}
		if err := p.keepHistory(of, held.history); err != nil && failed == nil {
			failed = err
		}
	}
	return failed
}

// LineTold is a line of a history as a device is told it.
type LineTold struct {
	domain.HistoryLine
	// On is the device it played on, as it is called today; nil of one that
	// is no longer paired, of which nothing is kept to say.
	On *domain.Device
	// Here: it played on the device that asks.
	Here bool
}

// HistoryTold is a page of a profile's history.
type HistoryTold struct {
	// Lines are the plays, the one that began last first.
	Lines []LineTold
	// More is the mark for the lines before these; nothing where these are
	// the last.
	More string
	// Now is the moment it is so, against which a line says how long ago
	// its play began.
	Now time.Time
}

// History is a device asking for a profile's plays, of a profile of whose
// it is: from the newest, or the ones before a mark an earlier answer
// handed over. It changes nothing.
func (p *Standings) History(device domain.Device, profile, before string) (HistoryTold, error) {
	if _, err := p.guests.held(device); err != nil {
		return HistoryTold{}, err
	}
	if _, err := domain.ReadProfileID(profile); err != nil {
		return HistoryTold{}, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return HistoryTold{}, domain.ErrNoSuchProfile
	}
	history, err := p.historyAsItIs(domain.StandingsOf{Guest: device.Guest, Profile: profile})
	if err != nil {
		return HistoryTold{}, err
	}
	lines, more, err := history.Page(before)
	if err != nil {
		return HistoryTold{}, err
	}
	told := HistoryTold{Lines: make([]LineTold, 0, len(lines)), More: more, Now: p.clock.Now()}
	for _, line := range lines {
		one := LineTold{HistoryLine: line, Here: line.Device == device.ID}
		// The name is looked up now, and only of a device of the same
		// people: a line is told nothing of anybody else's.
		if on, found := p.devices.Device(line.Device); found && on.Guest == device.Guest {
			one.On = &on
		}
		told.Lines = append(told.Lines, one)
	}
	return told, nil
}

// ForgetLine is a device taking one play out of a profile's history, of a
// profile of whose it is. Where the film stands is another thing, and
// stays. One that is not there is no failure.
func (p *Standings) ForgetLine(device domain.Device, profile, line string) error {
	// What is refused is no write, and is not counted.
	if !domain.IsLineID(line) {
		return domain.ErrNotALine
	}
	return p.forget(device, profile, func(of domain.StandingsOf) error {
		history, err := p.historyToChange(of)
		if err != nil {
			return err
		}
		next, had := history.Without(line)
		if !had {
			return nil
		}
		return p.keepHistory(of, next)
	})
}

// ForgetHistory is a device taking every play out of a profile's history,
// with what was set aside of it.
func (p *Standings) ForgetHistory(device domain.Device, profile string) error {
	return p.forget(device, profile, func(of domain.StandingsOf) error {
		delete(p.held, of)
		return p.kept.RemoveHistory(of.Guest, of.Profile)
	})
}

// forget holds a forgetting as a tell is held (change): the device's guest
// looked up, a guest's counted with their tells, the profile one of whose
// the device is.
func (p *Standings) forget(device domain.Device, profile string, forget func(of domain.StandingsOf) error) error {
	return p.change(device, profile, nil, forget)
}
