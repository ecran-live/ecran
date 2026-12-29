package acts_test

import (
	"context"
	"errors"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// What is feared of the shelves and of a search: a device that is nobody's
// is answered; the devices make the server ask its source for what it has;
// a title is asked for its id of IMDb's again and again; a list with holes
// is kept as whole; a title with no id of IMDb's reaches a device; what
// somebody typed is written down, or held without end; a guest's device
// spends the owner's key without end.

const typed = "the living dead"

func (c *catalogueBench) shelf(device domain.Device, id string) ([]domain.ShelfTitle, error) {
	_, titles, err := c.catalogue.Shelf(context.Background(), device, id, "en")
	return titles, err
}

func (c *catalogueBench) search(device domain.Device, words string) (domain.CatalogueSearch, error) {
	return c.catalogue.Search(context.Background(), device, words, "en")
}

// askedFor are the asks of the source since a count, of one kind.
func (c *catalogueBench) askedFor(since int, kind string) (asks []string) {
	for _, ask := range c.source.Asked()[since:] {
		if strings.HasPrefix(ask, kind+" ") {
			asks = append(asks, ask)
		}
	}
	return asks
}

func TestThePagesShelvesAreTheServersToNameAndAskNobody(t *testing.T) {
	c := withACatalogue(t, true, true)
	for _, page := range domain.CataloguePages() {
		shelves, err := c.catalogue.Shelves(c.home, page)
		if err != nil || len(shelves) == 0 {
			t.Fatalf("%s: %v", page, err)
		}
	}
	if _, err := c.catalogue.Shelves(c.home, "search"); !errors.Is(err, domain.ErrNoSuchShelf) {
		t.Fatalf("a page that is none: %v", err)
	}
	if c.asks() != 0 {
		t.Fatalf("the source was asked which shelves there are: %v", c.source.Asked())
	}
	// A server with no key, or switched off, has no shelves and no search.
	for name, none := range map[string]*catalogueBench{"no key": withACatalogue(t, true, false), "switched off": withACatalogue(t, false, true)} {
		if _, err := none.catalogue.Shelves(none.home, domain.PageHome); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s, the shelves: %v", name, err)
		}
		if _, err := none.shelf(none.home, "movies-popular"); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s, a shelf: %v", name, err)
		}
		if _, err := none.search(none.home, typed); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s, a search: %v", name, err)
		}
		if none.asks() != 0 {
			t.Errorf("%s: the source was asked: %v", name, none.source.Asked())
		}
	}
}

func TestAShelfIsToldByIMDbsIdsAndFromTheCopy(t *testing.T) {
	c := withACatalogue(t, true, true)
	titles, err := c.shelf(c.home, "movies-popular")
	if err != nil {
		t.Fatal(err)
	}
	// The stand-in lists eight films and one title with no id of IMDb's:
	// that one is left out.
	if len(titles) != 8 {
		t.Fatalf("the shelf: %d titles: %+v", len(titles), titles)
	}
	for _, title := range titles {
		if _, err := domain.ReadTitle(string(title.Kind), title.IMDb); err != nil || title.Kind != domain.Movie || title.Name == "" || !title.Poster || !title.Wide {
			t.Errorf("a title of the shelf: %+v", title)
		}
		if strings.Contains(title.Name, "no id") {
			t.Errorf("a title with no id of IMDb's is on the shelf: %+v", title)
		}
	}
	if _, told := titles[len(titles)-1].Rated(); told {
		t.Fatal("a rating too few voted for is told")
	}
	if got := c.askedFor(0, "shelf"); !slices.Equal(got, []string{"shelf movies-popular en"}) {
		t.Fatalf("the list was asked for: %v", got)
	}
	if got := c.askedFor(0, "imdb"); len(got) != 9 {
		t.Fatalf("the ids were asked for: %v", got)
	}
	// Each id that was learnt is kept, and what the list said of the title
	// with it: a picture of it then asks for the picture alone.
	asked := c.asks()
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: titles[0].IMDb, Which: domain.PicturePoster}, ""); err != nil {
		t.Fatal(err)
	}
	if got := c.source.Asked()[asked:]; len(got) != 1 || !strings.HasPrefix(got[0], "picture ") {
		t.Fatalf("a poster of a title of a shelf asked for: %v", got)
	}
	// Asked again, and by another device, nobody is asked.
	asked = c.asks()
	for range 5 {
		if again, err := c.shelf(c.home, "movies-popular"); err != nil || len(again) != 8 || again[0] != titles[0] {
			t.Fatalf("the shelf again: %v", err)
		}
	}
	if c.asks() != asked {
		t.Fatalf("a shelf that is kept was asked for: %v", c.source.Asked()[asked:])
	}
	// Another shelf with the same films: its list is asked for, and of its
	// ids only the ones that were not learnt, the one that has none not
	// again.
	if _, err := c.shelf(c.home, "movies-top-rated"); err != nil {
		t.Fatal(err)
	}
	if got := c.askedFor(asked, "imdb"); len(got) > 4 || slices.Contains(got, "imdb standin/no-id-of-imdbs") {
		t.Fatalf("ids that were learnt were asked for again: %v", got)
	}
	// A shelf in another language is another.
	asked = c.asks()
	if _, _, err := c.catalogue.Shelf(context.Background(), c.home, "movies-popular", "ro"); err != nil {
		t.Fatal(err)
	}
	if got := c.source.Asked()[asked:]; !slices.Equal(got, []string{"shelf movies-popular ro"}) {
		t.Fatalf("the shelf in another language asked for: %v", got)
	}
	// What is no shelf, or no language, is asked of nobody.
	asked = c.asks()
	for _, id := range []string{"", "movies", "movies-popular/../series-popular", "movies-genre-western"} {
		if _, err := c.shelf(c.home, id); !errors.Is(err, domain.ErrNoSuchShelf) {
			t.Errorf("the shelf %q: %v", id, err)
		}
	}
	if _, _, err := c.catalogue.Shelf(context.Background(), c.home, "movies-popular", "en-US"); !errors.Is(err, domain.ErrNotALanguage) {
		t.Errorf("a language that is none: %v", err)
	}
	if c.asks() != asked {
		t.Fatalf("asked: %v", c.source.Asked()[asked:])
	}
}

func TestAShelfThatStoodADayIsToldAtOnceAndAskedAnew(t *testing.T) {
	c := withACatalogue(t, true, true)
	if _, err := c.shelf(c.home, "series-trending"); err != nil {
		t.Fatal(err)
	}
	asked := c.asks()
	c.clock.Advance(domain.CatalogueWordsFresh + time.Minute)
	hold := make(chan struct{})
	c.source.Hold = hold
	if again, err := c.shelf(c.home, "series-trending"); err != nil || len(again) == 0 {
		t.Fatalf("with the source holding: %v", err)
	}
	close(hold)
	for range 200 {
		if _, at, _ := c.copy.Shelf("series-trending", "en"); !at.Before(c.clock.Now()) {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	// The list is asked for anew, and no id again: the day's one title with
	// none is believed for a day, and is asked for once more.
	got := c.source.Asked()[asked:]
	if len(got) < 1 || got[0] != "shelf series-trending en" || len(c.askedFor(asked, "shelf")) != 1 {
		t.Fatalf("asked anew: %v", got)
	}
	for _, ask := range c.askedFor(asked, "imdb") {
		if ask != "imdb standin/no-id-of-imdbs" {
			t.Errorf("an id that was learnt was asked for anew: %s", ask)
		}
	}
}

func TestAListWithHolesIsNotKeptAsWhole(t *testing.T) {
	c := withACatalogue(t, true, true)
	// The source answers the list and then no more: no id is learnt.
	c.source.Behind = idsFail{c.source.Behind}
	if titles, err := c.shelf(c.home, "movies-popular"); !errors.Is(err, domain.ErrCatalogueSilent) || len(titles) != 0 {
		t.Fatalf("a shelf whose ids could not be asked for: %d titles, %v", len(titles), err)
	}
	if _, _, has := c.copy.Shelf("movies-popular", "en"); has {
		t.Fatal("a list with holes was kept")
	}
	// The source is left alone for its minute, and then the shelf is whole.
	asked := c.asks()
	if _, err := c.shelf(c.home, "movies-popular"); !errors.Is(err, domain.ErrCatalogueSilent) || c.asks() != asked {
		t.Fatalf("within the minute: %v, asked %v", err, c.source.Asked()[asked:])
	}
	c.source.Behind = c.source.Behind.(idsFail).CatalogueSource
	c.clock.Advance(domain.CatalogueAgain + time.Second)
	if titles, err := c.shelf(c.home, "movies-popular"); err != nil || len(titles) != 8 {
		t.Fatalf("a minute later: %d titles, %v", len(titles), err)
	}
}

// idsFail is a source that lists, and fails whoever asks for an id.
type idsFail struct{ domain.CatalogueSource }

func (idsFail) IMDb(context.Context, string, string) (string, error) {
	return "", domain.ErrCatalogueSilent
}

// notIDs is a source that says what is no id of IMDb's.
type notIDs struct{ domain.CatalogueSource }

func (notIDs) IMDb(context.Context, string, string) (string, error) {
	return "tt0063350/../../../records", nil
}

// noShelves is a source that has nothing to fill a shelf with.
type noShelves struct{ domain.CatalogueSource }

func (noShelves) Shelf(context.Context, string, domain.CatalogueShelf, string) ([]domain.CatalogueListed, error) {
	return nil, domain.ErrNoSuchShelf
}

func TestWhatTheSourceSaysIsAnIdIsHeldAsOne(t *testing.T) {
	c := withACatalogue(t, true, true)
	c.source.Behind = notIDs{c.source.Behind}
	titles, err := c.shelf(c.home, "movies-popular")
	if err != nil || len(titles) != 0 {
		t.Fatalf("a shelf of ids that are none: %+v, %v", titles, err)
	}
	if _, _, has := c.copy.Known("standin/tt0063350"); has {
		t.Fatal("what is no id was kept as one")
	}
	// The source answered: it is not left alone for it, and the owner is
	// told of no failure.
	if state, _ := c.catalogue.State(c.token); state.Why != nil {
		t.Fatalf("the state: %v", state.Why)
	}
}

func TestAShelfTheSourceHasNothingForIsNoneForADay(t *testing.T) {
	c := withACatalogue(t, true, true)
	behind := c.source.Behind
	c.source.Behind = noShelves{behind}
	for range 5 {
		if _, err := c.shelf(c.home, "movies-genre-horror"); !errors.Is(err, domain.ErrNoSuchShelf) {
			t.Fatalf("a shelf the source has nothing for: %v", err)
		}
	}
	if c.asks() != 1 {
		t.Fatalf("the source was asked %d times for a shelf it has not", c.asks())
	}
	// It answered: another shelf is asked for at once, and a day later this
	// one again.
	c.source.Behind = behind
	if _, err := c.shelf(c.home, "movies-popular"); err != nil {
		t.Fatalf("another shelf, meanwhile: %v", err)
	}
	c.clock.Advance(domain.CatalogueWordsFresh + time.Minute)
	if titles, err := c.shelf(c.home, "movies-genre-horror"); err != nil || len(titles) == 0 {
		t.Fatalf("a day later: %v", err)
	}
}

func TestASearchIsHeldAnHourInMemoryAndWrittenNowhere(t *testing.T) {
	c := withACatalogue(t, true, true)
	found, err := c.search(c.home, "  "+typed+" ")
	if err != nil {
		t.Fatal(err)
	}
	if len(found.Movies) != 1 || found.Movies[0].IMDb != "tt0063350" || found.Movies[0].Name != "Night of the Living Dead" || len(found.Series) != 0 {
		t.Fatalf("what was found: %+v", found)
	}
	if got := c.askedFor(0, "search"); !slices.Equal(got, []string{"search movie en " + typed, "search series en " + typed}) &&
		!slices.Equal(got, []string{"search series en " + typed, "search movie en " + typed}) {
		t.Fatalf("the source was asked: %v", got)
	}
	// The same letters again, in capitals too, ask nobody within the hour.
	asked := c.asks()
	for _, again := range []string{typed, strings.ToUpper(typed)} {
		if found, err := c.search(c.home, again); err != nil || len(found.Movies) != 1 {
			t.Fatalf("%q again: %v", again, err)
		}
	}
	if c.asks() != asked {
		t.Fatalf("a search that is held was asked for: %v", c.source.Asked()[asked:])
	}
	// Nothing of it is in the copy, and no line of the log has it.
	if size := c.copy.Size(); size.Shelves != 0 {
		t.Fatalf("a search was kept as a shelf: %+v", size)
	}
	c.logMu.Lock()
	for _, line := range c.log {
		if strings.Contains(strings.ToLower(line), "living") {
			t.Errorf("the log has what was typed: %s", line)
		}
	}
	c.logMu.Unlock()
	// After its hour the source is asked again.
	c.clock.Advance(domain.CatalogueSearchHeld + time.Second)
	if _, err := c.search(c.home, typed); err != nil {
		t.Fatal(err)
	}
	if got := c.askedFor(asked, "search"); len(got) != 2 {
		t.Fatalf("after its hour: %v", got)
	}
	// What is nothing a search is made of is sent to nobody.
	asked = c.asks()
	for _, words := range []string{"", "s", "two\nlines", strings.Repeat("s", domain.SearchWordsMost+1)} {
		if _, err := c.search(c.home, words); !errors.Is(err, domain.ErrNotSearchWords) {
			t.Errorf("%.12q: %v", words, err)
		}
	}
	if c.asks() != asked {
		t.Fatalf("asked: %v", c.source.Asked()[asked:])
	}
}

func TestNoMoreSearchesAreHeldThanMostAndNoneWithTheKeyGone(t *testing.T) {
	c := withACatalogue(t, true, true)
	first := "nosferatu"
	if _, err := c.search(c.home, first); err != nil {
		t.Fatal(err)
	}
	for i := range domain.CatalogueSearchesHeld {
		c.clock.Advance(time.Second)
		if _, err := c.search(c.home, "metropolis "+strings.Repeat("x", i%7)+string(rune('a'+i%26))+string(rune('a'+i/26))); err != nil {
			t.Fatal(err)
		}
	}
	// The oldest went for the newest: it is asked for again.
	asked := c.asks()
	if _, err := c.search(c.home, first); err != nil || len(c.askedFor(asked, "search")) != 2 {
		t.Fatalf("the oldest search after %d more: %v, asked %v", domain.CatalogueSearchesHeld, err, c.source.Asked()[asked:])
	}
	// What is held goes with the copy, and with the key.
	asked = c.asks()
	if err := c.catalogue.ThrowAway(c.token); err != nil {
		t.Fatal(err)
	}
	if _, err := c.search(c.home, first); err != nil || len(c.askedFor(asked, "search")) != 2 {
		t.Fatalf("a search held past the copy: %v", c.source.Asked()[asked:])
	}
	if err := c.catalogue.RemoveKey(c.token); err != nil {
		t.Fatal(err)
	}
	if _, err := c.search(c.home, first); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("a search without a key: %v", err)
	}
	// A key that is given again finds nothing held from before.
	if err := c.keys.KeepCatalogueKey(theKey, c.clock.Now()); err != nil {
		t.Fatal(err)
	}
	asked = c.asks()
	if _, err := c.search(c.home, first); err != nil || len(c.askedFor(asked, "search")) != 2 {
		t.Fatalf("a search held past the key: %v, asked %v", err, c.source.Asked()[asked:])
	}
}

func TestTheShelvesAndASearchAreAPairedDevicesAndAGuestsAreCounted(t *testing.T) {
	c := withACatalogue(t, true, true)
	gone := domain.Device{ID: "gone", Name: "Theirs", Platform: "tvos", Guest: "a-guest-who-was-taken-back"}
	if _, err := c.catalogue.Shelves(gone, domain.PageHome); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("the shelves, for a device that is nobody's: %v", err)
	}
	if _, err := c.shelf(gone, "movies-popular"); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("a shelf: %v", err)
	}
	if _, err := c.search(gone, typed); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("a search: %v", err)
	}
	if c.asks() != 0 {
		t.Fatalf("asked: %v", c.source.Asked())
	}
	_, theirs := c.letIn(t, c.token, acts.GuestGiven{Collection: true})
	if _, err := c.shelf(theirs, "movies-popular"); err != nil {
		t.Fatalf("a guest who is let in: %v", err)
	}
	// A guest who searches without end is told to wait, once what a guest
	// may have the source asked is spent.
	var refused error
	for i := 0; refused == nil && i < domain.GuestCatalogueAsks; i++ {
		_, refused = c.search(theirs, "nosferatu "+string(rune('a'+i%26))+string(rune('a'+i/26%26))+string(rune('a'+i/676)))
	}
	var tooMany *domain.TooMany
	if !errors.As(refused, &tooMany) {
		t.Fatalf("a guest who searches without end: %v", refused)
	}
	if c.asks() > domain.GuestCatalogueAsks+2 {
		t.Fatalf("a guest's devices had the source asked %d times", c.asks())
	}
	// A device of the home's is not counted.
	if _, err := c.search(c.home, "metropolis"); err != nil {
		t.Fatalf("a device of the home's, meanwhile: %v", err)
	}
	c.past()
	if _, err := c.search(theirs, typed); !errors.Is(err, domain.ErrGuestOver) {
		t.Fatalf("after their last day: %v", err)
	}
	if _, err := c.shelf(theirs, "movies-popular"); !errors.Is(err, domain.ErrGuestOver) {
		t.Fatalf("a shelf after their last day: %v", err)
	}
}
