package acts

import (
	"context"
	"errors"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Catalogue is what an app shows of a film or a series, asked of the source
// with the owner's key, kept, and told to the devices from what is kept:
// a title's words and its pictures here, the shelves an app browses and
// what a search finds in shelves.go.
//
// A server with no catalogue to ask (no key, or switched off) says of a
// title what its own folders hold of it (HeldBy), to a device that is
// answered from the collection, and asks nobody; of everything else it says
// that it has no catalogue.
//
// A device is answered from the copy wherever the copy has an answer, and
// the source is asked only for what is not there or has stood a day. Of two
// devices that ask for the same thing at once one asks the source and the
// other waits for it; a few asks are under way at once and no more; a source
// that failed is left alone for a minute, whoever asks. So what the devices
// do bounds what the source is asked, and a guest's devices are counted
// besides.
//
// The key is the owner's: typed on the password, kept in the records, handed
// to the source's adapter and to nothing else. No line of the log and no
// error has it.
type Catalogue struct {
	owner  *Owner
	guests *Guests
	keys   domain.CatalogueKeyRecords
	source domain.CatalogueSource
	copy   domain.CatalogueCopy
	clock  domain.Clock
	logf   func(string, ...any)
	// off: whoever started the server switched the catalogue off.
	off bool
	// own is the collection, whose files say what a title is where there is
	// no catalogue to ask; nil where the server was given none.
	own *Collection

	// room is the asks of the source that may be under way at once.
	room chan struct{}

	mu sync.Mutex
	// asked is when the source was last asked, heard when it last answered,
	// why what it last failed with; again is until when it is left alone
	// after a failure.
	asked, heard, again time.Time
	why                 error
	// flights are the asks under way, by what is asked for.
	flights map[string]chan struct{}
	// none is what the source has nothing of, and until when that is
	// believed: an id of IMDb's it knows no title by, a title of its own
	// that has no id of IMDb's ("known/…"), a shelf it has nothing to fill
	// with ("shelf/…").
	none map[string]time.Time
	// searches are the answers of the searches of the last hour, by the
	// language and what was typed: in memory, and written nowhere.
	searches map[string]heldSearch
	// spent is what each guest's devices caused the source to be asked.
	spent  map[string]*guestSpent
	logged string
}

// heldSearch is a search's answer, and when the source gave it.
type heldSearch struct {
	found domain.CatalogueSearch
	at    time.Time
}

type guestSpent struct {
	spent int
	at    time.Time
}

// NewCatalogue puts the acts together. on is whether whoever started the
// server left the catalogue on.
func NewCatalogue(on bool, owner *Owner, guests *Guests, keys domain.CatalogueKeyRecords, source domain.CatalogueSource, copy domain.CatalogueCopy,
	clock domain.Clock, logf func(string, ...any)) *Catalogue {
	return &Catalogue{owner: owner, guests: guests, keys: keys, source: source, copy: copy, clock: clock, logf: logf, off: !on,
		room: make(chan struct{}, domain.CatalogueAtOnce), flights: map[string]chan struct{}{}, none: map[string]time.Time{}, searches: map[string]heldSearch{}, spent: map[string]*guestSpent{}}
}

// HeldBy names the collection: what its files say of a title is what a
// server with no catalogue to ask says of it. It is said once, as the
// server is put together.
func (c *Catalogue) HeldBy(collection *Collection) { c.own = collection }

// held is a title where there is no catalogue to ask: what the server's own
// folders hold of it, for a device that is answered from the collection. Of
// a title they hold nothing of, and to a guest who is not answered from the
// collection, there is no catalogue, as before.
func (c *Catalogue) held(guest *domain.Guest, title domain.Title) (domain.CatalogueTitle, error) {
	if sees(guest, domain.CollectionName) {
		if said, has := c.own.Held(title); has {
			return said, nil
		}
	}
	return domain.CatalogueTitle{}, domain.ErrNoCatalogue
}

// key is the key the source is asked with, or that there is no catalogue.
func (c *Catalogue) key() (string, error) {
	if c.off {
		return "", domain.ErrNoCatalogue
	}
	key, _, has := c.keys.CatalogueKey()
	if !has {
		return "", domain.ErrNoCatalogue
	}
	return key, nil
}

// NeedsAKey says that the catalogue is on and has no key: a thing that asks
// for its owner.
func (c *Catalogue) NeedsAKey() bool {
	if c.off {
		return false
	}
	_, _, has := c.keys.CatalogueKey()
	return !has
}

// state is the catalogue as it stands, for whoever may be told.
func (c *Catalogue) state() domain.Catalogue {
	_, since, has := c.keys.CatalogueKey()
	c.mu.Lock()
	defer c.mu.Unlock()
	return domain.Catalogue{Source: c.source.Name(), Off: c.off, HasKey: has, Since: since, Asked: c.asked, Heard: c.heard, Why: c.why, Kept: c.copy.Size()}
}

// State is the catalogue, for the owner.
func (c *Catalogue) State(token string) (domain.Catalogue, error) {
	if err := c.owner.SignedIn(token); err != nil {
		return domain.Catalogue{}, err
	}
	return c.state(), nil
}

// KeepKey takes the key the owner pasted, on the password given with it:
// with a key the server asks a second host on the internet by itself. The
// source is asked whether it takes the key before it is kept; a key the
// source refuses is not kept, and one it could not be asked about is.
func (c *Catalogue) KeepKey(ctx context.Context, token, password string, from domain.From, given string) error {
	if err := c.owner.Confirm(token, password, from); err != nil {
		return err
	}
	if c.off {
		return domain.ErrCatalogueOff
	}
	key, err := domain.ReadCatalogueKey(given)
	if err != nil {
		return err
	}
	now := c.clock.Now()
	answered := c.source.Answers(ctx, key)
	if errors.Is(answered, domain.ErrCatalogueKeyRefused) {
		return answered
	}
	if err := c.keys.KeepCatalogueKey(key, now); err != nil {
		return err
	}
	c.mu.Lock()
	c.asked, c.why, c.again = now, answered, time.Time{}
	if answered == nil {
		c.heard = now
	}
	// A title the source knew none of under another key is asked again.
	clear(c.none)
	c.mu.Unlock()
	c.log("")
	return nil
}

// RemoveKey takes the key out, and throws away the copy with it: what was
// fetched under a key is not kept past it. It narrows, and takes a sign-in.
func (c *Catalogue) RemoveKey(token string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	if err := c.keys.RemoveCatalogueKey(); err != nil {
		return err
	}
	c.mu.Lock()
	c.asked, c.heard, c.again, c.why = time.Time{}, time.Time{}, time.Time{}, nil
	clear(c.none)
	clear(c.searches)
	c.mu.Unlock()
	return c.copy.Empty()
}

// ThrowAway throws the copy away, and what is held of the searches with it.
// The source is asked again for whatever a device shows next.
func (c *Catalogue) ThrowAway(token string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	c.mu.Lock()
	clear(c.searches)
	c.mu.Unlock()
	return c.copy.Empty()
}

// Tick takes out of the copy what has been kept its time, and what is over
// its most, and lets go of the searches held their hour. It is called by the
// server's own clock.
func (c *Catalogue) Tick() {
	c.mu.Lock()
	c.forgetSearches(c.clock.Now())
	c.mu.Unlock()
	if err := c.copy.Sweep(c.clock.Now().Add(-domain.CatalogueKept), domain.CatalogueMost); err != nil && c.logf != nil {
		c.logf("the catalogue's copy could not be swept: %v", err)
	}
}

// Title is everything the catalogue says of a title, in a language, for a
// device: from the copy where it has stood less than a day; from the copy at
// once, and asked anew behind the answer, where it has stood longer; from
// the source where the copy has none. Where there is no catalogue to ask, it
// is what the server's own folders hold of the title.
func (c *Catalogue) Title(ctx context.Context, device domain.Device, kind, imdb, language string) (domain.CatalogueTitle, error) {
	guest, err := c.guests.held(device)
	if err != nil {
		return domain.CatalogueTitle{}, err
	}
	title, err := domain.ReadTitle(kind, imdb)
	if err != nil {
		return domain.CatalogueTitle{}, err
	}
	if language, err = domain.ReadAppLanguage(language); err != nil {
		return domain.CatalogueTitle{}, err
	}
	key, err := c.key()
	if errors.Is(err, domain.ErrNoCatalogue) {
		// Nobody is asked: the server's own files say what they hold.
		return c.held(guest, title)
	}
	if err != nil {
		return domain.CatalogueTitle{}, err
	}
	return c.titleOf(ctx, guest, key, title, language)
}

// titleOf is a title's words, for a device of a guest's or of the home's:
// from the copy at once, asked anew behind the answer where they have stood
// a day, and from the source where the copy has none.
func (c *Catalogue) titleOf(ctx context.Context, guest *domain.Guest, key string, title domain.Title, language string) (domain.CatalogueTitle, error) {
	if kept, at, has := c.copy.Title(title, language); has {
		if c.clock.Now().Sub(at) >= domain.CatalogueWordsFresh {
			// The answer does not wait: the next one has the new words.
			go func() {
				ctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), domain.CatalogueWait)
				defer cancel()
				c.fetchTitle(ctx, guest, key, title, language, true)
			}()
		}
		return kept, nil
	}
	return c.fetchTitle(ctx, guest, key, title, language, false)
}

// titlesOf is what the catalogue says of some titles, each as a title's
// page is answered: from the copy, and from the source for what the copy
// has not, a few at once. A title it says nothing of, or could not be asked
// of, is not among them. A guest's device that made the source be asked
// more than a guest may is told to wait, and nothing else.
func (c *Catalogue) titlesOf(ctx context.Context, guest *domain.Guest, key string, titles []domain.Title, language string) (map[domain.Title]domain.CatalogueTitle, error) {
	var (
		mu      sync.Mutex
		wait    sync.WaitGroup
		said    = map[domain.Title]domain.CatalogueTitle{}
		tooMany error
		atOnce  = make(chan struct{}, 2*domain.CatalogueAtOnce)
	)
	for _, title := range titles {
		wait.Go(func() {
			atOnce <- struct{}{}
			defer func() { <-atOnce }()
			of, err := c.titleOf(ctx, guest, key, title, language)
			mu.Lock()
			defer mu.Unlock()
			var busy *domain.TooMany
			switch {
			case err == nil:
				said[title] = of
			case errors.As(err, &busy) && tooMany == nil:
				tooMany = err
			}
		})
	}
	wait.Wait()
	if tooMany != nil {
		return nil, tooMany
	}
	return said, nil
}

// fetchTitle asks the source for a title's words and keeps them. anew: what
// the copy has is old, and is asked for again.
func (c *Catalogue) fetchTitle(ctx context.Context, guest *domain.Guest, key string, title domain.Title, language string, anew bool) (domain.CatalogueTitle, error) {
	var said domain.CatalogueTitle
	err := c.once(ctx, "title/"+title.IMDb+"/"+string(title.Kind)+"/"+language, func() error {
		if kept, at, has := c.copy.Title(title, language); has && (!anew || c.clock.Now().Sub(at) < domain.CatalogueWordsFresh) {
			said = kept
			return nil
		}
		found, err := c.found(ctx, guest, key, title.IMDb, anew)
		if err != nil {
			return err
		}
		if found.Kind != title.Kind {
			return domain.ErrNoSuchTitle
		}
		err = c.ask(ctx, guest, func() error {
			said, err = c.source.Title(ctx, key, found, language)
			return err
		})
		if err != nil {
			return err
		}
		if err := c.copy.KeepTitle(said, language, c.clock.Now()); err != nil {
			c.log("the catalogue's copy could not be written: " + err.Error())
		}
		return nil
	})
	if err == nil && said.Source == "" {
		// Another device's ask brought it: it is in the copy now.
		if kept, _, has := c.copy.Title(title, language); has {
			return kept, nil
		}
		return domain.CatalogueTitle{}, domain.ErrCatalogueSilent
	}
	return said, err
}

// found is what a title is to the source, from the copy or from the source.
func (c *Catalogue) found(ctx context.Context, guest *domain.Guest, key, imdb string, anew bool) (domain.CatalogueFound, error) {
	if !anew {
		if kept, _, has := c.copy.Found(imdb); has {
			return kept, nil
		}
	}
	c.mu.Lock()
	until, none := c.none[imdb]
	if none && !c.clock.Now().Before(until) {
		delete(c.none, imdb)
		none = false
	}
	c.mu.Unlock()
	if none {
		return domain.CatalogueFound{}, domain.ErrNoSuchTitle
	}
	var found domain.CatalogueFound
	err := c.ask(ctx, guest, func() (err error) {
		found, err = c.source.Found(ctx, key, imdb)
		return err
	})
	if errors.Is(err, domain.ErrNoSuchTitle) {
		c.mu.Lock()
		c.none[imdb] = c.clock.Now().Add(domain.CatalogueWordsFresh)
		c.mu.Unlock()
	}
	if err != nil {
		return domain.CatalogueFound{}, err
	}
	if err := c.copy.KeepFound(found, c.clock.Now()); err != nil {
		c.log("the catalogue's copy could not be written: " + err.Error())
	}
	return found, nil
}

// Picture is a picture of a title's, or of an episode's, for a device: its
// bytes and what they are. language is the one a title's name as artwork is
// looked for in.
func (c *Catalogue) Picture(ctx context.Context, device domain.Device, asked domain.PictureAsked, language string) ([]byte, string, error) {
	guest, err := c.guests.held(device)
	if err != nil {
		return nil, "", err
	}
	if language, err = domain.ReadAppLanguage(language); err != nil {
		return nil, "", err
	}
	key, err := c.key()
	if err != nil {
		return nil, "", err
	}
	name := asked.Name()
	if asked.Which == domain.PictureLogo {
		// A name drawn as artwork is in a language.
		name += "." + language
	}
	var picture []byte
	err = c.once(ctx, "picture/"+name, func() error {
		if kept, has := c.copy.Picture(name); has {
			picture = kept
			return nil
		}
		reference, err := c.reference(ctx, guest, key, asked, language)
		if err != nil {
			return err
		}
		err = c.ask(ctx, guest, func() error {
			picture, err = c.source.Picture(ctx, reference)
			return err
		})
		if err != nil {
			return err
		}
		// What the source handed over is held again here: a picture is one
		// of three kinds, by its own bytes.
		if _, is := domain.PictureType(picture); !is {
			picture = nil
			return domain.ErrNoSuchPicture
		}
		if err := c.copy.KeepPicture(name, picture, c.clock.Now()); err != nil {
			c.log("the catalogue's copy could not be written: " + err.Error())
		} else if c.copy.Size().Bytes > domain.CatalogueMost {
			c.Tick()
		}
		return nil
	})
	if err == nil && picture == nil {
		// Another device's ask was waited for: what it brought is in the
		// copy, and where it brought nothing the source is asked later.
		var has bool
		if picture, has = c.copy.Picture(name); !has {
			return nil, "", domain.ErrCatalogueSilent
		}
	}
	kind, is := domain.PictureType(picture)
	if err == nil && !is {
		err = domain.ErrNoSuchPicture
	}
	if err != nil {
		return nil, "", err
	}
	return picture, kind, nil
}

// reference is the source's word for the picture a device asked for.
func (c *Catalogue) reference(ctx context.Context, guest *domain.Guest, key string, asked domain.PictureAsked, language string) (string, error) {
	found, err := c.found(ctx, guest, key, asked.IMDb, false)
	if err != nil {
		return "", err
	}
	reference := ""
	switch asked.Which {
	case domain.PicturePoster:
		reference = found.Poster
	case domain.PictureWide:
		reference = found.Wide
	default:
		// A title's name as artwork, and an episode's picture, are named in
		// the title's words.
		title, _, has := c.copy.Title(found.Title, language)
		if !has {
			if title, err = c.fetchTitle(ctx, guest, key, found.Title, language, false); err != nil {
				return "", err
			}
		}
		if asked.Which == domain.PictureLogo {
			reference = title.Logo
		} else if episode, has := title.Episode(asked.Season, asked.Episode); has {
			reference = episode.Still
		}
	}
	if reference == "" {
		return "", domain.ErrNoSuchPicture
	}
	return reference, nil
}

// once runs an ask of one thing once at a time: whoever comes while it is
// under way waits for it, and then finds its answer in the copy.
func (c *Catalogue) once(ctx context.Context, what string, ask func() error) error {
	c.mu.Lock()
	if under, is := c.flights[what]; is {
		c.mu.Unlock()
		select {
		case <-under:
			return nil
		case <-ctx.Done():
			return domain.ErrCatalogueSilent
		}
	}
	done := make(chan struct{})
	c.flights[what] = done
	c.mu.Unlock()
	defer func() {
		c.mu.Lock()
		delete(c.flights, what)
		c.mu.Unlock()
		close(done)
	}()
	return ask()
}

// ask is one ask of the source: counted for a guest, waited for while as
// many as may be are under way, not made while the source is left alone, and
// what it came to noted for the owner's page.
func (c *Catalogue) ask(ctx context.Context, guest *domain.Guest, ask func() error) error {
	now := c.clock.Now()
	c.mu.Lock()
	if now.Before(c.again) {
		why := c.why
		c.mu.Unlock()
		if why == nil || errors.Is(why, domain.ErrCatalogueKeyRefused) {
			why = domain.ErrCatalogueSilent
		}
		return why
	}
	if guest != nil {
		spent := c.spent[guest.ID]
		if spent == nil {
			spent = &guestSpent{at: now}
			c.spent[guest.ID] = spent
		}
		back := int(now.Sub(spent.at) / domain.GuestCatalogueEvery)
		spent.at = spent.at.Add(time.Duration(back) * domain.GuestCatalogueEvery)
		if spent.spent = max(0, spent.spent-back); spent.spent == 0 {
			spent.at = now
		}
		if spent.spent >= domain.GuestCatalogueAsks {
			wait := spent.at.Add(domain.GuestCatalogueEvery).Sub(now)
			c.mu.Unlock()
			return &domain.TooMany{Wait: wait}
		}
		spent.spent++
	}
	c.mu.Unlock()
	select {
	case c.room <- struct{}{}:
		defer func() { <-c.room }()
	case <-ctx.Done():
		return domain.ErrCatalogueSilent
	}
	err := ask()
	if ctx.Err() != nil {
		// The device went, or the server ends: nothing was learnt of the
		// source.
		return domain.ErrCatalogueSilent
	}
	now = c.clock.Now()
	c.mu.Lock()
	c.asked = now
	line := ""
	switch {
	case err == nil, errors.Is(err, domain.ErrNoSuchTitle), errors.Is(err, domain.ErrNoSuchPicture), errors.Is(err, domain.ErrNoSuchShelf):
		// The source answered, also where it has nothing.
		c.heard, c.why, c.again = now, nil, time.Time{}
	default:
		c.why, c.again = err, now.Add(domain.CatalogueAgain)
		line = "the catalogue's source was asked and it failed: " + err.Error()
	}
	c.mu.Unlock()
	c.log(line)
	if err != nil && !errors.Is(err, domain.ErrNoSuchTitle) && !errors.Is(err, domain.ErrNoSuchPicture) && !errors.Is(err, domain.ErrNoSuchShelf) {
		// A device is told that the catalogue cannot be asked now, and not
		// why: that is the owner's.
		return domain.ErrCatalogueSilent
	}
	return err
}

// log writes a line once: the same line again is not written until another
// was, so a source that fails for an hour is one line.
func (c *Catalogue) log(line string) {
	c.mu.Lock()
	again := line == c.logged
	c.logged = line
	c.mu.Unlock()
	if !again && line != "" && c.logf != nil {
		c.logf("%s", line)
	}
}
