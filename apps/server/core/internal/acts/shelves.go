package acts

import (
	"context"
	"errors"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// The shelves an app browses, and what a search finds: the source's lists,
// told to a device by IMDb's ids.
//
// The source lists a title by a word of its own and by no id of IMDb's, and
// everything the server keeps of a title is by that id. So each title of a
// list is asked for its id, once: what was learnt is kept in the copy, and
// what the list said of the title with it, so that its pictures cost no
// ask of their own. A title the source has no id of IMDb's for is left out.
//
// A shelf is kept as a title's words are: told from the copy, and asked
// anew behind the answer once it has stood a day. What somebody typed into a
// search is sent to the source, and its answer is held an hour, in memory:
// neither is written anywhere, and no line of the log has either.

// Shelves is which shelves a page of an app has, for a device. It asks the
// source nothing: the shelves are the server's own to name. A server with no
// catalogue has none.
func (c *Catalogue) Shelves(device domain.Device, page string) ([]domain.CatalogueShelf, error) {
	if _, err := c.guests.held(device); err != nil {
		return nil, err
	}
	shelves, err := domain.CataloguePage(page, c.clock.Now().Year())
	if err != nil {
		return nil, err
	}
	if _, err := c.key(); err != nil {
		return nil, err
	}
	return shelves, nil
}

// Shelf is a shelf's titles, in a language, for a device: from the copy
// where they have stood less than a day; from the copy at once, and asked
// anew behind the answer, where they have stood longer; from the source
// where the copy has none.
func (c *Catalogue) Shelf(ctx context.Context, device domain.Device, id, language string) (domain.CatalogueShelf, []domain.ShelfTitle, error) {
	guest, err := c.guests.held(device)
	if err != nil {
		return domain.CatalogueShelf{}, nil, err
	}
	shelf, err := domain.ReadCatalogueShelf(id, c.clock.Now().Year())
	if err != nil {
		return domain.CatalogueShelf{}, nil, err
	}
	if language, err = domain.ReadAppLanguage(language); err != nil {
		return domain.CatalogueShelf{}, nil, err
	}
	key, err := c.key()
	if err != nil {
		return domain.CatalogueShelf{}, nil, err
	}
	if kept, at, has := c.copy.Shelf(shelf.ID, language); has {
		if c.clock.Now().Sub(at) >= domain.CatalogueWordsFresh {
			// The answer does not wait: the next one has the new list.
			go func() {
				ctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), domain.CatalogueWait)
				defer cancel()
				c.fetchShelf(ctx, guest, key, shelf, language, true)
			}()
		}
		return shelf, kept, nil
	}
	titles, err := c.fetchShelf(ctx, guest, key, shelf, language, false)
	return shelf, titles, err
}

// fetchShelf asks the source for a shelf's list, learns the ids of its
// titles and keeps the shelf. anew: what the copy has is old, and is asked
// for again.
func (c *Catalogue) fetchShelf(ctx context.Context, guest *domain.Guest, key string, shelf domain.CatalogueShelf, language string, anew bool) ([]domain.ShelfTitle, error) {
	if c.isNone("shelf/" + shelf.ID) {
		return nil, domain.ErrNoSuchShelf
	}
	var titles []domain.ShelfTitle
	brought := false
	err := c.once(ctx, "shelf/"+shelf.ID+"/"+language, func() error {
		if kept, at, has := c.copy.Shelf(shelf.ID, language); has && (!anew || c.clock.Now().Sub(at) < domain.CatalogueWordsFresh) {
			titles, brought = kept, true
			return nil
		}
		var listed []domain.CatalogueListed
		err := c.ask(ctx, guest, func() (err error) {
			listed, err = c.source.Shelf(ctx, key, shelf, language)
			return err
		})
		if errors.Is(err, domain.ErrNoSuchShelf) {
			c.setNone("shelf/" + shelf.ID)
		}
		if err != nil {
			return err
		}
		if titles, err = c.known(ctx, guest, key, listed); err != nil {
			return err
		}
		brought = true
		if err := c.copy.KeepShelf(shelf.ID, language, titles, c.clock.Now()); err != nil {
			c.log("the catalogue's copy could not be written: " + err.Error())
		}
		return nil
	})
	if err == nil && !brought {
		// Another device's ask brought it: it is in the copy now.
		if kept, _, has := c.copy.Shelf(shelf.ID, language); has {
			return kept, nil
		}
		return nil, domain.ErrCatalogueSilent
	}
	return titles, err
}

// known makes of what the source listed the titles a device is told of:
// each by IMDb's id, in the list's order, a title that has none left out and
// one listed twice told once. Where the source could not be asked for one of
// them the whole is not told: a list with holes, kept for a day, would say
// that the others are not on it.
func (c *Catalogue) known(ctx context.Context, guest *domain.Guest, key string, listed []domain.CatalogueListed) ([]domain.ShelfTitle, error) {
	if len(listed) > domain.CatalogueShelfMost {
		listed = listed[:domain.CatalogueShelfMost]
	}
	ids, failures := make([]string, len(listed)), make([]error, len(listed))
	var group sync.WaitGroup
	for i, one := range listed {
		group.Go(func() { ids[i], failures[i] = c.imdb(ctx, guest, key, one) })
	}
	group.Wait()
	said := make([]domain.ShelfTitle, 0, len(listed))
	for i, one := range listed {
		switch {
		case errors.Is(failures[i], domain.ErrNoSuchTitle):
			continue
		case failures[i] != nil:
			return nil, failures[i]
		}
		if title, is := domain.ShelfTitleOf(one, ids[i]); is {
			said = append(said, title)
		}
	}
	return domain.ReadShelfTitles(said, domain.CatalogueShelfMost), nil
}

// imdb is IMDb's id of a title the source listed: from the copy, or asked
// of the source once and kept, with what the list said of the title, which
// is what its pictures are asked for by.
func (c *Catalogue) imdb(ctx context.Context, guest *domain.Guest, key string, listed domain.CatalogueListed) (string, error) {
	if kept, _, has := c.copy.Known(listed.Source); has {
		return kept, nil
	}
	none := "known/" + listed.Source
	if c.isNone(none) {
		return "", domain.ErrNoSuchTitle
	}
	imdb := ""
	err := c.once(ctx, none, func() error {
		if kept, _, has := c.copy.Known(listed.Source); has {
			imdb = kept
			return nil
		}
		var said string
		err := c.ask(ctx, guest, func() (err error) {
			said, err = c.source.IMDb(ctx, key, listed.Source)
			return err
		})
		var found domain.CatalogueFound
		if err == nil {
			// What the source says is an id is held as one here too.
			if found, err = listed.Found(said); err != nil {
				err = domain.ErrNoSuchTitle
			}
		}
		if errors.Is(err, domain.ErrNoSuchTitle) {
			c.setNone(none)
		}
		if err != nil {
			return err
		}
		imdb = found.IMDb
		now := c.clock.Now()
		if err := c.copy.KeepKnown(listed.Source, imdb, now); err != nil {
			c.log("the catalogue's copy could not be written: " + err.Error())
		}
		if _, _, has := c.copy.Found(imdb); !has {
			if err := c.copy.KeepFound(found, now); err != nil {
				c.log("the catalogue's copy could not be written: " + err.Error())
			}
		}
		return nil
	})
	if err == nil && imdb == "" {
		// Another's ask was waited for: what it learnt is in the copy, or
		// that there is none is remembered.
		if kept, _, has := c.copy.Known(listed.Source); has {
			return kept, nil
		}
		if c.isNone(none) {
			return "", domain.ErrNoSuchTitle
		}
		return "", domain.ErrCatalogueSilent
	}
	return imdb, err
}

// isNone says that the source was found to have nothing of a thing, within
// the day that is believed for.
func (c *Catalogue) isNone(what string) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	until, none := c.none[what]
	if none && !c.clock.Now().Before(until) {
		delete(c.none, what)
		none = false
	}
	return none
}

func (c *Catalogue) setNone(what string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.none[what] = c.clock.Now().Add(domain.CatalogueWordsFresh)
}

// Search is what the catalogue finds for what somebody typed, in a
// language, for a device: series and films. The words go to the source, with
// the owner's key, and to nobody else: the answer is held in memory for an
// hour, under what was typed, and neither is written to the copy, to the
// records or to the log.
func (c *Catalogue) Search(ctx context.Context, device domain.Device, typed, language string) (domain.CatalogueSearch, error) {
	guest, err := c.guests.held(device)
	if err != nil {
		return domain.CatalogueSearch{}, err
	}
	words, err := domain.ReadSearchWords(typed)
	if err != nil {
		return domain.CatalogueSearch{}, err
	}
	if language, err = domain.ReadAppLanguage(language); err != nil {
		return domain.CatalogueSearch{}, err
	}
	key, err := c.key()
	if err != nil {
		return domain.CatalogueSearch{}, err
	}
	held := domain.SearchHeldAs(words, language)
	if found, has := c.searched(held); has {
		return found, nil
	}
	var found domain.CatalogueSearch
	brought := false
	err = c.once(ctx, "search/"+held, func() error {
		if kept, has := c.searched(held); has {
			found, brought = kept, true
			return nil
		}
		kinds := []domain.TitleKind{domain.Series, domain.Movie}
		listed, failures := make([][]domain.CatalogueListed, len(kinds)), make([]error, len(kinds))
		var group sync.WaitGroup
		for i, kind := range kinds {
			group.Go(func() {
				failures[i] = c.ask(ctx, guest, func() (err error) {
					listed[i], err = c.source.Search(ctx, key, kind, words, language)
					return err
				})
			})
		}
		group.Wait()
		if err := errors.Join(failures...); err != nil {
			return firstOf(failures)
		}
		var err error
		if found.Series, err = c.known(ctx, guest, key, listed[0]); err != nil {
			return err
		}
		if found.Movies, err = c.known(ctx, guest, key, listed[1]); err != nil {
			return err
		}
		brought = true
		c.hold(held, found)
		return nil
	})
	if err == nil && !brought {
		// Another device typed the same a moment before, and was waited for.
		if kept, has := c.searched(held); has {
			return kept, nil
		}
		return domain.CatalogueSearch{}, domain.ErrCatalogueSilent
	}
	return found, err
}

func firstOf(failures []error) error {
	for _, failure := range failures {
		if failure != nil {
			return failure
		}
	}
	return nil
}

// searched is a search's answer that is held, within its hour.
func (c *Catalogue) searched(held string) (domain.CatalogueSearch, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	kept, has := c.searches[held]
	if has && c.clock.Now().Sub(kept.at) >= domain.CatalogueSearchHeld {
		delete(c.searches, held)
		has = false
	}
	return kept.found, has
}

// hold holds a search's answer: the ones held their hour go, and then the
// oldest, until there is room.
func (c *Catalogue) hold(held string, found domain.CatalogueSearch) {
	now := c.clock.Now()
	c.mu.Lock()
	defer c.mu.Unlock()
	c.forgetSearches(now)
	for len(c.searches) >= domain.CatalogueSearchesHeld {
		oldest, at := "", time.Time{}
		for name, kept := range c.searches {
			if oldest == "" || kept.at.Before(at) {
				oldest, at = name, kept.at
			}
		}
		delete(c.searches, oldest)
	}
	c.searches[held] = heldSearch{found: found, at: now}
}

// forgetSearches lets go of the searches held their hour. The caller holds
// the lock.
func (c *Catalogue) forgetSearches(now time.Time) {
	for name, kept := range c.searches {
		if now.Sub(kept.at) >= domain.CatalogueSearchHeld {
			delete(c.searches, name)
		}
	}
}
