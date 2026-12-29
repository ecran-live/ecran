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
	"strings"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// What a person watched is kept beside the records and not in them: it
// changes as a play goes, and the records are written whole at every
// change. A profile's places are a file of their own, and its history
// another, each written the records' way (a new file, forced to the disk,
// put in the old one's place), read when it is asked for and held nowhere
// in between here. Its list and what it chose are two files more
// (people_chosen.go).
//
//	people/home/<profile>.places.json       one of the home's people
//	people/home/<profile>.history.json
//	people/<guest>/<profile>.places.json    one under a guest
//	people/<guest>/<profile>.history.json
//
// A guest's id and a profile's are written in hex: a profile's id is a
// device's own word, and no word of a device's is a file's name. A guest
// who goes takes a whole folder.

const (
	peopleFolder = "people"
	// homeFolder holds the home's people. It is no hex, so no guest's
	// folder has its name.
	homeFolder   = "home"
	placesSuffix = ".places.json"
	// asideSuffix is put after the name of a file that could not be read:
	// it is left as it is, and no longer in the way.
	asideSuffix = ".unreadable"
	// newInfix is in the name of a file that is being written.
	newInfix = ".new-"
	// placesVersion is the shape of a file of places.
	placesVersion = 1
	// placesMaxBytes is the most that is read of a file of places, and so
	// the most that is written of one.
	placesMaxBytes = 256 << 10

	historySuffix = ".history.json"
	// historyVersion is the shape of a file of a history.
	historyVersion = 1
	// historyMaxBytes is the most that is read of a file of a history, and
	// so the most that is written of one: what the most lines there may be
	// take, each as long as one may be.
	historyMaxBytes = 1 << 20
)

// People keeps what a person watched, in the records' folder.
type People struct {
	dir string
	mu  sync.Mutex
}

// People is where what a person watched is kept, in the folder these
// records hold for this server alone. What a write that did not finish
// left there is taken away.
func (f *File) People() *People {
	p := &People{dir: filepath.Join(f.dir, peopleFolder)}
	leftovers, _ := filepath.Glob(filepath.Join(p.dir, "*", "*"+newInfix+"*"))
	for _, name := range leftovers {
		os.Remove(name)
	}
	return p
}

// placesDocument is a file of places, whole.
type placesDocument struct {
	Version int `json:"version"`
	// ID tells this keeping from another of the same profile.
	ID string `json:"id"`
	// Changes is how many times the places changed.
	Changes uint64        `json:"changes"`
	Places  []placeRecord `json:"places"`
}

// placeRecord is a place as a file has it: ids and numbers, and no name of
// anything.
type placeRecord struct {
	Kind     string    `json:"kind"`
	IMDb     string    `json:"imdb"`
	Season   *int      `json:"season,omitzero"`
	Episode  *int      `json:"episode,omitzero"`
	State    string    `json:"state"`
	Position float64   `json:"position,omitzero"`
	Length   float64   `json:"length,omitzero"`
	At       time.Time `json:"at"`
	Change   uint64    `json:"change"`
}

func placeRecordOf(p domain.Standing) placeRecord {
	record := placeRecord{Kind: string(p.Kind), IMDb: p.IMDb, State: string(p.State), Position: p.Position, Length: p.Length, At: p.At.UTC(), Change: p.Change}
	if p.Kind == domain.Series {
		record.Season, record.Episode = &p.Season, &p.Episode
	}
	return record
}

// folderOf is the folder of the home's people, or of those under a guest.
func (p *People) folderOf(guest string) string {
	if guest == "" {
		return filepath.Join(p.dir, homeFolder)
	}
	return filepath.Join(p.dir, hex.EncodeToString([]byte(guest)))
}

// placesName is the name of the file of a profile's places.
func placesName(profile string) string {
	return hex.EncodeToString([]byte(profile)) + placesSuffix
}

// Places are a profile's, as its file has them. No file is no places.
func (p *People) Standings(guest, profile string) (domain.Standings, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), placesName(profile))
	file, err := os.Open(name)
	if errors.Is(err, fs.ErrNotExist) {
		return domain.Standings{}, nil
	}
	if err != nil {
		return domain.Standings{}, err
	}
	data, err := io.ReadAll(io.LimitReader(file, placesMaxBytes+1))
	file.Close()
	if err != nil {
		return domain.Standings{}, err
	}
	places, err := readPlaces(data)
	if err != nil {
		// The file is named by what it is called on the disk, which is
		// hex: nothing of a person is in the sentence.
		return domain.Standings{}, fmt.Errorf("%w: %s: %v", domain.ErrStandingsUnreadable, filepath.Join(filepath.Base(p.folderOf(guest)), placesName(profile)), err)
	}
	return places, nil
}

// readPlaces holds a file of places to what one may be: of this version,
// no larger than is written, each place inside its bounds, no two of one
// film or episode, and each change counted once and no further than the
// file says it counted.
func readPlaces(data []byte) (domain.Standings, error) {
	if len(data) > placesMaxBytes {
		return domain.Standings{}, fmt.Errorf("it is larger than %d bytes", placesMaxBytes)
	}
	var doc placesDocument
	if err := json.Unmarshal(data, &doc, json.RejectUnknownMembers(true)); err != nil {
		return domain.Standings{}, err
	}
	if doc.Version != placesVersion {
		return domain.Standings{}, fmt.Errorf("it is of version %d and this server reads version %d", doc.Version, placesVersion)
	}
	if !domain.IsStandingsID(doc.ID) {
		return domain.Standings{}, errors.New("it does not say which keeping it is")
	}
	if len(doc.Places) > domain.StandingsMost {
		return domain.Standings{}, fmt.Errorf("it has more than %d places", domain.StandingsMost)
	}
	places := domain.Standings{ID: doc.ID, Changes: doc.Changes}
	last := uint64(0)
	for _, record := range doc.Places {
		asked, err := domain.ReadAsked(record.Kind, record.IMDb, record.Season, record.Episode)
		if err != nil {
			return domain.Standings{}, errors.New("a place of what is no film and no episode")
		}
		place, err := domain.NewStanding(asked, domain.StandingState(record.State), record.Position, record.Length)
		if err != nil || record.At.IsZero() {
			return domain.Standings{}, errors.New("a place that is not what one may be")
		}
		// The places are written the first changed first.
		if record.Change <= last || record.Change > doc.Changes {
			return domain.Standings{}, errors.New("a place whose change is not counted as the file counts")
		}
		if slices.ContainsFunc(places.All, func(other domain.Standing) bool { return other.Asked == asked }) {
			return domain.Standings{}, errors.New("two places of one film or episode")
		}
		last = record.Change
		place.At, place.Change = record.At, record.Change
		places.All = append(places.All, place)
	}
	return places, nil
}

// KeepStandings writes a profile's places in the place of what was kept.
func (p *People) KeepStandings(guest, profile string, places domain.Standings) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	doc := placesDocument{Version: placesVersion, ID: places.ID, Changes: places.Changes, Places: make([]placeRecord, 0, len(places.All))}
	for _, place := range places.All {
		doc.Places = append(doc.Places, placeRecordOf(place))
	}
	var out bytes.Buffer
	if err := json.MarshalWrite(&out, doc, jsontext.WithIndent(" ")); err != nil {
		return err
	}
	out.WriteByte('\n')
	// Nothing is written that would not be read.
	if out.Len() > placesMaxBytes {
		return domain.ErrRecordsFull
	}
	folder := p.folderOf(guest)
	if err := os.MkdirAll(folder, 0o700); err != nil {
		return err
	}
	name := placesName(profile)
	return putInPlace(folder, name, name+newInfix, out.Bytes())
}

// SetStandingsAside moves a profile's file out of the way as it is, in the
// place of one that was set aside before: what could not be read is kept
// for whoever runs the server to look at, and only the last of it.
func (p *People) SetStandingsAside(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), placesName(profile))
	return replaceFile(name, name+asideSuffix)
}

// RemoveStandings takes a profile's places out, with what was set aside of
// them. None there is no failure.
func (p *People) RemoveStandings(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), placesName(profile))
	var failed error
	for _, each := range []string{name, name + asideSuffix} {
		if err := os.Remove(each); err != nil && !errors.Is(err, fs.ErrNotExist) {
			failed = err
		}
	}
	return failed
}

// historyDocument is a file of a history, whole.
type historyDocument struct {
	Version int          `json:"version"`
	Lines   []lineRecord `json:"lines"`
}

// lineRecord is a line as a file has it: ids and numbers, and no name of
// anything, a device's least of all.
type lineRecord struct {
	ID       string    `json:"id"`
	Kind     string    `json:"kind"`
	IMDb     string    `json:"imdb"`
	Season   *int      `json:"season,omitzero"`
	Episode  *int      `json:"episode,omitzero"`
	Device   string    `json:"device"`
	Began    time.Time `json:"began"`
	Heard    time.Time `json:"heard"`
	State    string    `json:"state"`
	Position float64   `json:"position,omitzero"`
	Length   float64   `json:"length,omitzero"`
}

func lineRecordOf(l domain.HistoryLine) lineRecord {
	record := lineRecord{ID: l.ID, Kind: string(l.Kind), IMDb: l.IMDb, Device: l.Device, Began: l.Began.UTC(), Heard: l.Heard.UTC(), State: string(l.State), Position: l.Position, Length: l.Length}
	if l.Kind == domain.Series {
		record.Season, record.Episode = &l.Season, &l.Episode
	}
	return record
}

// historyName is the name of the file of a profile's history.
func historyName(profile string) string {
	return hex.EncodeToString([]byte(profile)) + historySuffix
}

// History is a profile's, as its file has it. No file is no history.
func (p *People) History(guest, profile string) (domain.History, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), historyName(profile))
	file, err := os.Open(name)
	if errors.Is(err, fs.ErrNotExist) {
		return domain.History{}, nil
	}
	if err != nil {
		return domain.History{}, err
	}
	data, err := io.ReadAll(io.LimitReader(file, historyMaxBytes+1))
	file.Close()
	if err != nil {
		return domain.History{}, err
	}
	history, err := readHistory(data)
	if err != nil {
		// The file is named by what it is called on the disk, which is
		// hex: nothing of a person is in the sentence.
		return domain.History{}, fmt.Errorf("%w: %s: %v", domain.ErrHistoryUnreadable, filepath.Join(filepath.Base(p.folderOf(guest)), historyName(profile)), err)
	}
	return history, nil
}

// readHistory holds a file of a history to what one may be: of this
// version, no larger than is written, each line inside its bounds, no two
// of one id, and the one that began last first, as they are written.
func readHistory(data []byte) (domain.History, error) {
	if len(data) > historyMaxBytes {
		return domain.History{}, fmt.Errorf("it is larger than %d bytes", historyMaxBytes)
	}
	var doc historyDocument
	if err := json.Unmarshal(data, &doc, json.RejectUnknownMembers(true)); err != nil {
		return domain.History{}, err
	}
	if doc.Version != historyVersion {
		return domain.History{}, fmt.Errorf("it is of version %d and this server reads version %d", doc.Version, historyVersion)
	}
	if len(doc.Lines) > domain.HistoryMost {
		return domain.History{}, fmt.Errorf("it has more than %d lines", domain.HistoryMost)
	}
	var history domain.History
	for _, record := range doc.Lines {
		asked, err := domain.ReadAsked(record.Kind, record.IMDb, record.Season, record.Episode)
		if err != nil {
			return domain.History{}, errors.New("a line of what is no film and no episode")
		}
		line, err := domain.NewHistoryLine(record.ID, asked, record.Device, domain.StandingState(record.State), record.Position, record.Length, record.Began, record.Heard)
		if err != nil {
			return domain.History{}, errors.New("a line that is not what one may be")
		}
		if slices.ContainsFunc(history.Lines, func(other domain.HistoryLine) bool { return other.ID == line.ID }) {
			return domain.History{}, errors.New("two lines of one id")
		}
		history.Lines = append(history.Lines, line)
	}
	if !history.Ordered() {
		return domain.History{}, errors.New("a line that is not after the one that began later")
	}
	return history, nil
}

// KeepHistory writes a profile's history in the place of what was kept.
func (p *People) KeepHistory(guest, profile string, history domain.History) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	doc := historyDocument{Version: historyVersion, Lines: make([]lineRecord, 0, len(history.Lines))}
	for _, line := range history.Lines {
		doc.Lines = append(doc.Lines, lineRecordOf(line))
	}
	var out bytes.Buffer
	if err := json.MarshalWrite(&out, doc, jsontext.WithIndent(" ")); err != nil {
		return err
	}
	out.WriteByte('\n')
	// Nothing is written that would not be read.
	if out.Len() > historyMaxBytes {
		return domain.ErrRecordsFull
	}
	folder := p.folderOf(guest)
	if err := os.MkdirAll(folder, 0o700); err != nil {
		return err
	}
	name := historyName(profile)
	return putInPlace(folder, name, name+newInfix, out.Bytes())
}

// SetHistoryAside moves a profile's history out of the way as it is, in the
// place of one that was set aside before.
func (p *People) SetHistoryAside(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), historyName(profile))
	return replaceFile(name, name+asideSuffix)
}

// RemoveHistory takes a profile's history out, with what was set aside of
// it. None there is no failure.
func (p *People) RemoveHistory(guest, profile string) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	name := filepath.Join(p.folderOf(guest), historyName(profile))
	var failed error
	for _, each := range []string{name, name + asideSuffix} {
		if err := os.Remove(each); err != nil && !errors.Is(err, fs.ErrNotExist) {
			failed = err
		}
	}
	return failed
}

// RemoveStandingsUnder takes out everything kept under a guest, their
// histories, their lists and their choices with their places: their folder. The home's is nobody's to take
// whole.
func (p *People) RemoveStandingsUnder(guest string) error {
	if guest == "" {
		return errors.New("the home's people are taken out one by one")
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	return os.RemoveAll(p.folderOf(guest))
}

// StandingsKept names everybody a file is kept of (places, a history, a
// list, choices), one that was set aside among them. What is in the folder
// and was not written here is not named, and is left alone.
func (p *People) StandingsKept() ([]domain.StandingsOf, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	folders, err := os.ReadDir(p.dir)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var kept []domain.StandingsOf
	for _, folder := range folders {
		guest := ""
		if folder.Name() != homeFolder {
			raw, err := hex.DecodeString(folder.Name())
			if err != nil || len(raw) == 0 || folder.Name() != hex.EncodeToString(raw) {
				continue
			}
			guest = string(raw)
		}
		if !folder.IsDir() {
			continue
		}
		files, err := os.ReadDir(filepath.Join(p.dir, folder.Name()))
		if err != nil {
			return nil, err
		}
		for _, file := range files {
			// A file of places, of a history, of a list or of choices, or
			// one of them that was set aside.
			whole := strings.TrimSuffix(file.Name(), asideSuffix)
			stem, found := "", false
			for _, suffix := range keptSuffixes {
				if stem, found = strings.CutSuffix(whole, suffix); found {
					break
				}
			}
			raw, err := hex.DecodeString(stem)
			if !found || err != nil || len(raw) == 0 || stem != hex.EncodeToString(raw) {
				continue
			}
			of := domain.StandingsOf{Guest: guest, Profile: string(raw)}
			if !slices.Contains(kept, of) {
				kept = append(kept, of)
			}
		}
		// A guest whose folder is empty is still somebody something was
		// kept of: the folder goes with them.
		if guest != "" && len(files) == 0 {
			kept = append(kept, domain.StandingsOf{Guest: guest})
		}
	}
	return kept, nil
}
