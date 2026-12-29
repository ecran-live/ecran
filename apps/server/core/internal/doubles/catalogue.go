package doubles

import (
	"context"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Source is a catalogue's source that counts what it is asked, and fails as
// a test tells it to: in front of another source, which answers.
type Source struct {
	// Behind answers what this one does not fail.
	Behind domain.CatalogueSource

	mu sync.Mutex
	// Fail, where it is set, is what every ask comes to.
	Fail error
	// Hold, where it is set, is waited for by every ask before it answers.
	Hold chan struct{}
	// Keys are the keys it was asked with, and Asks what for, in order.
	Keys []string
	Asks []string
}

var _ domain.CatalogueSource = (*Source)(nil)

func (s *Source) asked(ctx context.Context, key, what string) error {
	s.mu.Lock()
	s.Keys = append(s.Keys, key)
	s.Asks = append(s.Asks, what)
	fail, hold := s.Fail, s.Hold
	s.mu.Unlock()
	if hold != nil {
		select {
		case <-hold:
		case <-ctx.Done():
			return domain.ErrCatalogueSilent
		}
	}
	return fail
}

// Failing sets what every ask comes to from now on; nil answers again.
func (s *Source) Failing(err error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.Fail = err
}

// Asked are the asks so far.
func (s *Source) Asked() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]string{}, s.Asks...)
}

// AskedWith are the keys the asks were made with.
func (s *Source) AskedWith() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]string{}, s.Keys...)
}

func (s *Source) Name() string { return s.Behind.Name() }

func (s *Source) Answers(ctx context.Context, key string) error {
	if err := s.asked(ctx, key, "answers"); err != nil {
		return err
	}
	return s.Behind.Answers(ctx, key)
}

func (s *Source) Found(ctx context.Context, key, imdb string) (domain.CatalogueFound, error) {
	if err := s.asked(ctx, key, "found "+imdb); err != nil {
		return domain.CatalogueFound{}, err
	}
	return s.Behind.Found(ctx, key, imdb)
}

func (s *Source) Title(ctx context.Context, key string, found domain.CatalogueFound, language string) (domain.CatalogueTitle, error) {
	if err := s.asked(ctx, key, "title "+found.IMDb+" "+language); err != nil {
		return domain.CatalogueTitle{}, err
	}
	return s.Behind.Title(ctx, key, found, language)
}

func (s *Source) Picture(ctx context.Context, reference string) ([]byte, error) {
	if err := s.asked(ctx, "", "picture "+reference); err != nil {
		return nil, err
	}
	return s.Behind.Picture(ctx, reference)
}

func (s *Source) Shelf(ctx context.Context, key string, shelf domain.CatalogueShelf, language string) ([]domain.CatalogueListed, error) {
	if err := s.asked(ctx, key, "shelf "+shelf.ID+" "+language); err != nil {
		return nil, err
	}
	return s.Behind.Shelf(ctx, key, shelf, language)
}

func (s *Source) Search(ctx context.Context, key string, kind domain.TitleKind, words, language string) ([]domain.CatalogueListed, error) {
	if err := s.asked(ctx, key, "search "+string(kind)+" "+language+" "+words); err != nil {
		return nil, err
	}
	return s.Behind.Search(ctx, key, kind, words, language)
}

func (s *Source) IMDb(ctx context.Context, key, source string) (string, error) {
	if err := s.asked(ctx, key, "imdb "+source); err != nil {
		return "", err
	}
	return s.Behind.IMDb(ctx, key, source)
}

// CatalogueKeys is where a test's catalogue keeps its key: in memory.
type CatalogueKeys struct {
	mu    sync.Mutex
	key   string
	since time.Time
}

var _ domain.CatalogueKeyRecords = (*CatalogueKeys)(nil)

func (k *CatalogueKeys) CatalogueKey() (string, time.Time, bool) {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.key, k.since, k.key != ""
}

func (k *CatalogueKeys) KeepCatalogueKey(key string, since time.Time) error {
	k.mu.Lock()
	defer k.mu.Unlock()
	k.key, k.since = key, since
	return nil
}

func (k *CatalogueKeys) RemoveCatalogueKey() error {
	k.mu.Lock()
	defer k.mu.Unlock()
	k.key = ""
	return nil
}

// Copy is a catalogue's copy in memory.
type Copy struct {
	mu       sync.Mutex
	found    map[string]keptFound
	titles   map[string]keptTitle
	pictures map[string]keptPicture
	shelves  map[string]keptShelf
	known    map[string]keptKnown
}

type keptShelf struct {
	titles []domain.ShelfTitle
	at     time.Time
}

type keptKnown struct {
	imdb string
	at   time.Time
}

type keptFound struct {
	found domain.CatalogueFound
	at    time.Time
}

type keptTitle struct {
	title domain.CatalogueTitle
	at    time.Time
}

type keptPicture struct {
	picture []byte
	at      time.Time
}

var _ domain.CatalogueCopy = (*Copy)(nil)

// NewCopy is a copy that holds nothing.
func NewCopy() *Copy {
	return &Copy{found: map[string]keptFound{}, titles: map[string]keptTitle{}, pictures: map[string]keptPicture{},
		shelves: map[string]keptShelf{}, known: map[string]keptKnown{}}
}

func (c *Copy) Found(imdb string) (domain.CatalogueFound, time.Time, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.found[imdb]
	return kept.found, kept.at, has
}

func (c *Copy) KeepFound(found domain.CatalogueFound, at time.Time) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.found[found.IMDb] = keptFound{found, at}
	return nil
}

func (c *Copy) Title(title domain.Title, language string) (domain.CatalogueTitle, time.Time, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.titles[title.IMDb+"/"+string(title.Kind)+"/"+language]
	return kept.title, kept.at, has
}

func (c *Copy) KeepTitle(title domain.CatalogueTitle, language string, at time.Time) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.titles[title.IMDb+"/"+string(title.Kind)+"/"+language] = keptTitle{title, at}
	return nil
}

func (c *Copy) Picture(name string) ([]byte, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.pictures[name]
	return kept.picture, has
}

func (c *Copy) KeepPicture(name string, picture []byte, at time.Time) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.pictures[name] = keptPicture{picture, at}
	return nil
}

func (c *Copy) Shelf(id, language string) ([]domain.ShelfTitle, time.Time, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.shelves[id+"/"+language]
	return append([]domain.ShelfTitle{}, kept.titles...), kept.at, has
}

func (c *Copy) KeepShelf(id, language string, titles []domain.ShelfTitle, at time.Time) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.shelves[id+"/"+language] = keptShelf{append([]domain.ShelfTitle{}, titles...), at}
	return nil
}

func (c *Copy) Known(source string) (string, time.Time, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.known[source]
	return kept.imdb, kept.at, has
}

func (c *Copy) KeepKnown(source, imdb string, at time.Time) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.known[source] = keptKnown{imdb, at}
	return nil
}

func (c *Copy) Size() domain.CatalogueSize {
	c.mu.Lock()
	defer c.mu.Unlock()
	size := domain.CatalogueSize{Titles: len(c.found), Pictures: len(c.pictures), Shelves: len(c.shelves)}
	for _, kept := range c.pictures {
		size.Bytes += int64(len(kept.picture))
	}
	return size
}

func (c *Copy) Sweep(before time.Time, _ int64) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	for name, kept := range c.found {
		if kept.at.Before(before) {
			delete(c.found, name)
		}
	}
	for name, kept := range c.titles {
		if kept.at.Before(before) {
			delete(c.titles, name)
		}
	}
	for name, kept := range c.pictures {
		if kept.at.Before(before) {
			delete(c.pictures, name)
		}
	}
	for name, kept := range c.shelves {
		if kept.at.Before(before) {
			delete(c.shelves, name)
		}
	}
	for name, kept := range c.known {
		if kept.at.Before(before) {
			delete(c.known, name)
		}
	}
	return nil
}

func (c *Copy) Empty() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	clear(c.found)
	clear(c.titles)
	clear(c.pictures)
	clear(c.shelves)
	clear(c.known)
	return nil
}
