package acts_test

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// foldersBench is a server with its owner whose collection's folders are
// the owner's to name: a home with two folders of films in it, and the
// folder the records are kept in beside them.
type foldersBench struct {
	*pluginsBench
	home, films, more, kept string
	collection              *acts.Collection
	plays                   *acts.Plays
}

// withFolders is such a server. With a variable given, the variable's
// folders rule.
func withFolders(t *testing.T, variable ...string) *foldersBench {
	t.Helper()
	b, token := owned(t)
	// The folder as the disk spells it: a temporary folder is reached
	// through a link on some systems.
	home, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	f := &foldersBench{home: home, films: filepath.Join(home, "Films"), more: filepath.Join(home, "More films"), kept: filepath.Join(home, "records")}
	for _, folder := range []string{f.films, f.more, f.kept, filepath.Join(home, ".hidden")} {
		if err := os.MkdirAll(folder, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	put(t, f.films, "Night (1968) [imdbid-tt0063350].mkv")
	put(t, f.more, "Night (1968) [imdbid-tt0063350] - 2160p.mkv")
	f.pluginsBench = &pluginsBench{bench: b, token: token, calls: doubles.NewPluginCalls()}
	f.start(t, variable...)
	if err := b.records.AddDevice(television); err != nil {
		t.Fatal(err)
	}
	return f
}

// start is the server started, over the records as they are.
func (f *foldersBench) start(t *testing.T, variable ...string) {
	t.Helper()
	secrets := secret.New(f.records, system.Random{}, f.clock)
	// A read that AddFolder began goes on after AddFolder has answered, and
	// says what went wrong through this log. The test waits for its reads
	// before it ends, while its folders are still there; and a read that
	// goes on even then says nothing more, since a test's log is not
	// written to once the test is over.
	var mu sync.Mutex
	over := false
	report := func(format string, args ...any) {
		mu.Lock()
		defer mu.Unlock()
		if !over {
			t.Logf(format, args...)
		}
	}
	f.collection = acts.NewCollection(f.owner, acts.FoldersFrom{Variable: variable, Kept: f.records, Places: folders.NewPlaces(f.home), Records: f.kept, Ready: secrets.Ready},
		folders.New(), f.records, f.clock, report)
	collection, token := f.collection, f.token
	t.Cleanup(func() {
		for range 400 {
			if state, err := collection.State(token); err != nil || !state.Reading {
				break
			}
			time.Sleep(5 * time.Millisecond)
		}
		mu.Lock()
		over = true
		mu.Unlock()
	})
	f.plugins = acts.NewPlugins(f.owner, nil, f.records, f.calls, secrets, f.clock, t.Logf, f.playing, f.collection, f.guests)
	f.plays = acts.NewPlays(f.plugins, f.records, doubles.NoPlays{}, f.playing)
}

func put(t *testing.T, folder, name string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(folder, name), matroska, 0o644); err != nil {
		t.Fatal(err)
	}
}

// add names a folder with the owner's password, and waits for its read.
func (f *foldersBench) add(t *testing.T, folder string) {
	t.Helper()
	if _, err := f.collection.AddFolder(f.token, password, home, folder); err != nil {
		t.Fatal(err)
	}
	f.collection.Read()
}

func keptFolders(records domain.FolderRecords) []string {
	var all []string
	for _, kept := range records.Folders() {
		all = append(all, kept.Folder)
	}
	return all
}

func TestAFolderNamedAtThePageIsReadAtOnceAndKept(t *testing.T) {
	f := withFolders(t)
	if state, err := f.collection.State(f.token); err != nil || state.Named || state.Ruled || !state.Room {
		t.Fatalf("before a folder is named: %+v %v", state, err)
	}
	// As it is typed: not yet plain.
	named, err := f.collection.AddFolder(f.token, password, home, filepath.Join(f.home, "More films", "..", "Films"))
	if err != nil || named != f.films {
		t.Fatalf("%q %v", named, err)
	}
	f.collection.Read()
	// The server had no secret, and no plugin to have made one: the folder's
	// versions are sealed all the same.
	placed, _, err := f.plugins.Versions(context.Background(), television, "192.0.2.20", film)
	if err != nil || len(placed) != 1 {
		t.Fatalf("the folder's film: %v %v", placed, err)
	}
	state, _ := f.collection.State(f.token)
	if !state.Named || len(state.Folders) != 1 || state.Folders[0].Folder != f.films || state.Folders[0].Films != 1 {
		t.Fatalf("%+v", state)
	}
	if got := keptFolders(f.records); !slices.Equal(got, []string{f.films}) {
		t.Fatalf("kept: %q", got)
	}
	// A server started again has it, with no variable to say so.
	f.start(t)
	f.collection.Read()
	if !f.collection.Named() || len(f.collection.Offers(film)) != 1 {
		t.Fatal("a folder named at the page is gone after a start")
	}
}

// Naming a folder widens the server: the password is given with it,
// whatever was given before, and nothing else stands for it.
func TestAFolderIsNamedOnThePasswordGivenWithIt(t *testing.T) {
	f := withFolders(t)
	if _, err := f.collection.AddFolder(f.token, "not the password at all", home, f.films); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatalf("a wrong password: %v", err)
	}
	if _, err := f.collection.AddFolder(f.token, "", home, f.films); err == nil {
		t.Fatal("a folder named on a sign-in alone")
	}
	if _, err := f.collection.AddFolder("no sign-in", password, home, f.films); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if f.collection.Named() || len(f.records.Folders()) != 0 {
		t.Fatal("a folder was named without the password")
	}
	// A sign-in whose password was given long ago names one, with it.
	f.clock.Advance(domain.AskedLife + domain.ThrottleLongestWait)
	if _, err := f.collection.AddFolder(f.token, password, home, f.films); err != nil {
		t.Fatal(err)
	}
}

// A variable that is set rules: the page names no folder and removes none,
// and what was named there before waits, unread.
func TestWhereAVariableNamesTheFoldersThePageNamesNone(t *testing.T) {
	f := withFolders(t)
	f.add(t, f.more)
	f.start(t, f.films)
	f.collection.Read()
	if got := f.collection.Folders(); !slices.Equal(got, []string{f.films}) {
		t.Fatalf("the folders: %q", got)
	}
	if offers := f.collection.Offers(film); len(offers) != 1 || offers[0].Height != 0 {
		t.Fatalf("a kept folder is read beside the variable's: %+v", offers)
	}
	if _, err := f.collection.AddFolder(f.token, password, home, f.more); !errors.Is(err, domain.ErrFoldersRuled) {
		t.Fatalf("named beside the variable: %v", err)
	}
	if err := f.collection.RemoveFolder(f.token, f.more); !errors.Is(err, domain.ErrFoldersRuled) {
		t.Fatalf("removed under the variable: %v", err)
	}
	if err := f.collection.RemoveFolder(f.token, f.films); !errors.Is(err, domain.ErrFoldersRuled) {
		t.Fatalf("the variable's folder removed: %v", err)
	}
	if _, err := f.collection.Walk(f.token, ""); !errors.Is(err, domain.ErrFoldersRuled) {
		t.Fatalf("the walk under the variable: %v", err)
	}
	if state, _ := f.collection.State(f.token); !state.Ruled || state.Waiting != 1 || state.Room {
		t.Fatalf("%+v", state)
	}
	if got := keptFolders(f.records); !slices.Equal(got, []string{f.more}) {
		t.Fatalf("kept: %q", got)
	}
}

// The folder the server keeps its records in is no folder of films, by any
// path that leads to it.
func TestTheRecordsFolderIsNoFolderOfTheCollections(t *testing.T) {
	f := withFolders(t)
	inside := filepath.Join(f.kept, "films")
	os.MkdirAll(inside, 0o755)
	ways := []string{f.kept, inside}
	if runtime.GOOS != "windows" {
		link, deep := filepath.Join(f.home, "a link"), filepath.Join(f.home, "a deeper link")
		if os.Symlink(f.kept, link) != nil || os.Symlink(inside, deep) != nil {
			t.Fatal("no link was made")
		}
		ways = append(ways, link, deep, filepath.Join(link, "films"))
	}
	for _, way := range ways {
		if _, err := f.collection.AddFolder(f.token, password, home, way); !errors.Is(err, domain.ErrFolderIsRecords) {
			t.Fatalf("%s: %v", way, err)
		}
	}
	// A folder that holds it is one: nothing of the records is a film.
	if _, err := f.collection.AddFolder(f.token, password, home, f.home); err != nil {
		t.Fatal(err)
	}
}

func TestOnlyAFolderThatIsThereIsNamed(t *testing.T) {
	f := withFolders(t)
	file := filepath.Join(f.home, "a file")
	os.WriteFile(file, []byte("no folder"), 0o644)
	for given, want := range map[string]error{
		"":                                   domain.ErrNotAFolder,
		"Films":                              domain.ErrNotAFolder,
		filepath.Join("..", "Films"):         domain.ErrNotAFolder,
		f.films + "\x1b[2J":                  domain.ErrNotAFolder,
		f.films + "\nFilms":                  domain.ErrNotAFolder,
		f.films + "\u202e":                   domain.ErrNotAFolder,
		filepath.Join(f.home, "No such one"): domain.ErrFolderNotThere,
		file:                                 domain.ErrFolderNotThere,
		filepath.Join(f.home, string(make([]byte, domain.CollectionFolderMost))): domain.ErrNotAFolder,
	} {
		if _, err := f.collection.AddFolder(f.token, password, home, given); !errors.Is(err, want) {
			t.Errorf("%q: %v", given, err)
		}
	}
	if f.collection.Named() || len(f.records.Folders()) != 0 {
		t.Fatal("something was named")
	}
}

// A folder's files are listed once: a folder named twice, by any spelling,
// or one inside another, would list them twice.
func TestAFolderIsNamedOnceAndNotInsideAnother(t *testing.T) {
	f := withFolders(t)
	f.add(t, f.films)
	deeper := filepath.Join(f.films, "Deeper")
	os.MkdirAll(deeper, 0o755)
	for given, want := range map[string]error{
		f.films: domain.ErrFolderNamed,
		deeper:  domain.ErrFolderNested,
		f.home:  domain.ErrFolderNested,
	} {
		if _, err := f.collection.AddFolder(f.token, password, home, given); !errors.Is(err, want) {
			t.Errorf("%q: %v", given, err)
		}
	}
	if runtime.GOOS != "windows" {
		link := filepath.Join(f.home, "The same films")
		if err := os.Symlink(f.films, link); err != nil {
			t.Fatal(err)
		}
		if _, err := f.collection.AddFolder(f.token, password, home, link); !errors.Is(err, domain.ErrFolderNamed) {
			t.Fatalf("the same folder through a link: %v", err)
		}
	}
	if got := f.collection.Folders(); !slices.Equal(got, []string{f.films}) {
		t.Fatalf("%q", got)
	}
}

func TestTheCollectionHasAtMostSoManyFolders(t *testing.T) {
	f := withFolders(t)
	for i := range domain.MaxCollectionFolders {
		folder := filepath.Join(f.home, "Folder "+strconv.Itoa(i))
		os.MkdirAll(folder, 0o755)
		if _, err := f.collection.AddFolder(f.token, password, home, folder); err != nil {
			t.Fatal(i, err)
		}
	}
	if _, err := f.collection.AddFolder(f.token, password, home, f.films); !errors.Is(err, domain.ErrTooManyFolders) {
		t.Fatalf("one more: %v", err)
	}
	if state, _ := f.collection.State(f.token); state.Room || len(state.Folders) != domain.MaxCollectionFolders {
		t.Fatalf("%+v", state)
	}
	f.collection.Read()
}

// Removing a folder narrows the server: a sign-in is enough, and its films
// are told to no device from that moment.
func TestAFolderRemovedIsToldToNoDevice(t *testing.T) {
	f := withFolders(t)
	f.add(t, f.films)
	f.add(t, f.more)
	placed, _, err := f.plugins.Versions(context.Background(), television, "192.0.2.20", film)
	if err != nil || len(placed) != 2 {
		t.Fatalf("%v %v", placed, err)
	}
	// The tallest first: the second folder's.
	ofMore, ofFilms := placed[0].Play, placed[1].Play

	if err := f.collection.RemoveFolder("no sign-in", f.more); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if err := f.collection.RemoveFolder(f.token, filepath.Join(f.home, "Never named")); !errors.Is(err, domain.ErrNoSuchFolder) {
		t.Fatalf("a folder never named: %v", err)
	}
	f.clock.Advance(2 * domain.AskedLife)
	if err := f.collection.RemoveFolder(f.token, f.more); err != nil {
		t.Fatal(err)
	}
	if offers := f.collection.Offers(film); len(offers) != 1 {
		t.Fatalf("a removed folder's film is still offered: %+v", offers)
	}
	if _, err := f.plays.Play(context.Background(), ofMore, "192.0.2.20", "GET", ""); !errors.Is(err, domain.ErrVersionGone) {
		t.Fatalf("a removed folder's film plays: %v", err)
	}
	if played, err := f.plays.Play(context.Background(), ofFilms, "192.0.2.20", "GET", ""); err != nil {
		t.Fatalf("the other folder's film: %v", err)
	} else {
		played.Body.Close()
	}
	if got := keptFolders(f.records); !slices.Equal(got, []string{f.films}) {
		t.Fatalf("kept: %q", got)
	}
	// The last one removed, and there is no collection.
	if err := f.collection.RemoveFolder(f.token, f.films); err != nil {
		t.Fatal(err)
	}
	if f.collection.Named() {
		t.Fatal("a collection of no folder")
	}
	if _, err := f.plays.Play(context.Background(), ofFilms, "192.0.2.20", "GET", ""); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Fatalf("a film of no collection plays: %v", err)
	}
	// A read that ends after its folder was removed puts nothing back.
	f.collection.Read()
	if f.collection.Named() || len(f.collection.Offers(film)) != 0 {
		t.Fatal("a read put a removed folder back")
	}
}

// The walk shows the names of the machine's folders: to who gave the
// password a moment ago, and to nobody else.
func TestTheWalkIsShownOnThePasswordJustGiven(t *testing.T) {
	f := withFolders(t)
	begin, err := f.collection.Walk(f.token, "")
	if err != nil {
		t.Fatal(err)
	}
	if len(begin.Places) == 0 || begin.Places[0] != (domain.Place{Kind: domain.PlaceHome, Folder: f.home}) {
		t.Fatalf("where the walk begins: %+v", begin.Places)
	}
	os.WriteFile(filepath.Join(f.home, "A file.mkv"), matroska, 0o644)
	walked, err := f.collection.Walk(f.token, f.home)
	if err != nil {
		t.Fatal(err)
	}
	want := []acts.WalkedFolder{{Name: "Films", Path: f.films}, {Name: "More films", Path: f.more}, {Name: "records", Path: f.kept}}
	if !slices.Equal(walked.Below, want) || walked.At != f.home || walked.Up != filepath.Dir(f.home) || walked.Why != nil {
		t.Fatalf("%+v", walked)
	}
	if at, _ := f.collection.Walk(f.token, f.kept); !errors.Is(at.Why, domain.ErrFolderIsRecords) {
		t.Fatalf("the records' folder, walked into: %+v", at)
	}
	if _, err := f.collection.Walk(f.token, filepath.Join(f.home, "No such one")); !errors.Is(err, domain.ErrFolderNotThere) {
		t.Fatalf("%v", err)
	}
	if _, err := f.collection.Walk(f.token, "Films"); !errors.Is(err, domain.ErrNotAFolder) {
		t.Fatalf("%v", err)
	}
	if _, err := f.collection.Walk("no sign-in", f.home); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	f.clock.Advance(domain.AskedLife)
	for _, at := range []string{"", f.home} {
		if _, err := f.collection.Walk(f.token, at); !errors.Is(err, domain.ErrAskAgain) {
			t.Fatalf("the walk at %q, the password given long ago: %v", at, err)
		}
	}
	if err := f.owner.Confirm(f.token, password, home); err != nil {
		t.Fatal(err)
	}
	if _, err := f.collection.Walk(f.token, f.home); err != nil {
		t.Fatal(err)
	}
}
