package records

import (
	"bytes"
	"encoding/hex"
	"encoding/json/jsontext"
	json "encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
)

// A profile's list and what it chose are kept as its places are: a file
// each, beside them, written the records' way, read when it is asked for
// and held nowhere in between here.
//
//	people/home/<profile>.list.json       one of the home's people
//	people/home/<profile>.choices.json
//	people/<guest>/<profile>.list.json    one under a guest
//	people/<guest>/<profile>.choices.json

const (
	listSuffix = ".list.json"
	// listVersion is the shape of a file of a list.
	listVersion = 1
	// listMaxBytes is the most that is read of a file of a list, and so the
	// most that is written of one: what the most lines there may be take,
	// each as long as one may be.
	listMaxBytes = 64 << 10

	choicesSuffix = ".choices.json"
	// choicesVersion is the shape of a file of choices.
	choicesVersion = 1
	// choicesMaxBytes is the most that is read of a file of choices, and so
	// the most that is written of one: what the tracks of the most titles
	// there may be take, each with two names as long as one may be.
	choicesMaxBytes = 512 << 10
)

// keptSuffixes are the ends of the names of the files kept of a profile.
var keptSuffixes = []string{placesSuffix, historySuffix, listSuffix, choicesSuffix}

// nameOf is the name of a file of a profile's: its id in hex, and what the
// file is.
func nameOf(profile, suffix string) string {
	return hex.EncodeToString([]byte(profile)) + suffix
}

// read is what a file of a profile's holds, one byte past its most at the
// most; found is false where there is no such file.
func (p *People) read(guest, name string, most int) (data []byte, found bool, err error) {
	file, err := os.Open(filepath.Join(p.folderOf(guest), name))
	if errors.Is(err, fs.ErrNotExist) {
		return nil, false, nil
	}
	if err != nil {
		return nil, false, err
	}
	defer file.Close()
	data, err = io.ReadAll(io.LimitReader(file, int64(most)+1))
	return data, err == nil, err
}

// write writes a document in the place of a profile's file. Nothing is
// written that would not be read.
func (p *People) write(guest, name string, doc any, most int) error {
	var out bytes.Buffer
	if err := json.MarshalWrite(&out, doc, jsontext.WithIndent(" ")); err != nil {
		return err
	}
	out.WriteByte('\n')
	if out.Len() > most {
		return domain.ErrRecordsFull
	}
	folder := p.folderOf(guest)
	if err := os.MkdirAll(folder, 0o700); err != nil {
		return err
	}
	return putInPlace(folder, name, name+newInfix, out.Bytes())
}

// setAside moves a profile's file out of the way as it is, in the place of
// one that was set aside before.
func (p *People) setAside(guest, name string) error {
	whole := filepath.Join(p.folderOf(guest), name)
	return replaceFile(whole, whole+asideSuffix)
}

// remove takes a profile's file out, with what was set aside of it. None
// there is no failure.
func (p *People) remove(guest, name string) error {
	whole := filepath.Join(p.folderOf(guest), name)
	var failed error
	for _, each := range []string{whole, whole + asideSuffix} {
		if err := os.Remove(each); err != nil && !errors.Is(err, fs.ErrNotExist) {
			failed = err
		}
	}
	return failed
}

// unreadable says that a profile's file cannot be read as what it is. The
// file is named by what it is called on the disk, which is hex: nothing of
// a person is in the sentence.
func (p *People) unreadable(what error, guest, name string, why error) error {
	return fmt.Errorf("%w: %s: %v", what, filepath.Join(filepath.Base(p.folderOf(guest)), name), why)
}

// listDocument is a file of a list, whole.
type listDocument struct {
	Version int `json:"version"`
	// ID tells this keeping from another of the same profile.
	ID string `json:"id"`
	// Changes is how many times the list changed.
	Changes uint64       `json:"changes"`
	Lines   []listRecord `json:"lines"`
}

// listRecord is a line of a list as a file has it: an id and a moment, and
// no name of anything.
type listRecord struct {
	Kind   string    `json:"kind"`
	IMDb   string    `json:"imdb"`
	State  string    `json:"state"`
	At     time.Time `json:"at"`
	Change uint64    `json:"change"`
}

// MyList is a profile's list, as its file has it. No file is an empty list.
func (p *People) MyList(guest, profile string) (domain.MyList, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := nameOf(profile, listSuffix)
	data, found, err := p.read(guest, name, listMaxBytes)
	if err != nil || !found {
		return domain.MyList{}, err
	}
	list, err := readList(data)
	if err != nil {
		return domain.MyList{}, p.unreadable(domain.ErrListUnreadable, guest, name, err)
	}
	return list, nil
}

// readList holds a file of a list to what one may be: of this version, no
// larger than is written, each line inside its bounds, no two of one title,
// no more titles on it than a list has, and each change counted once and no
// further than the file says it counted.
func readList(data []byte) (domain.MyList, error) {
	if len(data) > listMaxBytes {
		return domain.MyList{}, fmt.Errorf("it is larger than %d bytes", listMaxBytes)
	}
	var doc listDocument
	if err := json.Unmarshal(data, &doc, json.RejectUnknownMembers(true)); err != nil {
		return domain.MyList{}, err
	}
	if doc.Version != listVersion {
		return domain.MyList{}, fmt.Errorf("it is of version %d and this server reads version %d", doc.Version, listVersion)
	}
	if !domain.IsStandingsID(doc.ID) {
		return domain.MyList{}, errors.New("it does not say which keeping it is")
	}
	if len(doc.Lines) > domain.MyListLinesMost {
		return domain.MyList{}, fmt.Errorf("it has more than %d lines", domain.MyListLinesMost)
	}
	list := domain.MyList{ID: doc.ID, Changes: doc.Changes}
	last := uint64(0)
	for _, record := range doc.Lines {
		line, err := domain.NewListLine(domain.Title{Kind: domain.TitleKind(record.Kind), IMDb: record.IMDb}, domain.ListState(record.State))
		if err != nil || record.At.IsZero() {
			return domain.MyList{}, errors.New("a line that is not what one may be")
		}
		// The lines are written the first changed first.
		if record.Change <= last || record.Change > doc.Changes {
			return domain.MyList{}, errors.New("a line whose change is not counted as the file counts")
		}
		if slices.ContainsFunc(list.Lines, func(other domain.ListLine) bool { return other.Title == line.Title }) {
			return domain.MyList{}, errors.New("two lines of one title")
		}
		last = record.Change
		line.At, line.Change = record.At, record.Change
		list.Lines = append(list.Lines, line)
	}
	if list.Count() > domain.MyListMost {
		return domain.MyList{}, fmt.Errorf("it has more than %d titles on it", domain.MyListMost)
	}
	return list, nil
}

// KeepMyList writes a profile's list in the place of what was kept.
func (p *People) KeepMyList(guest, profile string, list domain.MyList) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	doc := listDocument{Version: listVersion, ID: list.ID, Changes: list.Changes, Lines: make([]listRecord, 0, len(list.Lines))}
	for _, line := range list.Lines {
		doc.Lines = append(doc.Lines, listRecord{Kind: string(line.Kind), IMDb: line.IMDb, State: string(line.State), At: line.At.UTC(), Change: line.Change})
	}
	return p.write(guest, nameOf(profile, listSuffix), doc, listMaxBytes)
}

// SetMyListAside moves a profile's list out of the way as it is: what could
// not be read is kept for whoever runs the server to look at, and only the
// last of it.
func (p *People) SetMyListAside(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.setAside(guest, nameOf(profile, listSuffix))
}

// RemoveMyList takes a profile's list out, with what was set aside of it.
func (p *People) RemoveMyList(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.remove(guest, nameOf(profile, listSuffix))
}

// choicesDocument is a file of choices, whole.
type choicesDocument struct {
	Version int `json:"version"`
	// ID tells this keeping from another of the same profile.
	ID string `json:"id"`
	// Changes is how many times the choices changed.
	Changes   uint64           `json:"changes"`
	Subtitles *subtitlesRecord `json:"subtitles,omitzero"`
	Look      *lookRecord      `json:"look,omitzero"`
	Intros    *introsRecord    `json:"intros,omitzero"`
	Cleared   *chosenRecord    `json:"cleared,omitzero"`
	Tracks    []trackRecord    `json:"tracks"`
}

// chosenRecord is when something was chosen, and at which change.
type chosenRecord struct {
	At     time.Time `json:"at"`
	Change uint64    `json:"change"`
}

type subtitlesRecord struct {
	Language string `json:"language,omitzero"`
	Off      bool   `json:"off,omitzero"`
	chosenRecord
}

type lookRecord struct {
	Size       string `json:"size"`
	Background bool   `json:"background"`
	chosenRecord
}

type introsRecord struct {
	Skip bool `json:"skip"`
	chosenRecord
}

// trackRecord is what was chosen for a title as a file has it: an id, and
// each track in the words it was said in. A track's own name is in it as it
// came, and is the one text here that a file's maker wrote.
type trackRecord struct {
	IMDb      string      `json:"imdb"`
	Audio     *wishRecord `json:"audio,omitzero"`
	Subtitles *wishRecord `json:"subtitles,omitzero"`
	chosenRecord
}

type wishRecord struct {
	Language string `json:"language,omitzero"`
	Name     string `json:"name,omitzero"`
	Channels int    `json:"channels,omitzero"`
	Forced   bool   `json:"forced,omitzero"`
	Sounds   bool   `json:"sounds,omitzero"`
	Off      bool   `json:"off,omitzero"`
}

func chosenRecordOf(c domain.Chosen) chosenRecord {
	return chosenRecord{At: c.At.UTC(), Change: c.Change}
}

func wishRecordOf(w *domain.TrackWish) *wishRecord {
	if w == nil {
		return nil
	}
	return &wishRecord{Language: w.Language, Name: w.Name, Channels: w.Channels, Forced: w.Forced, Sounds: w.Sounds, Off: w.Off}
}

func (w *wishRecord) wish() *domain.TrackWish {
	if w == nil {
		return nil
	}
	return &domain.TrackWish{Language: w.Language, Name: w.Name, Channels: w.Channels, Forced: w.Forced, Sounds: w.Sounds, Off: w.Off}
}

// Choices are a profile's, as its file has them. No file is no choices.
func (p *People) Choices(guest, profile string) (domain.Choices, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := nameOf(profile, choicesSuffix)
	data, found, err := p.read(guest, name, choicesMaxBytes)
	if err != nil || !found {
		return domain.Choices{}, err
	}
	choices, err := readChoices(data)
	if err != nil {
		return domain.Choices{}, p.unreadable(domain.ErrChoicesUnreadable, guest, name, err)
	}
	return choices, nil
}

// readChoices holds a file of choices to what one may be: of this version,
// no larger than is written, each choice inside its bounds, no two of one
// title, none that was chosen before its people cleared theirs, and each
// change counted once and no further than the file says it counted.
func readChoices(data []byte) (domain.Choices, error) {
	if len(data) > choicesMaxBytes {
		return domain.Choices{}, fmt.Errorf("it is larger than %d bytes", choicesMaxBytes)
	}
	var doc choicesDocument
	if err := json.Unmarshal(data, &doc, json.RejectUnknownMembers(true)); err != nil {
		return domain.Choices{}, err
	}
	if doc.Version != choicesVersion {
		return domain.Choices{}, fmt.Errorf("it is of version %d and this server reads version %d", doc.Version, choicesVersion)
	}
	if !domain.IsStandingsID(doc.ID) {
		return domain.Choices{}, errors.New("it does not say which keeping it is")
	}
	if len(doc.Tracks) > domain.TrackChoicesMost {
		return domain.Choices{}, fmt.Errorf("it has the tracks of more than %d titles", domain.TrackChoicesMost)
	}
	choices := domain.Choices{ID: doc.ID, Changes: doc.Changes}
	var counted []uint64
	chosen := func(record chosenRecord) (domain.Chosen, error) {
		if record.At.IsZero() || record.Change == 0 || record.Change > doc.Changes || slices.Contains(counted, record.Change) {
			return domain.Chosen{}, errors.New("a choice whose change is not counted as the file counts")
		}
		counted = append(counted, record.Change)
		return domain.Chosen{At: record.At, Change: record.Change}, nil
	}
	notOne := errors.New("a choice that is not what one may be")
	if record := doc.Subtitles; record != nil {
		choice, err := domain.NewSubtitlesChoice(record.Language, record.Off)
		if err != nil {
			return domain.Choices{}, notOne
		}
		if choice.Chosen, err = chosen(record.chosenRecord); err != nil {
			return domain.Choices{}, err
		}
		choices.Subtitles = &choice
	}
	if record := doc.Look; record != nil {
		choice, err := domain.NewLookChoice(domain.SubtitleSize(record.Size), record.Background)
		if err != nil {
			return domain.Choices{}, notOne
		}
		if choice.Chosen, err = chosen(record.chosenRecord); err != nil {
			return domain.Choices{}, err
		}
		choices.Look = &choice
	}
	if record := doc.Intros; record != nil {
		choice := domain.IntrosChoice{Skip: record.Skip}
		var err error
		if choice.Chosen, err = chosen(record.chosenRecord); err != nil {
			return domain.Choices{}, err
		}
		choices.Intros = &choice
	}
	if record := doc.Cleared; record != nil {
		at, err := chosen(*record)
		if err != nil {
			return domain.Choices{}, err
		}
		choices.Cleared = &at
	}
	last := uint64(0)
	for _, record := range doc.Tracks {
		track, err := domain.NewTrackChoice(record.IMDb, record.Audio.wish(), record.Subtitles.wish())
		if err != nil {
			return domain.Choices{}, errors.New("tracks that are not what a title's may be")
		}
		if track.Chosen, err = chosen(record.chosenRecord); err != nil {
			return domain.Choices{}, err
		}
		// The tracks are written the first changed first.
		if track.Change <= last {
			return domain.Choices{}, errors.New("tracks that are not after the ones that changed before them")
		}
		if choices.Cleared != nil && !track.At.After(choices.Cleared.At) {
			return domain.Choices{}, errors.New("tracks that were chosen before their people cleared theirs")
		}
		if slices.ContainsFunc(choices.Tracks, func(other domain.TrackChoice) bool { return other.IMDb == track.IMDb }) {
			return domain.Choices{}, errors.New("the tracks of one title twice")
		}
		last = track.Change
		choices.Tracks = append(choices.Tracks, track)
	}
	return choices, nil
}

// KeepChoices writes a profile's choices in the place of what was kept.
func (p *People) KeepChoices(guest, profile string, choices domain.Choices) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	doc := choicesDocument{Version: choicesVersion, ID: choices.ID, Changes: choices.Changes, Tracks: make([]trackRecord, 0, len(choices.Tracks))}
	if c := choices.Subtitles; c != nil {
		doc.Subtitles = &subtitlesRecord{Language: c.Language, Off: c.Off, chosenRecord: chosenRecordOf(c.Chosen)}
	}
	if c := choices.Look; c != nil {
		doc.Look = &lookRecord{Size: string(c.Size), Background: c.Background, chosenRecord: chosenRecordOf(c.Chosen)}
	}
	if c := choices.Intros; c != nil {
		doc.Intros = &introsRecord{Skip: c.Skip, chosenRecord: chosenRecordOf(c.Chosen)}
	}
	if c := choices.Cleared; c != nil {
		record := chosenRecordOf(*c)
		doc.Cleared = &record
	}
	for _, track := range choices.Tracks {
		doc.Tracks = append(doc.Tracks, trackRecord{IMDb: track.IMDb, Audio: wishRecordOf(track.Audio), Subtitles: wishRecordOf(track.Subtitles), chosenRecord: chosenRecordOf(track.Chosen)})
	}
	return p.write(guest, nameOf(profile, choicesSuffix), doc, choicesMaxBytes)
}

// SetChoicesAside moves a profile's choices out of the way as they are.
func (p *People) SetChoicesAside(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.setAside(guest, nameOf(profile, choicesSuffix))
}

// RemoveChoices takes a profile's choices out, with what was set aside of
// them.
func (p *People) RemoveChoices(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.remove(guest, nameOf(profile, choicesSuffix))
}
