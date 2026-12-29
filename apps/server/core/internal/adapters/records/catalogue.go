package records

import (
	"cmp"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json/jsontext"
	json "encoding/json/v2"
	"errors"
	"io"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// The catalogue's key is a record; what the source said is a copy, kept in a
// folder beside the records, a file a thing: what a title was found as, a
// title's words in a language, a picture, a shelf's titles in a language,
// the id of IMDb's a title of the source's was learnt to have. A copy is not
// a record: it is not
// forced to the disk, a file of it that cannot be read is as one that is not
// there, and all of it may be thrown away, since the source can be asked
// again.
//
// A file's name is made of an IMDb id, a language's two letters, a
// picture's word and numbers, a shelf's id as the server itself spells it,
// each held by the domain before it comes here: no word of the source's or
// of a device's is a file's name. Where a thing is kept by the source's own
// word for it (an id that was learnt), the file is named by that word's
// hash. The day a file
// was fetched is in its name too, so that how old it is does not hang on a
// clock of the disk's that a copy of the folder changes.

const (
	catalogueFolder = "catalogue"
	foundFolder     = "found"
	titlesFolder    = "titles"
	picturesFolder  = "pictures"
	shelvesFolder   = "shelves"
	knownFolder     = "ids"
	// copyMaxBytes is the most that is read of one file of a title's words.
	copyMaxBytes = 4 << 20
	copyVersion  = 1
)

// catalogueRecord is the key the owner typed for the catalogue's source.
type catalogueRecord struct {
	Key   string    `json:"key"`
	Since time.Time `json:"since"`
}

func (r catalogueRecord) key() (string, error) {
	if read, err := domain.ReadCatalogueKey(r.Key); err != nil || read != r.Key {
		return "", errors.New("a key of the catalogue's that is not one a key may be")
	}
	return r.Key, nil
}

// CatalogueKey is the key the owner typed, since when, and whether there is
// one.
func (f *File) CatalogueKey() (string, time.Time, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Catalogue == nil {
		return "", time.Time{}, false
	}
	return f.doc.Catalogue.Key, f.doc.Catalogue.Since, true
}

// KeepCatalogueKey keeps a key, in the place of the one before.
func (f *File) KeepCatalogueKey(key string, since time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.change(func(doc *document) {
		doc.Catalogue = &catalogueRecord{Key: key, Since: since.UTC()}
	})
}

// RemoveCatalogueKey takes the key out.
func (f *File) RemoveCatalogueKey() error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.doc.Catalogue == nil {
		return nil
	}
	return f.change(func(doc *document) { doc.Catalogue = nil })
}

// Catalogue keeps the copy of what the catalogue's source said.
type Catalogue struct {
	dir string

	mu sync.Mutex
	// kept is every file of the copy, by its folder and its name without
	// the day: how large it is, the day it was fetched, and where it stands
	// among the others by when it was last kept or handed to a device.
	kept map[string]*keptFile
	// turn counts what is kept and handed out since the server started:
	// what was there before stands by its day, before all of it.
	turn uint64
}

type keptFile struct {
	folder, name string
	day          int64
	bytes        int64
	// shown is the turn it was last kept or handed out at.
	shown uint64
}

// path is where the file is.
func (k *keptFile) path(dir string) string {
	return filepath.Join(dir, k.folder, k.name+"."+strconv.FormatInt(k.day, 10))
}

// Catalogue is where the copy of the catalogue is kept, in the folder these
// records hold for this server alone. What is there is counted, and what a
// write that did not finish left, or anything that is no file of a copy's,
// is taken away.
func (f *File) Catalogue() *Catalogue {
	c := &Catalogue{dir: filepath.Join(f.dir, catalogueFolder), kept: map[string]*keptFile{}, turn: 1 << 32}
	for _, folder := range []string{foundFolder, titlesFolder, picturesFolder, shelvesFolder, knownFolder} {
		entries, _ := os.ReadDir(filepath.Join(c.dir, folder))
		for _, entry := range entries {
			info, err := entry.Info()
			at := strings.LastIndexByte(entry.Name(), '.')
			var day int64
			if err == nil && at > 0 {
				day, err = strconv.ParseInt(entry.Name()[at+1:], 10, 64)
			}
			if err != nil || at <= 0 || !info.Mode().IsRegular() || strings.Contains(entry.Name(), newInfix) {
				os.Remove(filepath.Join(c.dir, folder, entry.Name()))
				continue
			}
			one := &keptFile{folder: folder, name: entry.Name()[:at], day: day, bytes: info.Size(), shown: uint64(max(day, 0))}
			if before, twice := c.kept[folder+"/"+one.name]; twice {
				// Two days of one thing: the older goes.
				older := one
				if before.day < one.day {
					older, c.kept[folder+"/"+one.name] = before, one
				}
				os.Remove(older.path(c.dir))
				continue
			}
			c.kept[folder+"/"+one.name] = one
		}
	}
	return c
}

func dayOf(day int64) time.Time { return time.Unix(day*86400, 0).UTC() }

func dayAt(at time.Time) int64 { return at.Unix() / 86400 }

// read is a file of the copy, whole, and the moment of the day it was
// fetched; nothing where there is none, or more of it than most.
func (c *Catalogue) read(folder, name string, most int64, shown bool) ([]byte, time.Time, bool) {
	c.mu.Lock()
	one, has := c.kept[folder+"/"+name]
	var path string
	if has {
		path = one.path(c.dir)
		if shown {
			c.turn++
			one.shown = c.turn
		}
	}
	c.mu.Unlock()
	if !has {
		return nil, time.Time{}, false
	}
	file, err := os.Open(path)
	if err != nil {
		return nil, time.Time{}, false
	}
	defer file.Close()
	data, err := io.ReadAll(io.LimitReader(file, most+1))
	if err != nil || int64(len(data)) > most {
		return nil, time.Time{}, false
	}
	return data, dayOf(one.day), true
}

// keep writes a file of the copy in the place of the one of the same name,
// whatever day that was fetched.
func (c *Catalogue) keep(folder, name string, data []byte, at time.Time) error {
	dir := filepath.Join(c.dir, folder)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return err
	}
	one := &keptFile{folder: folder, name: name, day: dayAt(at), bytes: int64(len(data))}
	temp, err := os.CreateTemp(dir, name+newInfix+"*")
	if err != nil {
		return err
	}
	_, err = temp.Write(data)
	if closed := temp.Close(); err == nil {
		err = closed
	}
	if err == nil {
		err = replaceFile(temp.Name(), one.path(c.dir))
	}
	if err != nil {
		os.Remove(temp.Name())
		return err
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	c.turn++
	one.shown = c.turn
	if before, had := c.kept[folder+"/"+name]; had && before.day != one.day {
		os.Remove(before.path(c.dir))
	}
	c.kept[folder+"/"+name] = one
	return nil
}

// foundDocument is what a title was found as, as a file has it.
type foundDocument struct {
	Version int    `json:"version"`
	Kind    string `json:"kind"`
	IMDb    string `json:"imdb"`
	Source  string `json:"source"`
	Name    string `json:"name"`
	Year    int    `json:"year,omitzero"`
	Poster  string `json:"poster,omitzero"`
	Wide    string `json:"wide,omitzero"`
}

func foundDocumentOf(found domain.CatalogueFound) foundDocument {
	return foundDocument{Version: copyVersion, Kind: string(found.Kind), IMDb: found.IMDb, Source: found.Source, Name: found.Name, Year: found.Year, Poster: found.Poster, Wide: found.Wide}
}

func (d foundDocument) found() domain.CatalogueFound {
	return domain.CatalogueFound{Title: domain.Title{Kind: domain.TitleKind(d.Kind), IMDb: d.IMDb}, Source: d.Source, Name: d.Name, Year: d.Year, Poster: d.Poster, Wide: d.Wide}
}

// Found is what a title was found as, and when.
func (c *Catalogue) Found(imdb string) (domain.CatalogueFound, time.Time, bool) {
	data, at, has := c.read(foundFolder, imdb, copyMaxBytes, false)
	if !has {
		return domain.CatalogueFound{}, time.Time{}, false
	}
	var doc foundDocument
	if json.Unmarshal(data, &doc) != nil || doc.Version != copyVersion || doc.IMDb != imdb {
		return domain.CatalogueFound{}, time.Time{}, false
	}
	found, err := domain.ReadCatalogueFound(doc.found())
	return found, at, err == nil
}

// KeepFound keeps what a title was found as.
func (c *Catalogue) KeepFound(found domain.CatalogueFound, at time.Time) error {
	data, err := json.Marshal(foundDocumentOf(found))
	if err != nil {
		return err
	}
	return c.keep(foundFolder, found.IMDb, data, at)
}

// titleDocument is a title's words in a language, as a file has them.
type titleDocument struct {
	foundDocument
	Language  string           `json:"language"`
	Until     int              `json:"until,omitzero"`
	Words     string           `json:"words,omitzero"`
	Minutes   int              `json:"minutes,omitzero"`
	Rating    float64          `json:"rating,omitzero"`
	Votes     int              `json:"votes,omitzero"`
	Genres    []string         `json:"genres,omitzero"`
	Cast      []string         `json:"cast,omitzero"`
	Directors []string         `json:"directors,omitzero"`
	Writers   []string         `json:"writers,omitzero"`
	Released  string           `json:"released,omitzero"`
	Countries []string         `json:"countries,omitzero"`
	Logo      string           `json:"logo,omitzero"`
	Seasons   []seasonDocument `json:"seasons,omitzero"`
}

type seasonDocument struct {
	Number   int               `json:"number"`
	Episodes []episodeDocument `json:"episodes,omitzero"`
}

type episodeDocument struct {
	Number  int    `json:"number"`
	Name    string `json:"name,omitzero"`
	Words   string `json:"words,omitzero"`
	Aired   string `json:"aired,omitzero"`
	Minutes int    `json:"minutes,omitzero"`
	Still   string `json:"still,omitzero"`
}

func titleName(title domain.Title, language string) string {
	return title.IMDb + "." + string(title.Kind) + "." + language
}

// Title is a title's words in a language, and when they were fetched. What
// the file says is held to the domain's bounds again.
func (c *Catalogue) Title(title domain.Title, language string) (domain.CatalogueTitle, time.Time, bool) {
	data, at, has := c.read(titlesFolder, titleName(title, language), copyMaxBytes, false)
	if !has {
		return domain.CatalogueTitle{}, time.Time{}, false
	}
	var doc titleDocument
	if json.Unmarshal(data, &doc) != nil || doc.Version != copyVersion || doc.IMDb != title.IMDb || doc.Kind != string(title.Kind) || doc.Language != language {
		return domain.CatalogueTitle{}, time.Time{}, false
	}
	said := domain.CatalogueTitle{CatalogueFound: doc.found(), Until: doc.Until, Words: doc.Words, Minutes: doc.Minutes, Rating: doc.Rating, Votes: doc.Votes,
		Genres: doc.Genres, Cast: doc.Cast, Directors: doc.Directors, Writers: doc.Writers, Released: doc.Released, Countries: doc.Countries, Logo: doc.Logo}
	for _, season := range doc.Seasons {
		one := domain.CatalogueSeason{Number: season.Number}
		for _, episode := range season.Episodes {
			one.Episodes = append(one.Episodes, domain.CatalogueEpisode(episode))
		}
		said.Seasons = append(said.Seasons, one)
	}
	held, err := domain.ReadCatalogueTitle(said)
	return held, at, err == nil
}

// KeepTitle keeps a title's words in a language. Words too many to be read
// back are not written.
func (c *Catalogue) KeepTitle(title domain.CatalogueTitle, language string, at time.Time) error {
	doc := titleDocument{foundDocument: foundDocumentOf(title.CatalogueFound), Language: language, Until: title.Until, Words: title.Words, Minutes: title.Minutes,
		Rating: title.Rating, Votes: title.Votes, Genres: title.Genres, Cast: title.Cast, Directors: title.Directors, Writers: title.Writers,
		Released: title.Released, Countries: title.Countries, Logo: title.Logo}
	for _, season := range title.Seasons {
		one := seasonDocument{Number: season.Number}
		for _, episode := range season.Episodes {
			one.Episodes = append(one.Episodes, episodeDocument(episode))
		}
		doc.Seasons = append(doc.Seasons, one)
	}
	data, err := json.Marshal(doc, jsontext.WithIndent(" "))
	if err != nil {
		return err
	}
	if len(data) > copyMaxBytes {
		return domain.ErrRecordsFull
	}
	return c.keep(titlesFolder, titleName(title.Title, language), data, at)
}

// Picture is a picture by its name in the copy. That it was handed out is
// noted, in memory and by no clock: the pictures shown longest ago go first.
func (c *Catalogue) Picture(name string) ([]byte, bool) {
	data, _, has := c.read(picturesFolder, name, domain.PictureMost, true)
	return data, has
}

// KeepPicture keeps a picture under its name.
func (c *Catalogue) KeepPicture(name string, picture []byte, at time.Time) error {
	if len(picture) > domain.PictureMost {
		return domain.ErrRecordsFull
	}
	return c.keep(picturesFolder, name, picture, at)
}

// shelfDocument is a shelf's titles in a language, as a file has them.
type shelfDocument struct {
	Version  int                  `json:"version"`
	ID       string               `json:"id"`
	Language string               `json:"language"`
	Titles   []shelfTitleDocument `json:"titles"`
}

type shelfTitleDocument struct {
	Kind   string  `json:"kind"`
	IMDb   string  `json:"imdb"`
	Name   string  `json:"name"`
	Year   int     `json:"year,omitzero"`
	Words  string  `json:"words,omitzero"`
	Rating float64 `json:"rating,omitzero"`
	Votes  int     `json:"votes,omitzero"`
	Poster bool    `json:"poster,omitzero"`
	Wide   bool    `json:"wide,omitzero"`
}

func shelfName(id, language string) string { return id + "." + language }

// Shelf is a shelf's titles in a language, and when they were fetched. What
// the file says is held to the domain's bounds again.
func (c *Catalogue) Shelf(id, language string) ([]domain.ShelfTitle, time.Time, bool) {
	data, at, has := c.read(shelvesFolder, shelfName(id, language), copyMaxBytes, false)
	if !has {
		return nil, time.Time{}, false
	}
	var doc shelfDocument
	if json.Unmarshal(data, &doc) != nil || doc.Version != copyVersion || doc.ID != id || doc.Language != language {
		return nil, time.Time{}, false
	}
	said := make([]domain.ShelfTitle, 0, len(doc.Titles))
	for _, one := range doc.Titles {
		said = append(said, domain.ShelfTitle{Title: domain.Title{Kind: domain.TitleKind(one.Kind), IMDb: one.IMDb}, Name: one.Name, Year: one.Year, Words: one.Words,
			Rating: one.Rating, Votes: one.Votes, Poster: one.Poster, Wide: one.Wide})
	}
	return domain.ReadShelfTitles(said, domain.CatalogueShelfMost), at, true
}

// KeepShelf keeps a shelf's titles in a language.
func (c *Catalogue) KeepShelf(id, language string, titles []domain.ShelfTitle, at time.Time) error {
	doc := shelfDocument{Version: copyVersion, ID: id, Language: language, Titles: make([]shelfTitleDocument, 0, len(titles))}
	for _, one := range titles {
		doc.Titles = append(doc.Titles, shelfTitleDocument{Kind: string(one.Kind), IMDb: one.IMDb, Name: one.Name, Year: one.Year, Words: one.Words,
			Rating: one.Rating, Votes: one.Votes, Poster: one.Poster, Wide: one.Wide})
	}
	data, err := json.Marshal(doc, jsontext.WithIndent(" "))
	if err != nil {
		return err
	}
	if len(data) > copyMaxBytes {
		return domain.ErrRecordsFull
	}
	return c.keep(shelvesFolder, shelfName(id, language), data, at)
}

// knownDocument is the id of IMDb's a title of the source's was learnt to
// have, as a file has it.
type knownDocument struct {
	Version int    `json:"version"`
	Source  string `json:"source"`
	IMDb    string `json:"imdb"`
}

// knownName is the name of the file an id is kept in: the hash of the
// source's word, in hex, since that word is no file's name.
func knownName(source string) string {
	hash := sha256.Sum256([]byte(source))
	return hex.EncodeToString(hash[:16])
}

// Known is IMDb's id of what the source calls by a word of its own, and
// when it was learnt.
func (c *Catalogue) Known(source string) (string, time.Time, bool) {
	data, at, has := c.read(knownFolder, knownName(source), copyMaxBytes, false)
	if !has {
		return "", time.Time{}, false
	}
	var doc knownDocument
	if json.Unmarshal(data, &doc) != nil || doc.Version != copyVersion || doc.Source != source {
		return "", time.Time{}, false
	}
	if _, err := domain.ReadTitle(string(domain.Movie), doc.IMDb); err != nil {
		return "", time.Time{}, false
	}
	return doc.IMDb, at, true
}

// KeepKnown keeps the id of IMDb's that a title of the source's has.
func (c *Catalogue) KeepKnown(source, imdb string, at time.Time) error {
	data, err := json.Marshal(knownDocument{Version: copyVersion, Source: source, IMDb: imdb})
	if err != nil {
		return err
	}
	return c.keep(knownFolder, knownName(source), data, at)
}

// Size is how much is kept: the titles that were found, the pictures, the
// shelves, and the bytes of all of it.
func (c *Catalogue) Size() domain.CatalogueSize {
	c.mu.Lock()
	defer c.mu.Unlock()
	var size domain.CatalogueSize
	for _, one := range c.kept {
		switch one.folder {
		case foundFolder:
			size.Titles++
		case picturesFolder:
			size.Pictures++
		case shelvesFolder:
			size.Shelves++
		}
		size.Bytes += one.bytes
	}
	return size
}

// Sweep takes out everything fetched before the day of a moment, and then
// the pictures handed out longest ago until the copy is within most.
func (c *Catalogue) Sweep(before time.Time, most int64) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	day, total := dayAt(before), int64(0)
	var pictures []*keptFile
	for key, one := range c.kept {
		if one.day < day {
			os.Remove(one.path(c.dir))
			delete(c.kept, key)
			continue
		}
		if total += one.bytes; one.folder == picturesFolder {
			pictures = append(pictures, one)
		}
	}
	slices.SortFunc(pictures, func(a, b *keptFile) int { return cmp.Or(cmp.Compare(a.shown, b.shown), cmp.Compare(a.name, b.name)) })
	for _, one := range pictures {
		if total <= most {
			break
		}
		os.Remove(one.path(c.dir))
		delete(c.kept, one.folder+"/"+one.name)
		total -= one.bytes
	}
	return nil
}

// Empty throws the whole copy away.
func (c *Catalogue) Empty() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.kept = map[string]*keptFile{}
	return os.RemoveAll(c.dir)
}
