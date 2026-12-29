package folders_test

import (
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/domain"
)

// whole is a temporary folder as the disk spells it.
func whole(t *testing.T) string {
	t.Helper()
	folder, err := filepath.EvalSymlinks(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	return folder
}

func mkdir(t *testing.T, parts ...string) string {
	t.Helper()
	folder := filepath.Join(parts...)
	if err := os.MkdirAll(folder, 0o755); err != nil {
		t.Fatal(err)
	}
	return folder
}

// The list is of folders' names: no file's name is told, nothing hidden is
// listed, and a link is none of the machine's folders.
func TestOnlyTheNamesOfFoldersAreListed(t *testing.T) {
	home := whole(t)
	for _, name := range []string{"films", "Series", "A folder", ".hidden", "b-sides"} {
		mkdir(t, home, name)
	}
	write(t, home, "A film.mkv", "film")
	write(t, home, "notes.txt", "text")
	mkdir(t, home, "Night\u202e (1968)")
	passed := 1
	if runtime.GOOS != "windows" {
		mkdir(t, home, "Night\x1b[2J")
		mkdir(t, home, "A name ")
		passed += 2
		if err := os.Symlink(filepath.Join(home, "films"), filepath.Join(home, "A link to films")); err != nil {
			t.Fatal(err)
		}
		if err := os.Symlink(filepath.Join(home, "notes.txt"), filepath.Join(home, "A link to notes")); err != nil {
			t.Fatal(err)
		}
	}
	listed, err := folders.NewPlaces(home).Below(home)
	if err != nil {
		t.Fatal(err)
	}
	if want := []string{"A folder", "b-sides", "films", "Series"}; !slices.Equal(listed.Names, want) {
		t.Fatalf("%q", listed.Names)
	}
	if listed.NotText != passed || listed.More != 0 {
		t.Fatalf("%+v", listed)
	}
}

// T: a tree without end. A folder is listed to a bound, and read to one.
func TestAFolderIsListedToItsBounds(t *testing.T) {
	home := whole(t)
	for i := range 9 {
		mkdir(t, home, "Folder "+strconv.Itoa(i))
	}
	listed, err := folders.PlacesWithin(home, 4, 1000).Below(home)
	if err != nil || len(listed.Names) != 4 || listed.More != 5 || listed.Names[0] != "Folder 0" {
		t.Fatalf("%+v %v", listed, err)
	}
	if listed, err = folders.PlacesWithin(home, 100, 6).Below(home); err != nil || len(listed.Names) != 6 {
		t.Fatalf("a folder read past its bound: %+v %v", listed, err)
	}
	name := strings.Repeat("n", domain.FolderNameMost)
	if runtime.GOOS == "windows" {
		return // a name of that length, and the path to it, is more than a test's folder takes there
	}
	if os.Mkdir(filepath.Join(home, name), 0o755) != nil || os.Mkdir(filepath.Join(home, name[:domain.FolderNameMost-1]+"é"), 0o755) != nil {
		t.Skip("the disk takes no name of that length")
	}
	if listed, _ = folders.NewPlaces(home).Below(home); !slices.Contains(listed.Names, name) || listed.NotText != 0 {
		t.Fatalf("a name at its most: %+v", listed)
	}
}

func TestWhatIsNoFolderIsNotListed(t *testing.T) {
	home := whole(t)
	write(t, home, "a file", "text")
	for _, at := range []string{filepath.Join(home, "a file"), filepath.Join(home, "No such one"), ""} {
		if _, err := folders.NewPlaces(home).Below(at); !errors.Is(err, domain.ErrFolderNotThere) {
			t.Fatalf("%q: %v", at, err)
		}
	}
}

// A folder is another one, or inside it, by what the two are on the disk.
func TestAFolderIsWithinAnotherByWhatItIsOnTheDisk(t *testing.T) {
	home := whole(t)
	kept := mkdir(t, home, "records")
	inside := mkdir(t, kept, "deeper", "still")
	beside := mkdir(t, home, "records beside")
	places := folders.NewPlaces(home)
	for folder, within := range map[string]bool{
		kept:                               true,
		inside:                             true,
		filepath.Join(kept, "not there"):   true,
		filepath.Join(inside, "..", ".."):  true,
		beside:                             false,
		home:                               false,
		filepath.Join(home, "not there"):   false,
		"":                                 false,
		filepath.Join(beside, "..", "..x"): false,
	} {
		if got := places.Within(folder, kept); got != within {
			t.Errorf("%q within the records' folder: %v", folder, got)
		}
	}
	if places.Within(kept, "") {
		t.Error("everything is within no folder")
	}
	// A folder that is not there yet is held to its spelling.
	missing := filepath.Join(home, "to come")
	if !places.Within(filepath.Join(missing, "films"), missing) || places.Within(filepath.Join(home, "to come too"), missing) {
		t.Error("a folder that is not there")
	}
	if runtime.GOOS != "windows" {
		link, into := filepath.Join(home, "a link"), filepath.Join(home, "a link into")
		if os.Symlink(kept, link) != nil || os.Symlink(inside, into) != nil {
			t.Fatal("no link was made")
		}
		for _, folder := range []string{link, into, filepath.Join(link, "deeper")} {
			if !places.Within(folder, kept) {
				t.Errorf("%q leads into the records' folder", folder)
			}
		}
		if !places.Within(kept, link) {
			t.Error("the folder a link leads to is within the link")
		}
	}
	// Where the disk takes a name in either case, both are the one folder.
	if _, err := os.Stat(filepath.Join(home, "RECORDS")); err == nil {
		if !places.Within(filepath.Join(home, "RECORDS", "deeper"), kept) || !places.Within(inside, filepath.Join(home, "RECORDS")) {
			t.Error("the same folder in other letters")
		}
	}
}

func TestAWalkBeginsAtTheHomeTheDrivesAndTheRoot(t *testing.T) {
	home := whole(t)
	places := folders.NewPlaces(home).Begin()
	if len(places) == 0 || places[0] != (domain.Place{Kind: domain.PlaceHome, Folder: home}) {
		t.Fatalf("%+v", places)
	}
	if runtime.GOOS != "windows" {
		if last := places[len(places)-1]; last != (domain.Place{Kind: domain.PlaceRoot, Folder: "/"}) {
			t.Fatalf("the root: %+v", places)
		}
	}
	seen := map[string]bool{}
	for _, place := range places {
		if seen[place.Folder] {
			t.Fatalf("%s twice: %+v", place.Folder, places)
		}
		seen[place.Folder] = true
		if _, err := domain.ReadFolder(place.Folder); err != nil {
			t.Fatalf("%s: %v", place.Folder, err)
		}
	}
	// A home that is none, or is not there, is no place to begin.
	for _, none := range []string{"", "home", filepath.Join(home, "not there")} {
		for _, place := range folders.NewPlaces(none).Begin() {
			if place.Kind == domain.PlaceHome {
				t.Fatalf("a home of %q: %+v", none, place)
			}
		}
	}
}
