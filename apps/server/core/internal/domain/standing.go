package domain

import (
	"encoding/hex"
	"slices"
	"strconv"
	"strings"
	"time"
)

// A standing is how a film or an episode stands for a profile: left at a
// second of its length, watched, or forgotten. It is what the contract
// calls a place; here a Place is a folder of the machine's, so this has
// another word. A device tells it, and every device of the same home, or of
// the same guest, is told it in turn, so that what was left on one goes on
// at its minute on another.
//
// The server keeps of it an id and numbers: never a title's name, never
// which file it played from, never which device. It judges nothing: whether
// a play is far enough in to matter, or near enough its end to count as
// watched, is the device's to say, which knows the file.

const (
	// StandingsMost is how many places a profile has: the newest, the
	// forgotten among them, and the oldest dropped.
	StandingsMost = 500
	// StandingsToldMost is how many places a device tells at once: what fits
	// the most that is read of what an app sends.
	StandingsToldMost = 20
	// StandingLongest is the longest a film or an episode is taken to be.
	StandingLongest = 48 * time.Hour
	// StandingAgoMost is the longest ago a place may be said to have been
	// left.
	StandingAgoMost = 10 * 365 * 24 * time.Hour
	// ForgottenKept is how long a place that was forgotten is remembered as
	// forgotten, so that every device of its people hears of it. Past it
	// the line goes, and the title is named nowhere.
	ForgottenKept = 30 * 24 * time.Hour

	// StandingTells is how many times in a row a guest's devices may tell
	// places, and StandingTellEvery how soon each of them is given back: every
	// tell is a write, and a guest without a bound would have the server
	// write without end. A play tells twice a minute.
	StandingTells     = 60
	StandingTellEvery = 10 * time.Second

	// standingsIDBytes is how long the word is that tells one keeping of a
	// profile's places from another.
	standingsIDBytes = 8
	// markMaxBytes is the most a mark has.
	markMaxBytes = 64
)

// StandingState is how a film or an episode stands, as the contract writes it.
type StandingState string

// The states of a place.
const (
	// Left: it stands at a second of its length, to go on from.
	StandsLeft StandingState = "left"
	// Watched: it was played to its credits.
	StandsWatched StandingState = "watched"
	// Forgotten: its people took it out. The line says that there is
	// nothing to go on from, to a device that still has something.
	StandsForgotten StandingState = "forgotten"
)

// Standing is one of them.
type Standing struct {
	// Asked is the film, or the series and one of its episodes.
	Asked
	State StandingState
	// Position is where it stands, in seconds, where it was left; and
	// Length how long it is, where that is known.
	Position, Length float64
	// At is the moment it was so, by the server's own clock.
	At time.Time
	// Change is the count of its profile's changes at which it was kept.
	Change uint64
}

// NewStanding holds a place to its bounds: one that was left stands inside its
// length, one that was watched has no second to go on from, and one that was
// forgotten says nothing but that.
func NewStanding(asked Asked, state StandingState, position, length float64) (Standing, error) {
	longest := StandingLongest.Seconds()
	switch state {
	case StandsLeft:
		// Written so that what is no number at all is refused with what is
		// out of bounds.
		if !(position > 0 && length > 0 && position <= length && length <= longest) {
			return Standing{}, ErrNotAStanding
		}
	case StandsWatched:
		if position != 0 || !(length >= 0 && length <= longest) {
			return Standing{}, ErrNotAStanding
		}
	case StandsForgotten:
		if position != 0 || length != 0 {
			return Standing{}, ErrNotAStanding
		}
	default:
		return Standing{}, ErrNotAStanding
	}
	return Standing{Asked: asked, State: state, Position: position, Length: length}, nil
}

// ReadStanding is a place as a device says it. The device says how long ago it
// was so, in seconds, and the moment is written by the server's own clock:
// nothing a device says is of the future, and a device whose clock is wrong
// puts no place before another's.
func ReadStanding(asked Asked, state string, position, length float64, ago *int64, now time.Time) (Standing, error) {
	at, said := saidAgo(ago, now)
	if !said {
		return Standing{}, ErrNotAStanding
	}
	place, err := NewStanding(asked, StandingState(state), position, length)
	if err != nil {
		return Standing{}, err
	}
	place.At = at
	return place, nil
}

// saidAgo is the moment a device means by how long ago, in whole seconds, by
// the server's own clock; and whether it said one that may be: never of the
// future, and StandingAgoMost at the most.
func saidAgo(ago *int64, now time.Time) (time.Time, bool) {
	if ago == nil || *ago < 0 || *ago > int64(StandingAgoMost/time.Second) {
		return time.Time{}, false
	}
	return now.Add(-time.Duration(*ago) * time.Second), true
}

// Ago is how long ago a place was so, in whole seconds, for a device that
// is told it: never before now.
func (p Standing) Ago(now time.Time) int64 {
	return max(0, int64(now.Sub(p.At)/time.Second))
}

// Standings are a profile's as they are kept.
type Standings struct {
	// ID tells this keeping from another one of the same profile: it is
	// made with the first place, and a profile whose places went and came
	// again has another.
	ID string
	// Changes is how many times they changed.
	Changes uint64
	// All are the places, one a film or an episode.
	All []Standing
}

// NewStandingsID makes the word that tells one keeping from another.
func NewStandingsID(random Random) (string, error) {
	raw, err := random.Bytes(standingsIDBytes)
	if err != nil {
		return "", err
	}
	return hex.EncodeToString(raw), nil
}

// IsStandingsID says whether a word is one NewStandingsID makes.
func IsStandingsID(id string) bool {
	raw, err := hex.DecodeString(id)
	return err == nil && len(raw) == standingsIDBytes && id == strings.ToLower(id)
}

// Told are the places with what a device told taken in: **the later moment
// stands.** A place told that is no later than what is kept of the same film
// or episode changes nothing, so that what a device says late, or twice,
// takes nothing newer away. Past StandingsMost the oldest go. It says whether
// anything changed.
func (p Standings) Told(told []Standing) (Standings, bool) {
	next := Standings{ID: p.ID, Changes: p.Changes, All: slices.Clone(p.All)}
	changed := false
	for _, place := range told {
		at := slices.IndexFunc(next.All, func(kept Standing) bool { return kept.Asked == place.Asked })
		if at >= 0 && !place.At.After(next.All[at].At) {
			continue
		}
		next.Changes++
		place.Change = next.Changes
		if at >= 0 {
			next.All[at] = place
		} else {
			next.All = append(next.All, place)
		}
		changed = true
	}
	if !changed {
		return p, false
	}
	if over := len(next.All) - StandingsMost; over > 0 {
		slices.SortStableFunc(next.All, func(a, b Standing) int { return a.At.Compare(b.At) })
		next.All = next.All[over:]
	}
	slices.SortFunc(next.All, func(a, b Standing) int {
		switch {
		case a.Change < b.Change:
			return -1
		case a.Change > b.Change:
			return 1
		}
		return 0
	})
	return next, true
}

// Swept are the places without the lines that have said "forgotten" for
// ForgottenKept: every device that looked in that time heard it, and the
// title is then named nowhere. It says whether any went.
func (p Standings) Swept(now time.Time) (Standings, bool) {
	stays := func(place Standing) bool {
		return place.State != StandsForgotten || now.Before(place.At.Add(ForgottenKept))
	}
	if !slices.ContainsFunc(p.All, func(place Standing) bool { return !stays(place) }) {
		return p, false
	}
	next := Standings{ID: p.ID, Changes: p.Changes}
	for _, place := range p.All {
		if stays(place) {
			next.All = append(next.All, place)
		}
	}
	return next, true
}

// Standing is how many films and episodes have a place kept that is not a
// forgotten one: what the owner's page says of a profile, and no more.
func (p Standings) Count() int {
	n := 0
	for _, place := range p.All {
		if place.State != StandsForgotten {
			n++
		}
	}
	return n
}

// Mark is the word a device is handed with its places and says back to be
// told what changed since: which keeping it is, and at which change. It is
// the server's own, and nothing in it is for a device to read.
func (p Standings) Mark() string {
	return markOf(p.ID, p.Changes)
}

// markOf is the mark of a keeping at a count of its changes: of a profile's
// places, its list or its choices, each of which has marks of its own.
func markOf(id string, changes uint64) string {
	if id == "" {
		return "0"
	}
	return id + "-" + strconv.FormatUint(changes, 10)
}

// markKnown is the count of changes a mark names, and whether it is a mark
// of this keeping: one of another keeping, or of a change this one has not
// come to, is none it knows.
func markKnown(mark, id string, changes uint64) (uint64, bool) {
	of, count, found := strings.Cut(mark, "-")
	at, err := strconv.ParseUint(count, 10, 64)
	if !found || err != nil || of != id || id == "" || at > changes {
		return 0, false
	}
	return at, true
}

// IsMark says whether a word has the shape of a mark: a few small letters,
// digits and dashes. One that has it and is none of this server's is no
// failure: the device is told everything.
func IsMark(mark string) bool {
	if mark == "" || len(mark) > markMaxBytes {
		return false
	}
	return strings.Trim(mark, "abcdefghijklmnopqrstuvwxyz0123456789-") == ""
}

// Since are the places that changed since a mark, the first changed first,
// and whether that is all of them: a mark of another keeping, or of a change
// these have not come to, is one the server does not know, and is answered
// with everything. A server whose records were put back from an older copy
// so learns from its devices what it lost: a device that is told everything
// says back what it has that is later.
func (p Standings) Since(mark string) (changed []Standing, whole bool) {
	at, known := markKnown(mark, p.ID, p.Changes)
	if !known {
		return slices.Clone(p.All), true
	}
	for _, place := range p.All {
		if place.Change > at {
			changed = append(changed, place)
		}
	}
	return changed, false
}

// StandingRecords is where what a person watched is kept: a file a profile,
// beside the records and not in them, since it changes as a play goes.
type StandingRecords interface {
	// Standings are a profile's, of the home where guest is nothing or under
	// a guest. Of a profile nothing was kept for they are none, and no
	// failure. It answers ErrStandingsUnreadable where what is kept cannot be
	// taken as places, and leaves it as it is.
	Standings(guest, profile string) (Standings, error)
	// KeepStandings keeps them in the place of what was kept.
	KeepStandings(guest, profile string, places Standings) error
	// SetStandingsAside moves what is kept of a profile's places out of the
	// way, as it is: what could not be read is not written over.
	SetStandingsAside(guest, profile string) error
	// RemoveStandings takes a profile's out, with what was set aside of them.
	RemoveStandings(guest, profile string) error
	// RemoveStandingsUnder takes out everything kept under a guest.
	RemoveStandingsUnder(guest string) error
	// StandingsKept names everybody something is kept of, what was set aside
	// among it.
	StandingsKept() ([]StandingsOf, error)
}

// StandingsOf names whose places some are: a profile, of the home where Guest
// is nothing, or under a guest. A guest under whom nothing is left but
// their folder is named with no profile.
type StandingsOf struct {
	Guest, Profile string
}
