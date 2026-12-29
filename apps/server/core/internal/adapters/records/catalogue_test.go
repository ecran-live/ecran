package records_test

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
)

// What is feared of what the catalogue keeps: a copy is kept past its days,
// or grows without end; a file of it that somebody changed puts a word of
// theirs before a device; a key that is no key is read back and sent.

var aDay = time.Date(2031, 3, 4, 12, 0, 0, 0, time.UTC)

func aFilm(imdb string) domain.CatalogueTitle {
	return domain.CatalogueTitle{CatalogueFound: domain.CatalogueFound{Title: domain.Title{Kind: domain.Movie, IMDb: imdb}, Source: "movie/1", Name: "A Film", Year: 1968,
		Poster: "w500/a.jpg"}, Words: "About it.", Minutes: 96, Rating: 7.6, Votes: 900, Genres: []string{"Drama"}, Released: "1968-10-04"}
}

func TestTheCopyIsReadBackAsItWasKeptAcrossAStart(t *testing.T) {
	dir := t.TempDir()
	kept := open(t, dir)
	copy := kept.Catalogue()
	film := aFilm("tt0063350")
	series := domain.CatalogueTitle{CatalogueFound: domain.CatalogueFound{Title: domain.Title{Kind: domain.Series, IMDb: "tt0046642"}, Source: "tv/2", Name: "A Series"},
		Seasons: []domain.CatalogueSeason{{Number: 1, Episodes: []domain.CatalogueEpisode{{Number: 1, Name: "One", Aired: "1954-10-18", Still: "w300/s.jpg"}}}}}
	picture := []byte("\xff\xd8\xff a picture")
	if err := errors.Join(copy.KeepFound(film.CatalogueFound, aDay), copy.KeepTitle(film, "en", aDay), copy.KeepTitle(series, "ro", aDay),
		copy.KeepPicture("tt0063350.poster", picture, aDay)); err != nil {
		t.Fatal(err)
	}
	kept.Close()
	copy = open(t, dir).Catalogue()
	if found, at, has := copy.Found("tt0063350"); !has || found != film.CatalogueFound || !at.Equal(aDay.Truncate(24*time.Hour)) {
		t.Fatalf("found: %+v at %v, %v", found, at, has)
	}
	if got, _, has := copy.Title(film.Title, "en"); !has || got.Words != film.Words || got.Rating != 7.6 || got.Released != film.Released {
		t.Fatalf("the film: %+v, %v", got, has)
	}
	if got, _, has := copy.Title(series.Title, "ro"); !has || len(got.Seasons) != 1 || got.Seasons[0].Episodes[0].Still != "w300/s.jpg" {
		t.Fatalf("the series: %+v, %v", got, has)
	}
	// Words in one language are none in another, and a film is no series.
	if _, _, has := copy.Title(film.Title, "ro"); has {
		t.Fatal("words in a language nobody asked in")
	}
	if got, has := copy.Picture("tt0063350.poster"); !has || string(got) != string(picture) {
		t.Fatalf("the picture: %q, %v", got, has)
	}
	if size := copy.Size(); size.Titles != 1 || size.Pictures != 1 || size.Bytes == 0 {
		t.Fatalf("its size: %+v", size)
	}
}

func TestWhatWasFetchedBeforeADayGoesAndThePicturesShownLongestAgoFirst(t *testing.T) {
	copy := open(t, t.TempDir()).Catalogue()
	old, picture := aFilm("tt0000001"), []byte("\x89PNG\r\n\x1a\n"+strings.Repeat("p", 1000))
	if err := errors.Join(copy.KeepTitle(old, "en", aDay.Add(-91*24*time.Hour)), copy.KeepFound(old.CatalogueFound, aDay.Add(-91*24*time.Hour)),
		copy.KeepPicture("tt0000001.poster", picture, aDay.Add(-91*24*time.Hour)),
		copy.KeepFound(aFilm("tt0000002").CatalogueFound, aDay), copy.KeepPicture("tt0000002.poster", picture, aDay),
		copy.KeepPicture("tt0000003.poster", picture, aDay), copy.KeepPicture("tt0000004.poster", picture, aDay)); err != nil {
		t.Fatal(err)
	}
	if err := copy.Sweep(aDay.Add(-90*24*time.Hour), 1<<30); err != nil {
		t.Fatal(err)
	}
	if _, _, has := copy.Title(old.Title, "en"); has {
		t.Fatal("words fetched 91 days ago are kept")
	}
	if _, has := copy.Picture("tt0000001.poster"); has {
		t.Fatal("a picture fetched 91 days ago is kept")
	}
	if size := copy.Size(); size.Titles != 1 || size.Pictures != 3 {
		t.Fatalf("what is left: %+v", size)
	}
	// Over its most: the one shown last stays.
	if _, has := copy.Picture("tt0000003.poster"); !has {
		t.Fatal("it is gone")
	}
	if err := copy.Sweep(aDay.Add(-90*24*time.Hour), 1500); err != nil {
		t.Fatal(err)
	}
	if size := copy.Size(); size.Pictures != 1 {
		t.Fatalf("over its most, and kept: %+v", size)
	}
	if _, has := copy.Picture("tt0000003.poster"); !has {
		t.Fatal("the picture shown last went first")
	}
	if err := copy.Empty(); err != nil || copy.Size() != (domain.CatalogueSize{}) {
		t.Fatalf("thrown away: %v, %+v", err, copy.Size())
	}
}

func TestAFileOfTheCopyThatWasChangedIsHeldOrIsNone(t *testing.T) {
	dir := t.TempDir()
	kept := open(t, dir)
	copy := kept.Catalogue()
	film := aFilm("tt0063350")
	if err := errors.Join(copy.KeepTitle(film, "en", aDay), copy.KeepFound(film.CatalogueFound, aDay)); err != nil {
		t.Fatal(err)
	}
	titles, _ := filepath.Glob(filepath.Join(dir, "catalogue", "titles", "*"))
	found, _ := filepath.Glob(filepath.Join(dir, "catalogue", "found", "*"))
	if len(titles) != 1 || len(found) != 1 {
		t.Fatalf("the files: %v %v", titles, found)
	}
	// Somebody writes into the file: words that steer the text, and a title
	// that is another's.
	text, _ := os.ReadFile(titles[0])
	changed := strings.Replace(string(text), `"About it."`, `"About\u202e it."`, 1)
	if changed == string(text) {
		t.Fatal("the file does not hold its words as written")
	}
	os.WriteFile(titles[0], []byte(changed), 0o600)
	if got, _, has := copy.Title(film.Title, "en"); !has || got.Words != "" {
		t.Fatalf("words that steer the text were read back: %q, %v", got.Words, has)
	}
	os.WriteFile(found[0], []byte(strings.Replace(string(mustRead(t, found[0])), "tt0063350", "tt9999999", 1)), 0o600)
	if _, _, has := copy.Found("tt0063350"); has {
		t.Fatal("a file that says it is another title was read as this one")
	}
	os.WriteFile(titles[0], []byte("not JSON at all"), 0o600)
	if _, _, has := copy.Title(film.Title, "en"); has {
		t.Fatal("a file that is no copy was read as one")
	}
	// What is no file of a copy's is taken away at the next start.
	stray := filepath.Join(dir, "catalogue", "pictures", "something-else")
	os.MkdirAll(filepath.Dir(stray), 0o700)
	os.WriteFile(stray, []byte("x"), 0o600)
	kept.Close()
	open(t, dir).Catalogue()
	if _, err := os.Stat(stray); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("a stray file is still there: %v", err)
	}
}

func mustRead(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(name)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

func TestTheCataloguesKeyIsARecordAndIsHeldAsItIsRead(t *testing.T) {
	dir := t.TempDir()
	kept := open(t, dir)
	const key = "a-made-up-catalogue-key-0123456789"
	if _, _, has := kept.CatalogueKey(); has {
		t.Fatal("a key before one was given")
	}
	if err := kept.KeepCatalogueKey(key, aDay); err != nil {
		t.Fatal(err)
	}
	kept.Close()
	kept = open(t, dir)
	if got, since, has := kept.CatalogueKey(); !has || got != key || !since.Equal(aDay) {
		t.Fatalf("the key: %q since %v, %v", got, since, has)
	}
	if err := kept.RemoveCatalogueKey(); err != nil {
		t.Fatal(err)
	}
	if _, _, has := kept.CatalogueKey(); has {
		t.Fatal("the key is still kept")
	}
	// A records file whose key could break a header is not started on.
	if err := kept.KeepCatalogueKey(key, aDay); err != nil {
		t.Fatal(err)
	}
	kept.Close()
	name := filepath.Join(dir, "records.json")
	os.WriteFile(name, []byte(strings.Replace(string(mustRead(t, name)), key, `a-key\r\nHost: elsewhere-0123456789`, 1)), 0o600)
	if _, err := records.Open(dir); !errors.Is(err, records.ErrUnreadable) {
		t.Fatalf("records with a key that is none: %v", err)
	}
}

func TestAShelfAndAnIdThatWasLearntAreReadBackAcrossAStart(t *testing.T) {
	dir := t.TempDir()
	kept := open(t, dir)
	copy := kept.Catalogue()
	titles := []domain.ShelfTitle{
		{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}, Name: "A Film", Year: 1968, Words: "About it.", Rating: 7.6, Votes: 1200, Poster: true, Wide: true},
		{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0017136"}, Name: "Another"},
	}
	// The source's word for a title is whatever the source says: it is the
	// name of no file.
	const theirs = "movie/../../../records.json"
	if err := errors.Join(copy.KeepShelf("movies-popular", "ro", titles, aDay), copy.KeepKnown("movie/550", "tt0063350", aDay), copy.KeepKnown(theirs, "tt0017136", aDay)); err != nil {
		t.Fatal(err)
	}
	kept.Close()
	copy = open(t, dir).Catalogue()
	got, at, has := copy.Shelf("movies-popular", "ro")
	if !has || len(got) != 2 || got[0] != titles[0] || got[1] != titles[1] || !at.Equal(aDay.Truncate(24*time.Hour)) {
		t.Fatalf("the shelf: %+v at %v, %v", got, at, has)
	}
	// A shelf in one language is none in another.
	if _, _, has := copy.Shelf("movies-popular", "en"); has {
		t.Fatal("a shelf in a language nobody asked in")
	}
	if imdb, _, has := copy.Known("movie/550"); !has || imdb != "tt0063350" {
		t.Fatalf("an id that was learnt: %q, %v", imdb, has)
	}
	if imdb, _, has := copy.Known(theirs); !has || imdb != "tt0017136" {
		t.Fatalf("an id learnt by a word that leads elsewhere: %q, %v", imdb, has)
	}
	if _, _, has := copy.Known("movie/551"); has {
		t.Fatal("an id nobody learnt")
	}
	// Every file is in the copy's own folders, by a name that is no word of
	// the source's.
	entries, err := os.ReadDir(filepath.Join(dir, "catalogue", "ids"))
	if err != nil || len(entries) != 2 {
		t.Fatalf("the ids' folder: %v, %v", entries, err)
	}
	for _, entry := range entries {
		if strings.ContainsAny(entry.Name(), "/\\") || strings.Contains(entry.Name(), "movie") || strings.Contains(entry.Name(), "records") {
			t.Errorf("a file named by the source's word: %s", entry.Name())
		}
	}
	if size := copy.Size(); size.Shelves != 1 || size.Titles != 0 || size.Bytes == 0 {
		t.Fatalf("its size: %+v", size)
	}
	// Both go with their days, as everything of the copy.
	if err := copy.Sweep(aDay.Add(48*time.Hour), domain.CatalogueMost); err != nil {
		t.Fatal(err)
	}
	if _, _, has := copy.Shelf("movies-popular", "ro"); has {
		t.Fatal("a shelf kept past its days")
	}
	if _, _, has := copy.Known("movie/550"); has {
		t.Fatal("an id kept past its days")
	}
}

func TestAShelfsFileThatWasChangedIsHeldOrIsNone(t *testing.T) {
	dir := t.TempDir()
	copy := open(t, dir).Catalogue()
	title := domain.ShelfTitle{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}, Name: "A Film"}
	if err := errors.Join(copy.KeepShelf("movies-popular", "en", []domain.ShelfTitle{title}, aDay), copy.KeepKnown("movie/550", "tt0063350", aDay)); err != nil {
		t.Fatal(err)
	}
	change := func(folder string, from, to string) {
		t.Helper()
		entries, err := os.ReadDir(filepath.Join(dir, "catalogue", folder))
		if err != nil || len(entries) != 1 {
			t.Fatalf("%s: %v, %v", folder, entries, err)
		}
		path := filepath.Join(dir, "catalogue", folder, entries[0].Name())
		data := mustRead(t, path)
		if !strings.Contains(string(data), from) {
			t.Fatalf("%s has no %q: %s", path, from, data)
		}
		if err := os.WriteFile(path, []byte(strings.Replace(string(data), from, to, 1)), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	// A name somebody wrote into the file is held as a line again: the
	// title that is none is left out.
	change("shelves", `"A Film"`, `"A\u202e Film"`)
	if got, _, has := copy.Shelf("movies-popular", "en"); !has || len(got) != 0 {
		t.Fatalf("a shelf whose file was changed: %+v, %v", got, has)
	}
	// A file that says it is another shelf's is none.
	change("shelves", `"movies-popular"`, `"series-popular"`)
	if _, _, has := copy.Shelf("movies-popular", "en"); has {
		t.Fatal("another shelf's file was read as this one's")
	}
	// An id that is none of IMDb's is none.
	change("ids", "tt0063350", "tt0063350/../../x")
	if imdb, _, has := copy.Known("movie/550"); has {
		t.Fatalf("an id that is none was read back: %q", imdb)
	}
}
