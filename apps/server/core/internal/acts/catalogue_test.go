package acts_test

import (
	"context"
	"errors"
	"fmt"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/standin"
)

// What is feared of the catalogue: somebody who is not the owner points the
// server's asks at an account of their own; the key is read off a page or a
// log; a device that is nobody's, or a guest's who is let in no longer, is
// answered; a guest's device spends the owner's key without end; the devices
// make the server ask its source for what it has, or while the source
// fails; what the source said is kept past its time, or past its key; bytes
// that are no picture are handed to a device as one.

const theKey = "a-made-up-catalogue-key-0123456789"

type catalogueBench struct {
	*bench
	token     string
	catalogue *acts.Catalogue
	source    *doubles.Source
	keys      *doubles.CatalogueKeys
	copy      *doubles.Copy
	home      domain.Device
	logMu     sync.Mutex
	log       []string
}

func (c *catalogueBench) logged(format string, args ...any) {
	c.logMu.Lock()
	defer c.logMu.Unlock()
	c.log = append(c.log, format, strings.Join(func() (said []string) {
		for _, arg := range args {
			if text, is := arg.(string); is {
				said = append(said, text)
			}
		}
		return said
	}(), " "))
}

// withACatalogue is a server with a catalogue that is on, a source that
// asks nobody, and a device of the home's. keyed: its owner gave it a key.
func withACatalogue(t *testing.T, on, keyed bool) *catalogueBench {
	t.Helper()
	b, token := owned(t)
	c := &catalogueBench{bench: b, token: token, source: &doubles.Source{Behind: standin.Catalogue{}}, keys: &doubles.CatalogueKeys{}, copy: doubles.NewCopy()}
	c.catalogue = acts.NewCatalogue(on, b.owner, b.guests, c.keys, c.source, c.copy, b.clock, c.logged)
	c.home = b.deviceOf(t, "", "the-homes")
	if keyed {
		if err := c.keys.KeepCatalogueKey(theKey, b.clock.Now()); err != nil {
			t.Fatal(err)
		}
	}
	return c
}

func (c *catalogueBench) title(device domain.Device, imdb string) (domain.CatalogueTitle, error) {
	return c.catalogue.Title(context.Background(), device, "movie", imdb, "en")
}

// asks are how many times the source was asked for words or pictures.
func (c *catalogueBench) asks() int { return len(c.source.Asked()) }

func TestTheKeyIsKeptOnThePasswordAlone(t *testing.T) {
	c := withACatalogue(t, true, false)
	ctx := context.Background()
	for name, try := range map[string]error{
		"no sign-in":       c.catalogue.KeepKey(ctx, "nobody", password, home, theKey),
		"a wrong password": c.catalogue.KeepKey(ctx, c.token, "not the password at all", home, theKey),
	} {
		if try == nil {
			t.Errorf("%s: the key was kept", name)
		}
	}
	if _, _, has := c.keys.CatalogueKey(); has || c.asks() != 0 {
		t.Fatalf("a key is kept, or the source was asked (%d), before the password was given", c.asks())
	}
	// A wrong password is waited after, as everywhere.
	c.clock.Advance(time.Minute)
	if err := c.catalogue.KeepKey(ctx, c.token, password, home, "  "+theKey+"\n"); err != nil {
		t.Fatal(err)
	}
	if key, _, has := c.keys.CatalogueKey(); !has || key != theKey {
		t.Fatalf("kept %q, %v", key, has)
	}
}

func TestAKeyTheSourceRefusesIsNotKept(t *testing.T) {
	c := withACatalogue(t, true, false)
	if err := c.catalogue.KeepKey(context.Background(), c.token, password, home, standin.CatalogueKeyRefused); !errors.Is(err, domain.ErrCatalogueKeyRefused) {
		t.Fatalf("a refused key: %v", err)
	}
	if _, _, has := c.keys.CatalogueKey(); has {
		t.Fatal("a key the source refused is kept")
	}
	// A source that cannot be asked now says nothing of the key: it is kept.
	c.source.Failing(domain.ErrCatalogueSilent)
	if err := c.catalogue.KeepKey(context.Background(), c.token, password, home, theKey); err != nil {
		t.Fatal(err)
	}
	if state, _ := c.catalogue.State(c.token); !state.HasKey || state.Why == nil {
		t.Fatalf("the state after a silent source: %+v", state)
	}
}

func TestWhatIsNoKeyIsNotSentAnywhere(t *testing.T) {
	c := withACatalogue(t, true, false)
	for _, given := range []string{"", "short", "a key with a space in it 0123456789", "a-key\r\nX-Another: header-0123456789", strings.Repeat("k", domain.CatalogueKeyMost+1), "a-key-with-ă-0123456789"} {
		if err := c.catalogue.KeepKey(context.Background(), c.token, password, home, given); !errors.Is(err, domain.ErrNotACatalogueKey) {
			t.Errorf("%q: %v", given, err)
		}
	}
	if c.asks() != 0 {
		t.Fatalf("the source was asked with what is no key: %v", c.source.AskedWith())
	}
}

func TestACatalogueSwitchedOffAsksNobody(t *testing.T) {
	c := withACatalogue(t, false, true)
	if _, err := c.title(c.home, theFilm); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("a title: %v", err)
	}
	if err := c.catalogue.KeepKey(context.Background(), c.token, password, home, theKey); !errors.Is(err, domain.ErrCatalogueOff) {
		t.Fatalf("a key given: %v", err)
	}
	if c.asks() != 0 || c.catalogue.NeedsAKey() {
		t.Fatalf("asked %d times, needs a key: %v", c.asks(), c.catalogue.NeedsAKey())
	}
}

func TestWithoutAKeyNobodyIsAsked(t *testing.T) {
	c := withACatalogue(t, true, false)
	if _, err := c.title(c.home, theFilm); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("a title: %v", err)
	}
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: theFilm, Which: domain.PicturePoster}, ""); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("a picture: %v", err)
	}
	if c.asks() != 0 || !c.catalogue.NeedsAKey() {
		t.Fatalf("asked %d times, needs a key: %v", c.asks(), c.catalogue.NeedsAKey())
	}
}

func TestADeviceIsAnsweredFromTheCopy(t *testing.T) {
	c := withACatalogue(t, true, true)
	first, err := c.title(c.home, theFilm)
	if err != nil || first.Name != "Night of the Living Dead" {
		t.Fatalf("the first ask: %+v, %v", first.CatalogueFound, err)
	}
	asked := c.asks()
	for range 5 {
		if again, err := c.title(c.home, theFilm); err != nil || again.Name != first.Name {
			t.Fatalf("asked again: %v", err)
		}
	}
	if c.asks() != asked {
		t.Fatalf("the source was asked for what is kept: %v", c.source.Asked())
	}
	// The key went to the source with every ask of words, and with nothing
	// else.
	for _, key := range c.source.AskedWith() {
		if key != theKey {
			t.Fatalf("asked with %q", key)
		}
	}
}

func TestWordsThatStoodADayAreToldAtOnceAndAskedAnew(t *testing.T) {
	c := withACatalogue(t, true, true)
	if _, err := c.title(c.home, theFilm); err != nil {
		t.Fatal(err)
	}
	asked := c.asks()
	c.clock.Advance(domain.CatalogueWordsFresh + time.Minute)
	// The source holds its answer: the device is answered all the same.
	hold := make(chan struct{})
	c.source.Hold = hold
	if again, err := c.title(c.home, theFilm); err != nil || again.Name == "" {
		t.Fatalf("with the source holding: %v", err)
	}
	close(hold)
	for range 200 {
		if c.asks() >= asked+2 {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	if got := c.source.Asked()[asked:]; !slices.Equal(got, []string{"found " + theFilm, "title " + theFilm + " en"}) {
		t.Fatalf("asked anew: %v", got)
	}
}

func TestASourceThatFailsIsLeftAloneForAMinute(t *testing.T) {
	c := withACatalogue(t, true, true)
	c.source.Failing(domain.ErrCatalogueKeyRefused)
	for range 20 {
		// A device is told that the catalogue cannot be asked, and not why.
		if _, err := c.title(c.home, theFilm); !errors.Is(err, domain.ErrCatalogueSilent) || errors.Is(err, domain.ErrCatalogueKeyRefused) {
			t.Fatalf("a failing source: %v", err)
		}
	}
	if c.asks() != 1 {
		t.Fatalf("a source that failed was asked %d times in one minute", c.asks())
	}
	if state, _ := c.catalogue.State(c.token); !errors.Is(state.Why, domain.ErrCatalogueKeyRefused) {
		t.Fatalf("the owner is told why: %v", state.Why)
	}
	c.clock.Advance(domain.CatalogueAgain + time.Second)
	c.source.Failing(nil)
	if _, err := c.title(c.home, theFilm); err != nil {
		t.Fatalf("a minute later: %v", err)
	}
	if state, _ := c.catalogue.State(c.token); state.Why != nil || state.Heard.IsZero() {
		t.Fatalf("the state after it answered: %+v", state)
	}
}

func TestADeviceThatIsNobodysIsNotAnswered(t *testing.T) {
	c := withACatalogue(t, true, true)
	gone := domain.Device{ID: "gone", Name: "Theirs", Platform: "tvos", Guest: "a-guest-who-was-taken-back"}
	if _, err := c.title(gone, theFilm); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("a device of a guest who is gone: %v", err)
	}
	_, theirs := c.letIn(t, c.token, acts.GuestGiven{Collection: true})
	if _, err := c.title(theirs, theFilm); err != nil {
		t.Fatalf("a guest who is let in: %v", err)
	}
	c.past()
	if _, err := c.title(theirs, theFilm); !errors.Is(err, domain.ErrGuestOver) {
		t.Fatalf("after their last day: %v", err)
	}
	if _, _, err := c.catalogue.Picture(context.Background(), theirs, domain.PictureAsked{IMDb: theFilm, Which: domain.PicturePoster}, ""); !errors.Is(err, domain.ErrGuestOver) {
		t.Fatalf("a picture after their last day: %v", err)
	}
}

func TestAGuestsAsksOfTheSourceAreCounted(t *testing.T) {
	c := withACatalogue(t, true, true)
	_, theirs := c.letIn(t, c.token, acts.GuestGiven{Collection: true})
	var refused error
	asked := 0
	for i := 0; refused == nil && i < domain.GuestCatalogueAsks+10; i++ {
		// A title each time, so that each is asked of the source.
		_, refused = c.title(theirs, fmt.Sprintf("tt%06d1", i))
		asked++
	}
	var tooMany *domain.TooMany
	if !errors.As(refused, &tooMany) || tooMany.Wait <= 0 {
		t.Fatalf("after %d titles: %v", asked, refused)
	}
	if c.asks() > domain.GuestCatalogueAsks {
		t.Fatalf("a guest's devices had the source asked %d times", c.asks())
	}
	// What is kept is still told, and the home's devices are not counted.
	if _, err := c.title(theirs, "tt0000001"); err != nil {
		t.Fatalf("a title that is kept: %v", err)
	}
	if _, err := c.title(c.home, "tt7777777"); err != nil {
		t.Fatalf("a device of the home's, meanwhile: %v", err)
	}
	// And it is given back with time.
	c.clock.Advance(domain.GuestCatalogueEvery * 3)
	if _, err := c.title(theirs, "tt8888888"); err != nil {
		t.Fatalf("a while later: %v", err)
	}
}

func TestAPictureIsOneOfThreeKindsOrNone(t *testing.T) {
	c := withACatalogue(t, true, true)
	poster := domain.PictureAsked{IMDb: theFilm, Which: domain.PicturePoster}
	picture, kind, err := c.catalogue.Picture(context.Background(), c.home, poster, "")
	if err != nil || kind != "image/png" || len(picture) == 0 {
		t.Fatalf("a poster: %q, %v", kind, err)
	}
	asked := c.asks()
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, poster, ""); err != nil || c.asks() != asked {
		t.Fatalf("a poster that is kept: %v, asked %d more", err, c.asks()-asked)
	}
	// A source that hands over what is no picture: nothing is kept of it and
	// nothing handed on.
	c.source.Behind = notPictures{c.source.Behind}
	wide := domain.PictureAsked{IMDb: theFilm, Which: domain.PictureWide}
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, wide, ""); !errors.Is(err, domain.ErrNoSuchPicture) {
		t.Fatalf("a drawing with a script in it: %v", err)
	}
	if _, has := c.copy.Picture(wide.Name()); has {
		t.Fatal("what is no picture was kept as one")
	}
}

// notPictures is a source whose pictures are drawings that could carry a
// script.
type notPictures struct{ domain.CatalogueSource }

func (notPictures) Picture(context.Context, string) ([]byte, error) {
	return []byte(`<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>`), nil
}

func TestAnEpisodesPictureAndATitlesNameAsArtworkAreFoundInItsWords(t *testing.T) {
	c := withACatalogue(t, true, true)
	const theSeries = "tt0046642"
	if _, kind, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: theSeries, Season: 1, Episode: 2}, "ro"); err != nil || kind != "image/png" {
		t.Fatalf("an episode's picture: %v", err)
	}
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: theSeries, Season: 9, Episode: 9}, "ro"); !errors.Is(err, domain.ErrNoSuchPicture) {
		t.Fatalf("an episode there is none of: %v", err)
	}
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: theSeries, Which: domain.PictureLogo}, "ro"); err != nil {
		t.Fatalf("its name as artwork: %v", err)
	}
	// The series' words were asked for once, for all three.
	words := 0
	for _, ask := range c.source.Asked() {
		if strings.HasPrefix(ask, "title ") {
			words++
		}
	}
	if words != 1 {
		t.Fatalf("the series' words were asked for %d times: %v", words, c.source.Asked())
	}
}

func TestTakingTheKeyOutThrowsTheCopyAway(t *testing.T) {
	c := withACatalogue(t, true, true)
	if _, err := c.title(c.home, theFilm); err != nil {
		t.Fatal(err)
	}
	if _, _, err := c.catalogue.Picture(context.Background(), c.home, domain.PictureAsked{IMDb: theFilm, Which: domain.PicturePoster}, ""); err != nil {
		t.Fatal(err)
	}
	if err := c.catalogue.RemoveKey("nobody"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("taken out by nobody: %v", err)
	}
	if size := c.copy.Size(); size.Titles != 1 || size.Pictures != 1 {
		t.Fatalf("kept before: %+v", size)
	}
	if err := c.catalogue.RemoveKey(c.token); err != nil {
		t.Fatal(err)
	}
	if size := c.copy.Size(); size != (domain.CatalogueSize{}) {
		t.Fatalf("kept after the key went: %+v", size)
	}
	if _, err := c.title(c.home, theFilm); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("a title, with no key: %v", err)
	}
}

func TestWhatWasKeptItsTimeGoes(t *testing.T) {
	c := withACatalogue(t, true, true)
	if _, err := c.title(c.home, theFilm); err != nil {
		t.Fatal(err)
	}
	c.clock.Advance(domain.CatalogueKept - time.Hour)
	c.catalogue.Tick()
	if c.copy.Size().Titles != 1 {
		t.Fatal("it went before its time")
	}
	c.clock.Advance(2 * time.Hour)
	c.catalogue.Tick()
	if size := c.copy.Size(); size != (domain.CatalogueSize{}) {
		t.Fatalf("kept past its time: %+v", size)
	}
}

func TestTheKeyIsInNoLineOfTheLogAndNoError(t *testing.T) {
	c := withACatalogue(t, true, false)
	ctx := context.Background()
	c.source.Failing(domain.ErrCatalogueSilent)
	said := []error{c.catalogue.KeepKey(ctx, c.token, password, home, theKey)}
	_, err := c.title(c.home, theFilm)
	said = append(said, err)
	c.clock.Advance(2 * domain.CatalogueAgain)
	c.source.Failing(domain.ErrCatalogueKeyRefused)
	_, err = c.title(c.home, anotherFilm)
	said = append(said, err, c.catalogue.KeepKey(ctx, c.token, password, home, standin.CatalogueKeyRefused))
	for _, err := range said {
		if err != nil && (strings.Contains(err.Error(), theKey) || strings.Contains(err.Error(), standin.CatalogueKeyRefused)) {
			t.Errorf("an error says the key: %v", err)
		}
	}
	c.logMu.Lock()
	defer c.logMu.Unlock()
	if len(c.log) == 0 {
		t.Fatal("a failing source wrote no line")
	}
	for _, line := range c.log {
		if strings.Contains(line, theKey) {
			t.Errorf("a line of the log says the key: %s", line)
		}
	}
}
