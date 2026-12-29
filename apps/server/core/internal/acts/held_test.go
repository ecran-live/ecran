package acts_test

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/domain"
)

// What is feared of a server that has no catalogue to ask and answers from
// its own folders: it asks somebody after all; it says an order of episodes
// of a series it holds no file of; a guest who is not answered from the
// collection learns from a title's page, or from what follows an episode,
// which files the home has; once a key is there the files still stand in
// the catalogue's place.

// holding names a folder for the collection and puts the files in it, each
// by its path below the folder; the server then answers from it where it
// has no catalogue.
func (n *nextBench) holding(t *testing.T, files ...string) {
	t.Helper()
	folder := filepath.Join(t.TempDir(), "Films and series")
	for _, at := range files {
		name := filepath.Join(folder, filepath.FromSlash(at))
		if err := os.MkdirAll(filepath.Dir(name), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(name, matroska, 0o644); err != nil {
			t.Fatal(err)
		}
	}
	collection := acts.NewCollection(n.owner, acts.FoldersFrom{Variable: []string{folder}}, folders.New(), n.records, n.clock, t.Logf)
	collection.Read()
	n.catalogue.HeldBy(collection)
}

// theHomesFiles are a film, a series with its fourth episode and no third,
// and a series whose one file is two episodes of its second season.
var theHomesFiles = []string{
	"A film (1968) [imdbid-" + theFilm + "].mkv",
	"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 01/S01E01.mkv",
	"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 01/S01E02.mkv",
	"A series that goes on (1994) [imdbid-" + seriesToGoOnWith + "]/Season 01/S01E04.mkv",
	"Finished so far [imdbid-" + seriesFinishedSoFar + "]/S02E01-E02.mkv",
}

func TestAServerWithNoCatalogueGoesOnByTheFilesItsFoldersHold(t *testing.T) {
	for name, n := range map[string]*nextBench{"no key": withNext(t, true, false), "switched off": withNext(t, false, true)} {
		n.holding(t, theHomesFiles...)
		n.watching(t, n.home)
		// By the last play, and nothing is new: no file says a day. The
		// series the folders hold nothing of has no episode that follows.
		want := theFilm + " left at 100 of 6000 (A film); " +
			seriesToGoOnWith + " next 1.2 (A series that goes on); " +
			seriesLeftInAnEpisode + " left 2.2 at 600 of 1500"
		if got := n.continuing(t, n.home); got != want {
			t.Errorf("%s, to go on with:\n got  %s\n want %s", name, got, want)
		}
		// The film that was finished, of which no file says a name, and the
		// series whose last file was played to its credits.
		if got, want := n.finished(t, n.home), anotherFilm+"; "+seriesFinishedSoFar+" (Finished so far)"; got != want {
			t.Errorf("%s, watched:\n got  %s\n want %s", name, got, want)
		}
		for _, c := range []struct {
			kind, imdb string
			want       domain.NextPlay
		}{
			{"series", seriesToGoOnWith, domain.NextPlay{Why: domain.WhyNext, Season: 1, Episode: 2}},
			{"series", seriesFinishedSoFar, domain.NextPlay{Why: domain.WhyAgain, Season: 2, Episode: 1}},
			{"movie", theFilm, domain.NextPlay{Why: domain.WhyLeft, Position: 100, Length: 6000}},
			{"movie", anotherFilm, domain.NextPlay{Why: domain.WhyAgain}},
			{"movie", "tt0000001", domain.NextPlay{Why: domain.WhyFirst}},
		} {
			if got, err := n.play(n.home, c.kind, c.imdb); err != nil || got != c.want {
				t.Errorf("%s, the play of %s: %+v, %v", name, c.imdb, got, err)
			}
		}
		// What follows an episode is the next there is a file of.
		if got, err := n.after(n.home, seriesToGoOnWith, 1, 2); err != nil || got != (domain.NextPlay{Why: domain.WhyNext, Season: 1, Episode: 4}) {
			t.Errorf("%s, after the second episode: %+v, %v", name, got, err)
		}
		if got, err := n.after(n.home, seriesToGoOnWith, 1, 4); err != nil || got != (domain.NextPlay{}) {
			t.Errorf("%s, after the last file: %+v, %v", name, got, err)
		}
		// Of a series the folders hold nothing of, no order is guessed.
		for _, imdb := range []string{seriesWithANewEpisode, seriesLeftInAnEpisode} {
			if got, err := n.play(n.home, "series", imdb); !errors.Is(err, domain.ErrNoCatalogue) {
				t.Errorf("%s, the play of a series no file is of: %+v, %v", name, got, err)
			}
			if got, err := n.after(n.home, imdb, 1, 1); !errors.Is(err, domain.ErrNoCatalogue) {
				t.Errorf("%s, after an episode of a series no file is of: %+v, %v", name, got, err)
			}
		}
		if got := n.source.Asked(); len(got) != 0 {
			t.Errorf("%s: the source was asked: %v", name, got)
		}
	}
}

func TestAServerWithNoCatalogueSaysATitleFromItsOwnFiles(t *testing.T) {
	n := withNext(t, true, false)
	n.holding(t, theHomesFiles...)
	ctx := context.Background()
	series, err := n.catalogue.Title(ctx, n.home, "series", seriesToGoOnWith, "ro")
	if err != nil || series.Name != "A series that goes on" || series.Year != 1994 || len(series.Seasons) != 1 || len(series.Seasons[0].Episodes) != 3 {
		t.Fatalf("the series: %+v, %v", series, err)
	}
	film, err := n.catalogue.Title(ctx, n.home, "movie", theFilm, "")
	if err != nil || film.Name != "A film" || film.Year != 1968 || len(film.Seasons) != 0 {
		t.Fatalf("the film: %+v, %v", film, err)
	}
	// A title no file is of, a film's id asked as a series, a picture: there
	// is no catalogue. What is no title, and no language, are still neither.
	for what, ask := range map[string]func() error{
		"a title no file is of": func() error {
			_, err := n.catalogue.Title(ctx, n.home, "series", seriesWithANewEpisode, "")
			return err
		},
		"a film as a series": func() error { _, err := n.catalogue.Title(ctx, n.home, "series", theFilm, ""); return err },
		"a picture": func() error {
			_, _, err := n.catalogue.Picture(ctx, n.home, domain.PictureAsked{IMDb: theFilm, Which: domain.PicturePoster}, "")
			return err
		},
	} {
		if err := ask(); !errors.Is(err, domain.ErrNoCatalogue) {
			t.Errorf("%s: %v", what, err)
		}
	}
	if _, err := n.catalogue.Title(ctx, n.home, "series", "not-an-id", ""); !errors.Is(err, domain.ErrNotATitle) {
		t.Errorf("what is no title: %v", err)
	}
	if _, err := n.catalogue.Title(ctx, n.home, "series", seriesToGoOnWith, "english"); !errors.Is(err, domain.ErrNotALanguage) {
		t.Errorf("what is no language: %v", err)
	}
	// A device whose guest is not there is nobody's, and is told nothing.
	nobodys := domain.Device{ID: "gone", Name: "Theirs", Platform: "tvos", Guest: "a-guest-who-was-taken-back"}
	if said, err := n.catalogue.Title(ctx, nobodys, "series", seriesToGoOnWith, ""); !errors.Is(err, domain.ErrNotPaired) || said.Name != "" {
		t.Errorf("a device that is nobody's: %+v, %v", said, err)
	}
	// And a guest whose last day has ended.
	n.past()
	if said, err := n.catalogue.Title(ctx, n.anas, "series", seriesToGoOnWith, ""); !errors.Is(err, domain.ErrGuestOver) || said.Name != "" {
		t.Errorf("a guest after their last day: %+v, %v", said, err)
	}
	if got := n.source.Asked(); len(got) != 0 {
		t.Fatalf("the source was asked: %v", got)
	}
	// Once there is a key the catalogue is asked, and the files say nothing
	// in its place.
	if err := n.catalogue.KeepKey(ctx, n.token, password, home, theKey); err != nil {
		t.Fatal(err)
	}
	if keyed, err := n.catalogue.Title(ctx, n.home, "series", seriesToGoOnWith, ""); err != nil || keyed.Name == series.Name || keyed.Source == "" {
		t.Fatalf("with a key: %+v, %v", keyed.CatalogueFound, err)
	}
}

func TestAGuestWhoIsNotAnsweredFromTheCollectionLearnsNothingOfItsFiles(t *testing.T) {
	n := withNext(t, true, false)
	n.holding(t, theHomesFiles...)
	ctx := context.Background()
	if err := n.watched.Tell(n.anas, "everyone", []acts.StandingSaid{episodeAt(seriesToGoOnWith, 1, 1, "watched", 300)}); err != nil {
		t.Fatal(err)
	}
	// A guest who is answered from the collection is told as the home is.
	if got, want := n.continuing(t, n.anas), seriesToGoOnWith+" next 1.2 (A series that goes on)"; got != want {
		t.Fatalf("a guest of the collection's, to go on with: %q", got)
	}
	if _, err := n.catalogue.Title(ctx, n.anas, "series", seriesToGoOnWith, ""); err != nil {
		t.Fatalf("a guest of the collection's, the title: %v", err)
	}
	// The owner lets the guest see a plugin and the collection no longer.
	if err := n.records.ChangeGuest(n.guest, func(guest *domain.Guest) { guest.Collection, guest.Plugins = false, []string{"media"} }); err != nil {
		t.Fatal(err)
	}
	if said, err := n.catalogue.Title(ctx, n.anas, "series", seriesToGoOnWith, ""); !errors.Is(err, domain.ErrNoCatalogue) || said.Name != "" {
		t.Fatalf("the title: %+v, %v", said, err)
	}
	if got := n.continuing(t, n.anas); got != "" {
		t.Fatalf("to go on with: %q", got)
	}
	if got := n.finished(t, n.anas); got != "" {
		t.Fatalf("watched: %q", got)
	}
	if got, err := n.play(n.anas, "series", seriesToGoOnWith); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("the play of the series: %+v, %v", got, err)
	}
	if got, err := n.after(n.anas, seriesToGoOnWith, 1, 1); !errors.Is(err, domain.ErrNoCatalogue) {
		t.Fatalf("after an episode: %+v, %v", got, err)
	}
	// The home's own device is answered as before.
	if got, err := n.after(n.home, seriesToGoOnWith, 1, 1); err != nil || got.Episode != 2 {
		t.Fatalf("the home's device: %+v, %v", got, err)
	}
}
