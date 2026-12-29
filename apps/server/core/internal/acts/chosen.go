package acts

import (
	"errors"
	"time"

	"ecran.live/server/internal/domain"
)

// A profile's list and what it chose: the acts of Standings that keep them.
// A device tells what was put on the list or taken off it, and what was
// chosen, of a profile of whose it is, and is told what changed since it
// last asked. The owner is told how many titles are on a list (HowMany),
// never which, and nothing of what was chosen.
//
// They are held as the places are, and share their hold: a profile that
// goes takes all of it in one.

// change holds a change of what is kept of a profile as a tell of places is
// held: the device's guest looked up, the profile's id held, what was said
// read before anything is counted, a guest's change counted with their
// tells, and the profile one of whose the device is. What is refused is no
// write, and is not counted.
func (p *Standings) change(device domain.Device, profile string, read func(now time.Time) error, change func(of domain.StandingsOf) error) error {
	guest, err := p.guests.held(device)
	if err != nil {
		return err
	}
	if _, err := domain.ReadProfileID(profile); err != nil {
		return err
	}
	now := p.clock.Now()
	if read != nil {
		if err := read(now); err != nil {
			return err
		}
	}
	if err := p.count(guest, now); err != nil {
		return err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return domain.ErrNoSuchProfile
	}
	return change(domain.StandingsOf{Guest: device.Guest, Profile: profile})
}

// asking holds a question about what is kept of a profile as one about its
// places is held, and answers it in the hold of the places. It counts
// nothing: asking changes nothing.
func (p *Standings) asking(device domain.Device, profile, mark string, answer func(of domain.StandingsOf, now time.Time) error) error {
	if _, err := p.guests.held(device); err != nil {
		return err
	}
	if _, err := domain.ReadProfileID(profile); err != nil {
		return err
	}
	if mark != "" && !domain.IsMark(mark) {
		return domain.ErrNotAMark
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.has(device.Guest, profile) {
		return domain.ErrNoSuchProfile
	}
	return answer(domain.StandingsOf{Guest: device.Guest, Profile: profile}, p.clock.Now())
}

// ListSaid is what a device says of a line of a list.
type ListSaid struct {
	Kind, IMDb string
	State      string
	// Ago is how long ago it was so, in seconds.
	Ago *int64
}

// TellList is a device saying what was put on a profile's list and what
// was taken off it: each is kept unless what is kept of the same title is
// as late or later.
func (p *Standings) TellList(device domain.Device, profile string, said []ListSaid) error {
	var told []domain.ListLine
	read := func(now time.Time) error {
		if len(said) == 0 || len(said) > domain.MyListToldMost {
			return domain.ErrNotAListLine
		}
		for _, one := range said {
			line, err := domain.ReadListLine(domain.Title{Kind: domain.TitleKind(one.Kind), IMDb: one.IMDb}, one.State, one.Ago, now)
			if err != nil {
				return err
			}
			told = append(told, line)
		}
		return nil
	}
	return p.change(device, profile, read, func(of domain.StandingsOf) error {
		list, err := p.kept.MyList(of.Guest, of.Profile)
		if errors.Is(err, domain.ErrListUnreadable) {
			// What cannot be read is not written over: it is moved out of
			// the way as it is, and the list begins again with what its
			// devices tell.
			p.report("%v", err)
			list, err = domain.MyList{}, p.kept.SetMyListAside(of.Guest, of.Profile)
		}
		if err != nil {
			return err
		}
		if list.ID == "" {
			if list.ID, err = domain.NewStandingsID(p.random); err != nil {
				return err
			}
		}
		if next, changed := list.Told(told); changed {
			return p.kept.KeepMyList(of.Guest, of.Profile, next)
		}
		return nil
	})
}

// ListSince is what a device is told of a profile's list.
type ListSince struct {
	// Changed are the lines that changed since the device's mark, the
	// first changed first; all of them where Whole.
	Changed []domain.ListLine
	// Mark is what the device says next time.
	Mark string
	// Whole: the device's mark was none this server knows, and it is told
	// everything.
	Whole bool
	// Now is the moment it is so, against which a line says how long ago
	// it was so.
	Now time.Time
}

// ListSince is a device asking what changed of a profile's list since a
// mark it was handed, or for all of it with none. It changes nothing.
func (p *Standings) ListSince(device domain.Device, profile, mark string) (ListSince, error) {
	var since ListSince
	err := p.asking(device, profile, mark, func(of domain.StandingsOf, now time.Time) error {
		list, err := p.kept.MyList(of.Guest, of.Profile)
		if err != nil {
			return err
		}
		// A line that has said "off" its time is no longer said, whether
		// it was taken out yet or not.
		list, _ = list.Swept(now)
		changed, whole := list.Since(mark)
		since = ListSince{Changed: changed, Mark: list.Mark(), Whole: whole, Now: now}
		return nil
	})
	return since, err
}

// ChoicesSaid is what a device says of a profile's choices: each of the
// first four where it has something to say.
type ChoicesSaid struct {
	Subtitles *SubtitlesSaid
	Look      *LookSaid
	Intros    *IntrosSaid
	Cleared   *ClearedSaid
	// Tracks are what was chosen a title. None said is nothing; none in
	// what was said is no telling.
	Tracks []TracksSaid
}

// SubtitlesSaid is which subtitles are on by themselves, as a device says
// it: a language, or that there are none.
type SubtitlesSaid struct {
	Language *string
	Off      *bool
	Ago      *int64
}

// LookSaid is how the subtitles are drawn, as a device says it.
type LookSaid struct {
	Size       string
	Background *bool
	Ago        *int64
}

// IntrosSaid is whether intros are gone past by themselves, as a device
// says it.
type IntrosSaid struct {
	Skip *bool
	Ago  *int64
}

// ClearedSaid is a device saying that what was chosen for its people's
// titles was cleared.
type ClearedSaid struct {
	Ago *int64
}

// TracksSaid is what was chosen for a title, as a device says it.
type TracksSaid struct {
	IMDb             string
	Audio, Subtitles *domain.WishSaid
	Ago              *int64
}

// TellChoices is a device saying what somebody chose on it, of a profile of
// whose it is: each is kept unless what is kept of the same is as late or
// later.
func (p *Standings) TellChoices(device domain.Device, profile string, said ChoicesSaid) error {
	var told domain.ChoicesTold
	read := func(now time.Time) error {
		if (said.Tracks != nil && len(said.Tracks) == 0) || len(said.Tracks) > domain.TrackChoicesToldMost {
			return domain.ErrNotAChoice
		}
		if one := said.Subtitles; one != nil {
			choice, err := domain.ReadSubtitlesChoice(one.Language, one.Off, one.Ago, now)
			if err != nil {
				return err
			}
			told.Subtitles = &choice
		}
		if one := said.Look; one != nil {
			choice, err := domain.ReadLookChoice(one.Size, one.Background, one.Ago, now)
			if err != nil {
				return err
			}
			told.Look = &choice
		}
		if one := said.Intros; one != nil {
			choice, err := domain.ReadIntrosChoice(one.Skip, one.Ago, now)
			if err != nil {
				return err
			}
			told.Intros = &choice
		}
		if one := said.Cleared; one != nil {
			at, err := domain.ReadCleared(one.Ago, now)
			if err != nil {
				return err
			}
			told.Cleared = &at
		}
		for _, one := range said.Tracks {
			choice, err := domain.ReadTrackChoice(one.IMDb, one.Audio, one.Subtitles, one.Ago, now)
			if err != nil {
				return err
			}
			told.Tracks = append(told.Tracks, choice)
		}
		if told.Nothing() {
			return domain.ErrNotAChoice
		}
		return nil
	}
	return p.change(device, profile, read, func(of domain.StandingsOf) error {
		choices, err := p.kept.Choices(of.Guest, of.Profile)
		if errors.Is(err, domain.ErrChoicesUnreadable) {
			p.report("%v", err)
			choices, err = domain.Choices{}, p.kept.SetChoicesAside(of.Guest, of.Profile)
		}
		if err != nil {
			return err
		}
		if choices.ID == "" {
			if choices.ID, err = domain.NewStandingsID(p.random); err != nil {
				return err
			}
		}
		if next, changed := choices.Told(told); changed {
			return p.kept.KeepChoices(of.Guest, of.Profile, next)
		}
		return nil
	})
}

// ChoicesSince is what a device is told of a profile's choices.
type ChoicesSince struct {
	// Changed is what changed since the device's mark; everything where
	// Whole.
	Changed domain.ChoicesTold
	// Mark is what the device says next time.
	Mark string
	// Whole: the device's mark was none this server knows, and it is told
	// everything.
	Whole bool
	// Now is the moment it is so, against which a choice says how long ago
	// it was made.
	Now time.Time
}

// ChoicesSince is a device asking what changed of what a profile chose
// since a mark it was handed, or for all of it with none. It changes
// nothing.
func (p *Standings) ChoicesSince(device domain.Device, profile, mark string) (ChoicesSince, error) {
	var since ChoicesSince
	err := p.asking(device, profile, mark, func(of domain.StandingsOf, now time.Time) error {
		choices, err := p.kept.Choices(of.Guest, of.Profile)
		if err != nil {
			return err
		}
		changed, whole := choices.Since(mark)
		since = ChoicesSince{Changed: changed, Mark: choices.Mark(), Whole: whole, Now: now}
		return nil
	})
	return since, err
}

// sweepChosen takes out of a profile's list the lines that have said "off"
// their time, and sets aside as it is what cannot be read of its list or of
// its choices.
func (p *Standings) sweepChosen(of domain.StandingsOf, now time.Time, note func(error)) {
	list, err := p.kept.MyList(of.Guest, of.Profile)
	switch {
	case errors.Is(err, domain.ErrListUnreadable):
		p.report("%v", err)
		note(p.kept.SetMyListAside(of.Guest, of.Profile))
	case err != nil:
		note(err)
	default:
		if swept, changed := list.Swept(now); changed {
			note(p.kept.KeepMyList(of.Guest, of.Profile, swept))
		}
	}
	if _, err := p.kept.Choices(of.Guest, of.Profile); errors.Is(err, domain.ErrChoicesUnreadable) {
		p.report("%v", err)
		note(p.kept.SetChoicesAside(of.Guest, of.Profile))
	} else {
		note(err)
	}
}
