package domain

import (
	"slices"
	"time"
)

// A profile's list is the films and series somebody put aside to watch:
// what the apps call "My List". A device tells what was put on it and what
// was taken off, and every device of the same home, or of the same guest,
// is told in turn, so that a title put on the list on one is on the list on
// another.
//
// It is MyList here, and its lines are ListLines: a list alone is a
// release's (ReadRelease), and Listed is a folder as the owner is shown it.
// The contract's kinds are "list" and "list-line".
//
// The server keeps of it an id and a moment: never a title's name. A device
// that is told a line asks the catalogue what the title is.

const (
	// MyListMost is how many titles are on a profile's list: the ones put
	// on last, and the one put on longest ago goes when one more comes.
	MyListMost = 100
	// MyListLinesMost is how many lines of a list are kept, those of titles
	// that were taken off among them: the oldest of those go first.
	MyListLinesMost = 300
	// MyListToldMost is how many lines a device tells at once: what fits
	// the most that is read of what an app sends.
	MyListToldMost = 20
)

// ListState is what a line says of its title, as the contract writes it.
type ListState string

// The states of a line of a list.
const (
	// ListOn: the title is on the list.
	ListOn ListState = "on"
	// ListOff: somebody took it off. The line says so to a device that
	// still has the title, for ForgottenKept, and then it goes.
	ListOff ListState = "off"
)

// ListLine is one title of a list: that it is on it, or was taken off.
type ListLine struct {
	// Title is the film or the series, whole: a list holds no episode.
	Title
	State ListState
	// At is the moment it was so, by the server's own clock. Of the titles
	// that are on a list the one put on last is the first.
	At time.Time
	// Change is the count of its list's changes at which it was kept.
	Change uint64
}

// NewListLine holds a line to what one may be.
func NewListLine(title Title, state ListState) (ListLine, error) {
	if (title.Kind != Movie && title.Kind != Series) || !isIMDb(title.IMDb) {
		return ListLine{}, ErrNotAListLine
	}
	if state != ListOn && state != ListOff {
		return ListLine{}, ErrNotAListLine
	}
	return ListLine{Title: title, State: state}, nil
}

// ReadListLine is a line as a device says it. The device says how long ago
// it was so, and the moment is written by the server's own clock, as a
// place's is.
func ReadListLine(title Title, state string, ago *int64, now time.Time) (ListLine, error) {
	at, said := saidAgo(ago, now)
	if !said {
		return ListLine{}, ErrNotAListLine
	}
	line, err := NewListLine(title, ListState(state))
	if err != nil {
		return ListLine{}, err
	}
	line.At = at
	return line, nil
}

// Ago is how long ago a line was so, in whole seconds, for a device that is
// told it: never before now.
func (l ListLine) Ago(now time.Time) int64 {
	return max(0, int64(now.Sub(l.At)/time.Second))
}

// MyList is a profile's list as it is kept.
type MyList struct {
	// ID tells this keeping from another one of the same profile, as a
	// keeping of places has one.
	ID string
	// Changes is how many times it changed.
	Changes uint64
	// Lines are its lines, one a title, the first changed first.
	Lines []ListLine
}

// Told is the list with what a device told taken in: **the later moment
// stands.** A line told that is no later than what is kept of the same
// title changes nothing, so that what a device says late, or twice, takes
// nothing newer away: a title put on again after it was taken off is on,
// and a taking off older than the putting on takes nothing off. Past
// MyListMost titles the one put on longest ago goes, and past
// MyListLinesMost lines the oldest of those that say "off". It says whether
// anything changed.
func (l MyList) Told(told []ListLine) (MyList, bool) {
	next := MyList{ID: l.ID, Changes: l.Changes, Lines: slices.Clone(l.Lines)}
	changed := false
	for _, line := range told {
		at := slices.IndexFunc(next.Lines, func(kept ListLine) bool { return kept.Title == line.Title })
		if at >= 0 && !line.At.After(next.Lines[at].At) {
			continue
		}
		next.Changes++
		line.Change = next.Changes
		if at >= 0 {
			next.Lines[at] = line
		} else {
			next.Lines = append(next.Lines, line)
		}
		changed = true
	}
	if !changed {
		return l, false
	}
	next.Lines = withoutTheOldest(next.Lines, ListOn, next.Count()-MyListMost)
	next.Lines = withoutTheOldest(next.Lines, ListOff, len(next.Lines)-MyListLinesMost)
	slices.SortFunc(next.Lines, func(a, b ListLine) int {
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

// withoutTheOldest are the lines without so many of those in a state, the
// ones that were so longest ago.
func withoutTheOldest(lines []ListLine, state ListState, over int) []ListLine {
	if over <= 0 {
		return lines
	}
	var of []ListLine
	for _, line := range lines {
		if line.State == state {
			of = append(of, line)
		}
	}
	slices.SortStableFunc(of, func(a, b ListLine) int { return a.At.Compare(b.At) })
	gone := of[:min(over, len(of))]
	return slices.DeleteFunc(lines, func(line ListLine) bool {
		return slices.ContainsFunc(gone, func(one ListLine) bool { return one.Title == line.Title })
	})
}

// Swept is the list without the lines that have said "off" for
// ForgottenKept: every device that looked in that time heard it, and the
// title is then named nowhere. It says whether any went.
func (l MyList) Swept(now time.Time) (MyList, bool) {
	stays := func(line ListLine) bool {
		return line.State != ListOff || now.Before(line.At.Add(ForgottenKept))
	}
	if !slices.ContainsFunc(l.Lines, func(line ListLine) bool { return !stays(line) }) {
		return l, false
	}
	next := MyList{ID: l.ID, Changes: l.Changes}
	for _, line := range l.Lines {
		if stays(line) {
			next.Lines = append(next.Lines, line)
		}
	}
	return next, true
}

// Count is how many titles are on the list: what the owner's page says of a
// profile, and no more.
func (l MyList) Count() int {
	n := 0
	for _, line := range l.Lines {
		if line.State == ListOn {
			n++
		}
	}
	return n
}

// Mark is the word a device is handed with a list's lines and says back to
// be told what changed since, as a mark of places is: the server's own.
func (l MyList) Mark() string {
	return markOf(l.ID, l.Changes)
}

// Since are the lines that changed since a mark, the first changed first,
// and whether that is all of them: a mark the server does not know is
// answered with everything, and the device says back what it has that is
// later.
func (l MyList) Since(mark string) (changed []ListLine, whole bool) {
	at, known := markKnown(mark, l.ID, l.Changes)
	if !known {
		return slices.Clone(l.Lines), true
	}
	for _, line := range l.Lines {
		if line.Change > at {
			changed = append(changed, line)
		}
	}
	return changed, false
}

// ListRecords is where a profile's list is kept: a file a profile, beside
// its places.
type ListRecords interface {
	// MyList is a profile's, of the home where guest is nothing or under a
	// guest. Of a profile nothing was kept for it is empty, and no failure.
	// It answers ErrListUnreadable where what is kept cannot be taken as a
	// list, and leaves it as it is.
	MyList(guest, profile string) (MyList, error)
	// KeepMyList keeps it in the place of what was kept.
	KeepMyList(guest, profile string, list MyList) error
	// SetMyListAside moves what is kept of a profile's list out of the way,
	// as it is: what could not be read is not written over.
	SetMyListAside(guest, profile string) error
	// RemoveMyList takes a profile's out, with what was set aside of it.
	RemoveMyList(guest, profile string) error
}
