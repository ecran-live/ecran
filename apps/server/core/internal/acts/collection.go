package acts

import (
	"cmp"
	"context"
	"crypto/sha256"
	"encoding/base64"
	"errors"
	"io"
	"path"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Collection is the act on the films and episodes in the folders the server
// is given: reading them, holding what was found, answering a device from
// them before any plugin, playing a file, the ids the owner types for files
// that carry none, and the folders the owner names at the page.
//
// The folders are those of the variable where whoever started the server
// set it, and the page then names none; otherwise those the owner named at
// the page, which are kept.
//
// What a read finds is held in memory and made again at every start; only
// the folders the owner named and the ids the owner typed are kept. A folder
// that cannot be read keeps what the last read found: an unplugged drive
// empties nothing. Nothing is asked on the internet.
type Collection struct {
	owner   *Owner
	from    FoldersFrom
	reader  domain.Folders
	matches domain.MatchRecords
	clock   domain.Clock
	report  func(format string, args ...any)

	// reading lets one read run at a time.
	reading sync.Mutex

	mu sync.Mutex
	// read is the folders, in their order, each with what its last read
	// found.
	read  []FolderRead
	files map[string]domain.Found
	// titles are the files of each IMDb id, by their ids.
	titles map[string][]string
	// reads is how many reads run or wait their turn.
	reads int
}

// FoldersFrom is where the collection's folders come from.
type FoldersFrom struct {
	// Variable are the folders named when the server was started. Where
	// there is one they rule: the page names none and removes none.
	Variable []string
	// Kept is where the folders the owner names at the page are kept, and
	// Places how the owner is shown the machine's folders to name one.
	Kept   domain.FolderRecords
	Places domain.Places
	// Records is the folder the server keeps its own records in, which is
	// no folder of the collection's.
	Records string
	// Ready makes what the collection needs before its first folder is
	// named: the secret its versions are sealed under.
	Ready func() error
}

// FolderRead is what the last read of a folder found.
type FolderRead struct {
	Folder string
	// At is when it was last read whole; zero where it never was.
	At    time.Time
	Found []domain.Found
	// Why is what went wrong the last time it was read, and when; the files
	// are then the read's before.
	Why   error
	WhyAt time.Time
	// NotText is how many files were passed over for a name that is not
	// text.
	NotText int
}

// NewCollection puts the act together over its folders, in the order named:
// the variable's where there is one, the kept ones otherwise. With none, it
// holds nothing and answers nothing until the owner names one.
func NewCollection(owner *Owner, from FoldersFrom, reader domain.Folders, matches domain.MatchRecords, clock domain.Clock,
	report func(format string, args ...any)) *Collection {
	from.Variable = slices.Clone(from.Variable)
	c := &Collection{owner: owner, from: from, reader: reader, matches: matches, clock: clock, report: report,
		files: map[string]domain.Found{}, titles: map[string][]string{}}
	folders := from.Variable
	if !c.ruled() && from.Kept != nil {
		for _, kept := range from.Kept.Folders() {
			folders = append(folders, kept.Folder)
		}
	}
	for _, folder := range folders {
		c.read = append(c.read, FolderRead{Folder: folder})
	}
	return c
}

// ruled says whether the folders are the variable's, and so not the page's
// to name.
func (c *Collection) ruled() bool { return len(c.from.Variable) > 0 }

// fixed says whether the page names no folder: the variable rules, or the
// server was given nowhere to keep one.
func (c *Collection) fixed() bool { return c.ruled() || c.from.Kept == nil || c.from.Places == nil }

// Named says whether the collection has a folder.
func (c *Collection) Named() bool {
	if c == nil {
		return false
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	return len(c.read) > 0
}

// Folders are the collection's folders, in their order.
func (c *Collection) Folders() []string {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.folders()
}

// folders are the folders as they are now. c.mu is held.
func (c *Collection) folders() []string {
	folders := make([]string, 0, len(c.read))
	for _, read := range c.read {
		folders = append(folders, read.Folder)
	}
	return folders
}

// Read reads every folder, one after the other, and holds what it found.
// A read under way is waited for, and then read again.
func (c *Collection) Read() {
	if !c.Named() {
		return
	}
	c.begun()
	c.reading.Lock()
	defer c.reading.Unlock()
	c.readAll()
}

// ReadAgain has the folders read, at the owner's word, while the page is
// answered: a read under way already is not begun twice.
func (c *Collection) ReadAgain(token string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	if !c.Named() || !c.reading.TryLock() {
		return nil
	}
	c.begun()
	go func() {
		defer c.reading.Unlock()
		c.readAll()
	}()
	return nil
}

// begun notes a read that runs or waits its turn; readAll notes its end.
func (c *Collection) begun() {
	c.mu.Lock()
	c.reads++
	c.mu.Unlock()
}

// readAll reads the folders as they are when it begins. c.reading is held,
// and the read was noted as begun.
func (c *Collection) readAll() {
	c.mu.Lock()
	folders := c.folders()
	c.mu.Unlock()
	for _, folder := range folders {
		found, notText, err := c.readFolder(folder)
		now := c.clock.Now()
		c.mu.Lock()
		// A folder the owner removed while it was read is held no more.
		i := slices.IndexFunc(c.read, func(r FolderRead) bool { return r.Folder == folder })
		switch {
		case i < 0:
			err = nil
		case errors.Is(err, domain.ErrFolderUnread):
			// Not files that went: the last read's stand.
			c.read[i].Why, c.read[i].WhyAt = err, now
		default:
			c.read[i] = FolderRead{Folder: folder, At: now, Found: found, NotText: notText}
			if err != nil {
				c.read[i].Why, c.read[i].WhyAt = err, now
			}
		}
		c.mu.Unlock()
		if err != nil {
			c.report("the collection's folder %s: %v", folder, err)
		}
	}
	c.mu.Lock()
	c.reads--
	c.index()
	c.mu.Unlock()
}

// readFolder reads one folder: what each file is, by its name, an NFO
// beside it, or an id the owner typed.
func (c *Collection) readFolder(folder string) ([]domain.Found, int, error) {
	seen, err := c.reader.Walk(folder)
	if err != nil && !errors.Is(err, domain.ErrFolderCut) {
		return nil, 0, err
	}
	ids := map[string]string{}
	var found []domain.Found
	notText := 0
	for _, s := range seen {
		// A file whose path is not text is neither drawn nor told.
		if _, ok := domain.ReadLine(s.Path, domain.CollectionPathMost); !ok {
			notText++
			continue
		}
		found = append(found, c.identify(folder, s, ids))
	}
	return found, notText, err
}

// identify is what a file is. An episode is S01E02 or 1x02 in its name, of
// the series whose id the nearest folder above it carries, in its name or
// its tvshow.nfo. A film's id is in its name, its NFO, or its own folder's
// name or movie.nfo.
func (c *Collection) identify(folder string, s domain.Seen, ids map[string]string) domain.Found {
	base, dir := path.Base(s.Path), path.Dir(s.Path)
	f := domain.Found{Folder: folder, Seen: s}
	f.Height, f.HDR = domain.ReleaseInName(base)
	if season, episode, last, ok := domain.EpisodeInName(base); ok {
		f.Kind, f.Season, f.Episode, f.Last = domain.Series, season, episode, last
		f.Key = s.Path
		if first, _, deeper := strings.Cut(s.Path, "/"); deeper {
			f.Key = first
		}
		var from string
		f.Said, from = c.seriesID(folder, dir, ids)
		if from == "" {
			from = f.Key
		}
		f.Name, f.Year = domain.NameAndYear(nameOf(folder, from))
		return f
	}
	f.Kind, f.Key = domain.Movie, s.Path
	f.Said = c.filmID(folder, s.Path)
	f.Name, f.Year = domain.NameAndYear(strings.TrimSuffix(base, path.Ext(base)))
	if (f.Name == "" || f.Year == 0) && dir != "." {
		f.Name, f.Year = domain.NameAndYear(path.Base(dir))
	}
	return f
}

// filmID is a film's id: in its file's name, the NFO of its name, then its
// own folder's name or movie.nfo. A folder the operator named holds many
// films, and its name is none of theirs.
func (c *Collection) filmID(folder, at string) string {
	base, dir := path.Base(at), path.Dir(at)
	if id, ok := domain.IMDbInName(base); ok {
		return id
	}
	if id, ok := c.nfo(folder, strings.TrimSuffix(at, path.Ext(at))+".nfo"); ok {
		return id
	}
	if dir == "." {
		return ""
	}
	if id, ok := domain.IMDbInName(path.Base(dir)); ok {
		return id
	}
	id, _ := c.nfo(folder, path.Join(dir, "movie.nfo"))
	return id
}

// seriesID is the id of an episode's series, and the folder it was found
// at: the nearest folder above the file whose name or tvshow.nfo gives one,
// the named folder itself the last.
func (c *Collection) seriesID(folder, dir string, ids map[string]string) (string, string) {
	for {
		id, known := ids[dir]
		if !known {
			name := path.Base(dir)
			if dir == "." {
				name = filepath.Base(folder)
			}
			var ok bool
			if id, ok = domain.IMDbInName(name); !ok {
				id, _ = c.nfo(folder, path.Join(dir, "tvshow.nfo"))
			}
			ids[dir] = id
		}
		if id != "" {
			return id, dir
		}
		if dir == "." {
			return "", ""
		}
		dir = path.Dir(dir)
	}
}

func (c *Collection) nfo(folder, at string) (string, bool) {
	data, err := c.reader.Small(folder, at, domain.NFOMost)
	if err != nil {
		return "", false
	}
	return domain.IMDbInNFO(data)
}

// nameOf is a folder's own name, the named folder's for ".".
func nameOf(folder, dir string) string {
	if dir == "." {
		return filepath.Base(folder)
	}
	return path.Base(dir)
}

// fileID names a file of the collection in a version's reference: no path
// is sealed, only this, and it opens to nothing once the file went.
func fileID(folder, at string) string {
	sum := sha256.Sum256([]byte(folder + "\x00" + at))
	return base64.RawURLEncoding.EncodeToString(sum[:16])
}

// index makes the files' ids and titles anew, each file's id the one the
// owner typed for it where there is one, its name's otherwise. c.mu is held.
func (c *Collection) index() {
	typed := map[[2]string]domain.Title{}
	for _, m := range c.matches.Matches() {
		typed[[2]string{m.Folder, m.Path}] = m.Title
	}
	c.files, c.titles = map[string]domain.Found{}, map[string][]string{}
	for i := range c.read {
		for j := range c.read[i].Found {
			f := &c.read[i].Found[j]
			f.IMDb, f.Typed = f.Said, false
			if title, ok := typed[[2]string{f.Folder, f.Key}]; ok && title.Kind == f.Kind {
				f.IMDb, f.Typed = title.IMDb, true
			}
			id := fileID(f.Folder, f.Path)
			c.files[id] = *f
			if f.IMDb != "" {
				c.titles[f.IMDb] = append(c.titles[f.IMDb], id)
			}
		}
	}
}

// Offers are the collection's versions of what a device asked for, the
// tallest picture first. Each names its file by an id of the server's own.
func (c *Collection) Offers(asked domain.Asked) []domain.Offer {
	if !c.Named() {
		return nil
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	var offers []domain.Offer
	for _, id := range c.titles[asked.IMDb] {
		f := c.files[id]
		if !f.Holds(asked) {
			continue
		}
		base := path.Base(f.Path)
		offer := domain.Offer{Path: id, Height: f.Height, HDR: f.HDR}
		offer.Label, _ = domain.ReadLine(strings.TrimSuffix(base, path.Ext(base)), domain.LabelMost)
		if offer.Label == "" {
			offer.Label = domain.CollectionRowName
		}
		if name, ok := domain.ReadName(base, domain.FileNameMost); ok {
			offer.FileName = name
		}
		if domain.ReadFileBytes(f.Bytes) {
			offer.FileBytes = f.Bytes
		}
		offers = append(offers, offer)
	}
	slices.SortStableFunc(offers, func(a, b domain.Offer) int {
		return cmp.Or(cmp.Compare(b.Height, a.Height), cmp.Compare(a.Label, b.Label))
	})
	if len(offers) > domain.MaxVersions {
		offers = offers[:domain.MaxVersions]
	}
	return offers
}

// Row is the collection's row: its titles, the one with the newest file
// first. A file without an id is in no row.
func (c *Collection) Row() (domain.Row, bool) {
	if !c.Named() {
		return domain.Row{}, false
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	newest := map[domain.Title]domain.Found{}
	for _, f := range c.files {
		if f.IMDb == "" {
			continue
		}
		if other, has := newest[f.Title]; !has || f.Changed.After(other.Changed) {
			newest[f.Title] = f
		}
	}
	if len(newest) == 0 {
		return domain.Row{}, false
	}
	here := true
	var titles []domain.RowTitle
	for title, f := range newest {
		titles = append(titles, domain.RowTitle{Title: title, Name: f.Name, Year: f.Year, Here: &here})
	}
	slices.SortFunc(titles, func(a, b domain.RowTitle) int {
		return cmp.Or(newest[b.Title].Changed.Compare(newest[a.Title].Changed), cmp.Compare(a.IMDb, b.IMDb))
	})
	if len(titles) > domain.MaxRowTitles {
		titles = titles[:domain.MaxRowTitles]
	}
	return domain.Row{ID: domain.CollectionRowID, Name: domain.CollectionRowName, Titles: titles}, true
}

// Held is what the files of the folders say of a film or a series: its name
// and its year as they were read from a name, and of a series the episodes
// there are files of. Nothing where no file is the title's. It is what a
// server with no catalogue to ask says of a title, and nobody is asked for
// it.
func (c *Collection) Held(title domain.Title) (domain.CatalogueTitle, bool) {
	if !c.Named() {
		return domain.CatalogueTitle{}, false
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	files := make([]domain.Found, 0, len(c.titles[title.IMDb]))
	for _, id := range c.titles[title.IMDb] {
		files = append(files, c.files[id])
	}
	return domain.HeldTitle(title, files)
}

// Play is a file's bytes, the whole or one range, as what its first bytes
// say it is. A file that went since the last read is ended; one whose first
// bytes are no film's is not sent. ctx is the play's: once it ends, so do
// the bytes.
func (c *Collection) Play(ctx context.Context, id, method, byteRange string) (domain.PlayAnswer, error) {
	c.mu.Lock()
	f, ok := c.files[id]
	c.mu.Unlock()
	if !ok {
		return domain.PlayAnswer{}, domain.ErrVersionGone
	}
	file, err := c.reader.Open(f.Folder, f.Path)
	if err != nil {
		return domain.PlayAnswer{}, domain.ErrVersionGone
	}
	head := make([]byte, domain.HeadBytes)
	n, _ := file.ReadAt(head, 0)
	kind, ok := domain.TypeOfHead(head[:n])
	if !ok {
		file.Close()
		return domain.PlayAnswer{}, domain.ErrNotAFilm
	}
	span := domain.SpanOf(byteRange, file.Size())
	answer := domain.PlayAnswer{Status: span.Status, Length: span.Length, Range: span.Range, Type: kind}
	// A range past the end sends nothing, and neither does a HEAD.
	if span.Length == 0 || method == "HEAD" {
		file.Close()
		return answer, nil
	}
	answer.Body = &fileBody{ctx: ctx, Reader: io.NewSectionReader(file, span.From, span.Length), file: file}
	return answer, nil
}

// fileBody is a file's bytes while its play lasts: a play that is cut ends
// them at the next read.
type fileBody struct {
	ctx context.Context
	io.Reader
	file io.Closer
}

func (b *fileBody) Read(p []byte) (int, error) {
	if b.ctx.Err() != nil {
		return 0, context.Cause(b.ctx)
	}
	return b.Reader.Read(p)
}

func (b *fileBody) Close() error { return b.file.Close() }
