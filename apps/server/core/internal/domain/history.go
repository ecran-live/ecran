package domain

import (
	"encoding/base64"
	"encoding/hex"
	"slices"
	"strconv"
	"strings"
	"time"
)

// A history is a profile's plays, a line a play: what played, how far it
// went, when, and on which device of its people's. The server makes a line
// of what the device that plays tells of the play, a place that says it is
// played there; nothing else is a line, so what a device knew before the
// server kept a history, or was told from elsewhere, is none.
//
// A line holds an id and numbers: never a title's name, never an address.
// Of the device it holds the id, and the name is looked up when the line is
// told: a device that is gone leaves nothing of itself in a line but that
// there was one.

const (
	// HistoryMost is how many lines a profile has: the newest, and the oldest
	// dropped.
	HistoryMost = 2000
	// HistoryToldMost is how many lines a device is told at once.
	HistoryToldMost = 50
	// LineGoesOn is how long after its last word a play is still the same
	// line: a film paused over a meal is one play, and one taken up the next
	// day is another.
	LineGoesOn = 4 * time.Hour
	// LineStands is how long a play has said nothing when the line of it is
	// written: a play that goes on moves its line twice a minute, and the
	// file is not written for each.
	LineStands = time.Minute
	// LineHeldMost is the longest what a play moved is held unwritten: a
	// server that stops without a word loses of a play that went on no more
	// than this of how far it went.
	LineHeldMost = 10 * time.Minute
	// HistoryLookedAtEvery is how often the server looks for a play that
	// stands, to write its line.
	HistoryLookedAtEvery = 20 * time.Second

	// lineIDBytes is how long the word is that a line is known by.
	lineIDBytes = 8
)

// HistoryLine is one play.
type HistoryLine struct {
	// ID is the server's own word for the line.
	ID string
	// Asked is the film, or the series and one of its episodes.
	Asked
	// Device is the id of the device it played on.
	Device string
	// Began is when the play was first heard of, and Heard when it was last,
	// each by the server's own clock.
	Began, Heard time.Time
	// State is how far the play went: left at a second, or watched. A line
	// that says watched goes on saying so.
	State StandingState
	// Position is where it was left, in seconds, and Length how long the
	// film or the episode is, where that is known.
	Position, Length float64
}

// NewHistoryLine holds a line to what one may be: of a play that was left or
// watched, inside the bounds of a place, on a device, begun before it was
// last heard of.
func NewHistoryLine(id string, asked Asked, device string, state StandingState, position, length float64, began, heard time.Time) (HistoryLine, error) {
	if !IsLineID(id) || !IsDeviceID(device) || state == StandsForgotten || began.IsZero() || heard.Before(began) {
		return HistoryLine{}, ErrNotALine
	}
	if _, err := NewStanding(asked, state, position, length); err != nil {
		return HistoryLine{}, ErrNotALine
	}
	return HistoryLine{ID: id, Asked: asked, Device: device, Began: began, Heard: heard, State: state, Position: position, Length: length}, nil
}

// IsLineID says whether a word is one a line is known by.
func IsLineID(id string) bool {
	raw, err := hex.DecodeString(id)
	return err == nil && len(raw) == lineIDBytes && id == strings.ToLower(id)
}

// IsDeviceID says whether a word is one a device is looked up by.
func IsDeviceID(id string) bool {
	raw, err := base64.RawURLEncoding.DecodeString(id)
	return err == nil && len(raw) == deviceIDBytes
}

// Ago is how long ago the play began, in whole seconds, for a device that
// is told the line: never before now.
func (l HistoryLine) Ago(now time.Time) int64 {
	return max(0, int64(now.Sub(l.Began)/time.Second))
}

// before says whether a line comes after another in a history: the one that
// began last is first, and of two that began together the one whose id is
// the greater.
func (l HistoryLine) before(began time.Time, id string) bool {
	if !l.Began.Equal(began) {
		return l.Began.Before(began)
	}
	return l.ID < id
}

// History is a profile's, the line that began last first.
type History struct {
	Lines []HistoryLine
}

// LineChange is what a word of a play did to a history.
type LineChange int

// What a word of a play did.
const (
	// LineUnchanged: nothing. It was no word of a play, or the history knew
	// as much.
	LineUnchanged LineChange = iota
	// LineWentOn: a play went on, and its line with it. It is written when
	// the play stands.
	LineWentOn
	// LineBegan: a line began, or a play came to its credits. It is written
	// at once.
	LineBegan
)

// Heard is the history with a word of a play taken in: where a film or an
// episode stands, as the device that plays it says. A play that is heard of
// again within LineGoesOn of its last word goes on in its line, on the same
// device; any other begins a line. **A line that says watched goes on saying
// so**: a play that is wound back from its credits is still the play that
// reached them. Past HistoryMost the oldest line goes.
func (h History) Heard(device string, played Standing, random Random) (History, LineChange, error) {
	if played.State != StandsLeft && played.State != StandsWatched {
		return h, LineUnchanged, nil
	}
	for at, line := range h.Lines {
		if line.Asked != played.Asked || line.Device != device {
			continue
		}
		if !played.At.After(line.Began.Add(-LineGoesOn)) || !played.At.Before(line.Heard.Add(LineGoesOn)) {
			continue
		}
		change := LineUnchanged
		if played.At.Before(line.Began) {
			line.Began, change = played.At, LineWentOn
		}
		if played.At.After(line.Heard) {
			line.Heard, change = played.At, LineWentOn
			if line.State != StandsWatched {
				if played.State == StandsWatched {
					change = LineBegan
				}
				line.State, line.Position, line.Length = played.State, played.Position, played.Length
			}
		}
		if change == LineUnchanged {
			return h, LineUnchanged, nil
		}
		next := History{Lines: slices.Clone(h.Lines)}
		next.Lines[at] = line
		next.sort()
		return next, change, nil
	}
	id, err := newLineID(random)
	if err != nil {
		return h, LineUnchanged, err
	}
	line := HistoryLine{ID: id, Asked: played.Asked, Device: device, Began: played.At, Heard: played.At, State: played.State, Position: played.Position, Length: played.Length}
	next := History{Lines: append(slices.Clone(h.Lines), line)}
	next.sort()
	if len(next.Lines) > HistoryMost {
		if next.Lines[HistoryMost].ID == id {
			// A play older than everything a full history has is no line.
			return h, LineUnchanged, nil
		}
		next.Lines = next.Lines[:HistoryMost]
	}
	return next, LineBegan, nil
}

// sort puts the line that began last first.
func (h History) sort() {
	slices.SortFunc(h.Lines, func(a, b HistoryLine) int {
		switch {
		case b.before(a.Began, a.ID):
			return -1
		case a.before(b.Began, b.ID):
			return 1
		}
		return 0
	})
}

// Ordered says whether the lines are as a history has them: the one that
// began last first, and no two in one place.
func (h History) Ordered() bool {
	for at := 1; at < len(h.Lines); at++ {
		if !h.Lines[at].before(h.Lines[at-1].Began, h.Lines[at-1].ID) {
			return false
		}
	}
	return true
}

// newLineID makes the word a line is known by.
func newLineID(random Random) (string, error) {
	raw, err := random.Bytes(lineIDBytes)
	if err != nil {
		return "", err
	}
	return hex.EncodeToString(raw), nil
}

// Without is the history without one line, and whether there was one.
func (h History) Without(id string) (History, bool) {
	at := slices.IndexFunc(h.Lines, func(line HistoryLine) bool { return line.ID == id })
	if at < 0 {
		return h, false
	}
	return History{Lines: slices.Delete(slices.Clone(h.Lines), at, at+1)}, true
}

// Stands says whether every play of the history has said nothing for
// LineStands: what a play that goes on moved is then written.
func (h History) Stands(now time.Time) bool {
	return !slices.ContainsFunc(h.Lines, func(line HistoryLine) bool { return now.Before(line.Heard.Add(LineStands)) })
}

// Page is so many lines as a device is told at once, the newest first: from
// the newest with no mark, or the ones after a mark that an earlier page
// handed over. more is the mark for the ones after these, and nothing where
// these are the last. A mark says where in the history a page ended and not
// which line was there, so that a line forgotten in between moves nothing.
func (h History) Page(before string) (lines []HistoryLine, more string, err error) {
	rest := h.Lines
	if before != "" {
		began, id, err := readHistoryMark(before)
		if err != nil {
			return nil, "", err
		}
		at := slices.IndexFunc(h.Lines, func(line HistoryLine) bool { return line.before(began, id) })
		if at < 0 {
			return nil, "", nil
		}
		rest = h.Lines[at:]
	}
	if len(rest) <= HistoryToldMost {
		return slices.Clone(rest), "", nil
	}
	lines = slices.Clone(rest[:HistoryToldMost])
	last := lines[len(lines)-1]
	return lines, strconv.FormatInt(last.Began.UnixNano(), 10) + "-" + last.ID, nil
}

// readHistoryMark takes a page's mark apart: when the last line of the page
// began, and its id.
func readHistoryMark(mark string) (time.Time, string, error) {
	moment, id, found := strings.Cut(mark, "-")
	nanos, err := strconv.ParseInt(moment, 10, 64)
	if !found || err != nil || nanos < 0 || !IsLineID(id) {
		return time.Time{}, "", ErrNotAMark
	}
	return time.Unix(0, nanos), id, nil
}

// HistoryRecords is where a profile's history is kept: a file a profile,
// beside its places.
type HistoryRecords interface {
	// History is a profile's, of the home where guest is nothing or under a
	// guest. Of a profile nothing was kept for it is empty, and no failure.
	// It answers ErrHistoryUnreadable where what is kept cannot be taken as a
	// history, and leaves it as it is.
	History(guest, profile string) (History, error)
	// KeepHistory keeps it in the place of what was kept.
	KeepHistory(guest, profile string, history History) error
	// SetHistoryAside moves what is kept of a profile's history out of the
	// way, as it is: what could not be read is not written over.
	SetHistoryAside(guest, profile string) error
	// RemoveHistory takes a profile's out, with what was set aside of it.
	RemoveHistory(guest, profile string) error
}

// WatchedRecords is where everything of a person is kept that is not in the
// records themselves: where their films and episodes stand, the history of
// their plays, their list and what they chose.
type WatchedRecords interface {
	StandingRecords
	HistoryRecords
	ListRecords
	ChoiceRecords
}
