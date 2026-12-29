package domain

import (
	"slices"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// A profile's choices are what somebody chose once and means on every
// device of theirs: which subtitles are on by themselves, how they are
// drawn, whether intros are gone past by themselves, and the sound and the
// subtitles chosen for a film or a series. A device tells what was chosen
// on it, and every device of the same home, or of the same guest, is told
// in turn.
//
// The first three are one value each, with a moment of its own: a size
// chosen on one device does not undo a language chosen on another. The
// tracks are a line a title.
//
// A track is said in words that find its like in another file: a language,
// and the track's own name as the file says it. **That name is somebody
// else's text.** It is held to a length and to characters that are drawn,
// kept as it came, handed to the devices of the same people, and drawn
// nowhere by the server: no page and no line of the log has it.

const (
	// TrackChoicesMost is how many titles a profile has tracks chosen for:
	// the ones chosen for last, and the oldest dropped.
	TrackChoicesMost = 300
	// TrackChoicesToldMost is how many titles' tracks a device tells at
	// once: what fits the most that is read of what an app sends, each as
	// long as one may be.
	TrackChoicesToldMost = 4
	// TrackNameMaxCharacters is the longest a track's own name may be.
	TrackNameMaxCharacters = 64
	// TrackChannelsMost is the most channels a track is said to have.
	TrackChannelsMost = 64
	// trackLanguageParts is how many parts a track's language may have
	// after its first: a script, a region, a variant.
	trackLanguageParts = 3
)

// SubtitleSize is how tall the subtitles' words are drawn, as the contract
// writes it.
type SubtitleSize string

// The sizes of the subtitles.
const (
	SubtitlesSmall  SubtitleSize = "small"
	SubtitlesMedium SubtitleSize = "medium"
	SubtitlesLarge  SubtitleSize = "large"
)

// Chosen is when something was chosen, by the server's own clock, and the
// count of its profile's changes at which it was kept.
type Chosen struct {
	At     time.Time
	Change uint64
}

// Ago is how long ago it was chosen, in whole seconds, for a device that is
// told it: never before now.
func (c Chosen) Ago(now time.Time) int64 {
	return max(0, int64(now.Sub(c.At)/time.Second))
}

// SubtitlesChoice is which subtitles are on by themselves in a film or a
// series for which nothing was chosen: those of a language, or none.
type SubtitlesChoice struct {
	// Language is the language, without a region: "en", "ro". Nothing
	// where Off.
	Language string
	// Off: none, a file plays with its subtitles off.
	Off bool
	Chosen
}

// LookChoice is how the subtitles are drawn.
type LookChoice struct {
	Size SubtitleSize
	// Background: a dark box behind the words.
	Background bool
	Chosen
}

// IntrosChoice is whether intros are gone past by themselves.
type IntrosChoice struct {
	Skip bool
	Chosen
}

// TrackWish is a track somebody chose, in words that find its like in
// another file.
type TrackWish struct {
	// Language is the track's language as a file's tag is brought to one
	// spelling: "en", "pt-br". Nothing where the file did not say.
	Language string
	// Name is the track's own name, as the file says it: somebody else's
	// text, held to TrackNameMaxCharacters and to characters that are
	// drawn. Nothing where the file gave none.
	Name string
	// Channels is how many channels the sound has; 0 where it is not said.
	Channels int
	// Forced and Sounds are subtitles': only the lines the picture needs,
	// and with the sounds written out.
	Forced, Sounds bool
	// Off is subtitles': they were chosen away.
	Off bool
}

// TrackChoice is what somebody chose to hear and to read for one film, or
// for a series and so for each of its episodes.
type TrackChoice struct {
	// IMDb is the film's id, or the series'. The kind is not kept: an id is
	// one title's.
	IMDb string
	// Audio is the sound that was chosen, and Subtitles the subtitles: one
	// of the two at the least.
	Audio, Subtitles *TrackWish
	Chosen
}

// WishSaid is a track as a device says it wishes for one: each member said,
// or not said.
type WishSaid struct {
	Language, Name      *string
	Channels            *int
	Forced, Sounds, Off *bool
}

// NewSubtitlesChoice holds which subtitles are on by themselves to what
// that may be: a language of two or three small letters, or none.
func NewSubtitlesChoice(language string, off bool) (SubtitlesChoice, error) {
	if off != (language == "") || (!off && !isLanguage(language, 0)) {
		return SubtitlesChoice{}, ErrNotAChoice
	}
	return SubtitlesChoice{Language: language, Off: off}, nil
}

// ReadSubtitlesChoice is that as a device says it: one of the two, and
// "off" said where it is so and not at all otherwise.
func ReadSubtitlesChoice(language *string, off *bool, ago *int64, now time.Time) (SubtitlesChoice, error) {
	at, said := saidAgo(ago, now)
	if !said || (off != nil && !*off) || (off != nil) == (language != nil) {
		return SubtitlesChoice{}, ErrNotAChoice
	}
	spoken := ""
	if language != nil {
		spoken = *language
	}
	choice, err := NewSubtitlesChoice(spoken, off != nil)
	if err != nil {
		return SubtitlesChoice{}, err
	}
	choice.At = at
	return choice, nil
}

// NewLookChoice holds how the subtitles are drawn to the sizes there are.
func NewLookChoice(size SubtitleSize, background bool) (LookChoice, error) {
	if size != SubtitlesSmall && size != SubtitlesMedium && size != SubtitlesLarge {
		return LookChoice{}, ErrNotAChoice
	}
	return LookChoice{Size: size, Background: background}, nil
}

// ReadLookChoice is that as a device says it: the size and the box, both.
func ReadLookChoice(size string, background *bool, ago *int64, now time.Time) (LookChoice, error) {
	at, said := saidAgo(ago, now)
	if !said || background == nil {
		return LookChoice{}, ErrNotAChoice
	}
	choice, err := NewLookChoice(SubtitleSize(size), *background)
	if err != nil {
		return LookChoice{}, err
	}
	choice.At = at
	return choice, nil
}

// ReadIntrosChoice is whether intros are gone past by themselves, as a
// device says it.
func ReadIntrosChoice(skip *bool, ago *int64, now time.Time) (IntrosChoice, error) {
	at, said := saidAgo(ago, now)
	if !said || skip == nil {
		return IntrosChoice{}, ErrNotAChoice
	}
	return IntrosChoice{Skip: *skip, Chosen: Chosen{At: at}}, nil
}

// ReadCleared is a device saying that what was chosen for its people's
// titles was cleared, and how long ago.
func ReadCleared(ago *int64, now time.Time) (Chosen, error) {
	at, said := saidAgo(ago, now)
	if !said {
		return Chosen{}, ErrNotAChoice
	}
	return Chosen{At: at}, nil
}

// NewSoundWish holds a wish for the sound to its bounds. Of subtitles'
// words it has none.
func NewSoundWish(wish TrackWish) (TrackWish, error) {
	if wish.Forced || wish.Sounds || wish.Off || wish.Channels < 0 || wish.Channels > TrackChannelsMost || !isTrackSaid(wish) {
		return TrackWish{}, ErrNotAChoice
	}
	return wish, nil
}

// NewSubtitleWish holds a wish for the subtitles to its bounds: a track's
// words, or that the subtitles were chosen away and nothing else.
func NewSubtitleWish(wish TrackWish) (TrackWish, error) {
	if wish.Channels != 0 || !isTrackSaid(wish) || (wish.Off && wish != TrackWish{Off: true}) {
		return TrackWish{}, ErrNotAChoice
	}
	return wish, nil
}

// isTrackSaid says whether a wish's language and name are what they may be,
// each where it is said.
func isTrackSaid(wish TrackWish) bool {
	return (wish.Language == "" || isLanguage(wish.Language, trackLanguageParts)) && (wish.Name == "" || isTrackName(wish.Name))
}

// read is a wish as a device said it, with what it did not say as nothing:
// what is said is something, and a word that is so is said where it is so
// and not at all otherwise.
func (said WishSaid) read() (TrackWish, bool) {
	var wish TrackWish
	for _, word := range []struct {
		said *bool
		into *bool
	}{{said.Forced, &wish.Forced}, {said.Sounds, &wish.Sounds}, {said.Off, &wish.Off}} {
		if word.said == nil {
			continue
		}
		if !*word.said {
			return TrackWish{}, false
		}
		*word.into = true
	}
	if said.Language != nil {
		if wish.Language = *said.Language; wish.Language == "" {
			return TrackWish{}, false
		}
	}
	if said.Name != nil {
		if wish.Name = *said.Name; wish.Name == "" {
			return TrackWish{}, false
		}
	}
	if said.Channels != nil {
		if wish.Channels = *said.Channels; wish.Channels < 1 {
			return TrackWish{}, false
		}
	}
	return wish, true
}

// NewTrackChoice holds what was chosen for a title to what that may be: a
// title by its id, and a wish for the sound, for the subtitles, or both.
func NewTrackChoice(imdb string, audio, subtitles *TrackWish) (TrackChoice, error) {
	if !isIMDb(imdb) || (audio == nil && subtitles == nil) {
		return TrackChoice{}, ErrNotAChoice
	}
	choice := TrackChoice{IMDb: imdb}
	if audio != nil {
		wish, err := NewSoundWish(*audio)
		if err != nil {
			return TrackChoice{}, err
		}
		choice.Audio = &wish
	}
	if subtitles != nil {
		wish, err := NewSubtitleWish(*subtitles)
		if err != nil {
			return TrackChoice{}, err
		}
		choice.Subtitles = &wish
	}
	return choice, nil
}

// ReadTrackChoice is that as a device says it.
func ReadTrackChoice(imdb string, audio, subtitles *WishSaid, ago *int64, now time.Time) (TrackChoice, error) {
	at, said := saidAgo(ago, now)
	if !said {
		return TrackChoice{}, ErrNotAChoice
	}
	var heard, shown *TrackWish
	for _, one := range []struct {
		said *WishSaid
		into **TrackWish
	}{{audio, &heard}, {subtitles, &shown}} {
		if one.said == nil {
			continue
		}
		wish, good := one.said.read()
		if !good {
			return TrackChoice{}, ErrNotAChoice
		}
		*one.into = &wish
	}
	choice, err := NewTrackChoice(imdb, heard, shown)
	if err != nil {
		return TrackChoice{}, err
	}
	choice.At = at
	return choice, nil
}

// isLanguage says whether a word is a language as it is written here: two
// or three small letters, and after them at most so many parts of one to
// eight small letters and digits, a dash before each.
func isLanguage(language string, parts int) bool {
	first, rest, more := strings.Cut(language, "-")
	if len(first) < 2 || len(first) > 3 || strings.Trim(first, "abcdefghijklmnopqrstuvwxyz") != "" {
		return false
	}
	if !more {
		return true
	}
	after := strings.Split(rest, "-")
	if len(after) > parts {
		return false
	}
	for _, part := range after {
		if len(part) < 1 || len(part) > 8 || strings.Trim(part, "abcdefghijklmnopqrstuvwxyz0123456789") != "" {
			return false
		}
	}
	return true
}

// isTrackName says whether a text that is something may be kept as a
// track's own name: text that is text, no longer than a name may be, with
// nothing in it that breaks a line or is drawn as nothing a person typed.
func isTrackName(name string) bool {
	if !utf8.ValidString(name) || utf8.RuneCountInString(name) > TrackNameMaxCharacters {
		return false
	}
	return !strings.ContainsFunc(name, unicode.IsControl)
}

// Choices are a profile's as they are kept.
type Choices struct {
	// ID tells this keeping from another one of the same profile, as a
	// keeping of places has one.
	ID string
	// Changes is how many times they changed.
	Changes uint64
	// Subtitles, Look and Intros are each what was chosen last, or nothing
	// where nobody chose.
	Subtitles *SubtitlesChoice
	Look      *LookChoice
	Intros    *IntrosChoice
	// Cleared is when its people last cleared what they chose for their
	// titles: no track chosen up to then is kept, or taken.
	Cleared *Chosen
	// Tracks are what was chosen a title, the first changed first.
	Tracks []TrackChoice
}

// ChoicesTold is what a device says of a profile's choices, and what it is
// told of them: each of the first four where there is something to say.
type ChoicesTold struct {
	Subtitles *SubtitlesChoice
	Look      *LookChoice
	Intros    *IntrosChoice
	Cleared   *Chosen
	Tracks    []TrackChoice
}

// Nothing says whether nothing at all is said.
func (t ChoicesTold) Nothing() bool {
	return t.Subtitles == nil && t.Look == nil && t.Intros == nil && t.Cleared == nil && len(t.Tracks) == 0
}

// Told are the choices with what a device told taken in: **the later moment
// stands**, for each of them by itself. What is cleared takes every track
// chosen up to then, and a track that is told as chosen before its people
// cleared theirs is not kept. Past TrackChoicesMost titles the ones chosen
// for longest ago go. It says whether anything changed.
func (c Choices) Told(told ChoicesTold) (Choices, bool) {
	next := c
	next.Tracks = slices.Clone(c.Tracks)
	changed := false
	count := func() uint64 {
		next.Changes++
		changed = true
		return next.Changes
	}
	if said := told.Subtitles; said != nil && (next.Subtitles == nil || said.At.After(next.Subtitles.At)) {
		kept := *said
		kept.Change = count()
		next.Subtitles = &kept
	}
	if said := told.Look; said != nil && (next.Look == nil || said.At.After(next.Look.At)) {
		kept := *said
		kept.Change = count()
		next.Look = &kept
	}
	if said := told.Intros; said != nil && (next.Intros == nil || said.At.After(next.Intros.At)) {
		kept := *said
		kept.Change = count()
		next.Intros = &kept
	}
	if said := told.Cleared; said != nil && (next.Cleared == nil || said.At.After(next.Cleared.At)) {
		kept := *said
		kept.Change = count()
		next.Cleared = &kept
		next.Tracks = slices.DeleteFunc(next.Tracks, func(track TrackChoice) bool { return !track.At.After(kept.At) })
	}
	for _, track := range told.Tracks {
		if next.Cleared != nil && !track.At.After(next.Cleared.At) {
			continue
		}
		at := slices.IndexFunc(next.Tracks, func(kept TrackChoice) bool { return kept.IMDb == track.IMDb })
		if at >= 0 && !track.At.After(next.Tracks[at].At) {
			continue
		}
		track.Change = count()
		if at >= 0 {
			next.Tracks[at] = track
		} else {
			next.Tracks = append(next.Tracks, track)
		}
	}
	if !changed {
		return c, false
	}
	if over := len(next.Tracks) - TrackChoicesMost; over > 0 {
		slices.SortStableFunc(next.Tracks, func(a, b TrackChoice) int { return a.At.Compare(b.At) })
		next.Tracks = next.Tracks[over:]
	}
	slices.SortFunc(next.Tracks, func(a, b TrackChoice) int {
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

// Mark is the word a device is handed with the choices and says back to be
// told what changed since, as a mark of places is: the server's own.
func (c Choices) Mark() string {
	return markOf(c.ID, c.Changes)
}

// Since is what changed since a mark, the tracks the first changed first,
// and whether that is everything: a mark the server does not know is
// answered with everything, and the device says back what it has that is
// later.
func (c Choices) Since(mark string) (changed ChoicesTold, whole bool) {
	at, known := markKnown(mark, c.ID, c.Changes)
	if !known {
		return ChoicesTold{Subtitles: c.Subtitles, Look: c.Look, Intros: c.Intros, Cleared: c.Cleared, Tracks: slices.Clone(c.Tracks)}, true
	}
	if c.Subtitles != nil && c.Subtitles.Change > at {
		changed.Subtitles = c.Subtitles
	}
	if c.Look != nil && c.Look.Change > at {
		changed.Look = c.Look
	}
	if c.Intros != nil && c.Intros.Change > at {
		changed.Intros = c.Intros
	}
	if c.Cleared != nil && c.Cleared.Change > at {
		changed.Cleared = c.Cleared
	}
	for _, track := range c.Tracks {
		if track.Change > at {
			changed.Tracks = append(changed.Tracks, track)
		}
	}
	return changed, false
}

// ChoiceRecords is where a profile's choices are kept: a file a profile,
// beside its places.
type ChoiceRecords interface {
	// Choices are a profile's, of the home where guest is nothing or under a
	// guest. Of a profile nothing was kept for they are none, and no
	// failure. It answers ErrChoicesUnreadable where what is kept cannot be
	// taken as choices, and leaves it as it is.
	Choices(guest, profile string) (Choices, error)
	// KeepChoices keeps them in the place of what was kept.
	KeepChoices(guest, profile string, choices Choices) error
	// SetChoicesAside moves what is kept of a profile's choices out of the
	// way, as it is: what could not be read is not written over.
	SetChoicesAside(guest, profile string) error
	// RemoveChoices takes a profile's out, with what was set aside of them.
	RemoveChoices(guest, profile string) error
}
