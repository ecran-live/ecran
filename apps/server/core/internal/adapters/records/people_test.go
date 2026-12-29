package records_test

import (
	"encoding/hex"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// What is feared of the files of what a person watched: a word of a
// device's leads out of the folder, or two of them are one file; a file
// that cannot be read is started over; a file grows past what is read of
// it; what was kept of a guest stays when the guest goes.

var film = domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}}

func episode(n int) domain.Asked {
	return domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: 0, Episode: n}
}

// standings are some places as the acts would hand them to be kept.
func standings(t *testing.T, of ...domain.Asked) domain.Standings {
	t.Helper()
	kept := domain.Standings{ID: "00112233aabbccdd"}
	for i, asked := range of {
		ago := int64(i * 60)
		standing, err := domain.ReadStanding(asked, "left", 100.5+float64(i), 5760, &ago, since)
		if err != nil {
			t.Fatal(err)
		}
		kept, _ = kept.Told([]domain.Standing{standing})
	}
	return kept
}

// below are the files under the folder of what people watched, by their
// paths below it.
func below(t *testing.T, dir string) []string {
	t.Helper()
	var names []string
	root := filepath.Join(dir, "people")
	filepath.WalkDir(root, func(path string, entry fs.DirEntry, err error) error {
		if err == nil && !entry.IsDir() {
			name, _ := filepath.Rel(root, path)
			names = append(names, filepath.ToSlash(name))
		}
		return nil
	})
	slices.Sort(names)
	return names
}

func hexOf(word string) string { return hex.EncodeToString([]byte(word)) }

func whose(guest, profile string) domain.StandingsOf {
	return domain.StandingsOf{Guest: guest, Profile: profile}
}

// theFive are two of the home's people, two under one guest and one under
// another.
func theFive() []domain.StandingsOf {
	return []domain.StandingsOf{whose("", "everyone"), whose("", "second"), whose("ana", "everyone"), whose("ana", "second"), whose("ion", "everyone")}
}

// A profile's places outlive the server, each under whose it is: every
// device calls its first profile by the same id.
func TestAProfilesPlacesOutliveTheServerEachUnderWhoseItIs(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	people := f.People()
	if none, err := people.Standings("", "everyone"); err != nil || len(none.All) != 0 || none.ID != "" {
		t.Fatalf("nothing kept yet: %+v %v", none, err)
	}
	if below(t, dir) != nil {
		t.Fatal("a look made a file")
	}
	homes, anas := standings(t, film, episode(1)), standings(t, episode(2))
	if err := errors.Join(people.KeepStandings("", "everyone", homes), people.KeepStandings("ana", "everyone", anas)); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir).People()
	if got, err := again.Standings("", "everyone"); err != nil || !reflect.DeepEqual(got, homes) {
		t.Fatalf("the home's:\n got  %+v\n want %+v (%v)", got, homes, err)
	}
	if got, err := again.Standings("ana", "everyone"); err != nil || !reflect.DeepEqual(got, anas) {
		t.Fatalf("a guest's: %+v %v", got, err)
	}
	if got, err := again.Standings("ion", "everyone"); err != nil || len(got.All) != 0 {
		t.Fatalf("another guest's: %+v %v", got, err)
	}
	want := []string{hexOf("ana") + "/" + hexOf("everyone") + ".places.json", "home/" + hexOf("everyone") + ".places.json"}
	if got := below(t, dir); !slices.Equal(got, want) {
		t.Fatalf("the files: %v", got)
	}
	// What is written names no title by anything but its id, and says
	// nothing of a device.
	text, _ := os.ReadFile(filepath.Join(dir, "people", "home", hexOf("everyone")+".places.json"))
	for _, member := range []string{`"imdb": "tt0063350"`, `"state": "left"`, `"position": 100.5`, `"at": "2030-01-01T12:00:00Z"`, `"changes": 2`} {
		if !strings.Contains(string(text), member) {
			t.Errorf("the file has no %s:\n%s", member, text)
		}
	}
	for _, member := range []string{"name", "device", "release", "title"} {
		if strings.Contains(string(text), member) {
			t.Errorf("the file says %q:\n%s", member, text)
		}
	}
}

// No word of a device's is a file's name: an id that is a path stays in the
// folder, and two ids that differ in their capitals are two files.
func TestNoWordOfADevicesIsAFilesName(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	for _, of := range []domain.StandingsOf{
		{Guest: "", Profile: ".."}, {Guest: "", Profile: "../../records"}, {Guest: "../..", Profile: "everyone"},
		{Guest: "", Profile: "Ana"}, {Guest: "", Profile: "ana"}, {Guest: "", Profile: "CON"}, {Guest: "home", Profile: "everyone"},
	} {
		if err := people.KeepStandings(of.Guest, of.Profile, standings(t, film)); err != nil {
			t.Fatalf("%+v: %v", of, err)
		}
	}
	names := below(t, dir)
	if len(names) != 7 {
		t.Fatalf("seven of them are %d files: %v", len(names), names)
	}
	for _, name := range names {
		folder, file, _ := strings.Cut(name, "/")
		stem := strings.TrimSuffix(file, ".places.json")
		if _, err := hex.DecodeString(stem); err != nil || stem == file || (folder != "home" && folder != hexOf("../..") && folder != hexOf("home")) {
			t.Errorf("a file named %q", name)
		}
	}
	entries, _ := os.ReadDir(dir)
	for _, entry := range entries {
		if name := entry.Name(); name != "people" && name != "lock" && name != "records.json" {
			t.Errorf("beside the records: %q", name)
		}
	}
	// A guest who calls themselves the home's folder is not the home.
	if home, _ := people.Standings("", "everyone"); len(home.All) != 0 {
		t.Fatalf("a guest wrote among the home's: %+v", home)
	}
}

// A file that cannot be read as places is left as it is and said to be so,
// by its name on the disk; set aside, it is still what it was, and the
// profile begins with none.
func TestAFileOfPlacesThatIsNotOneIsLeftAsItIs(t *testing.T) {
	one := func(change int, more string) string {
		return fmt.Sprintf(`{"kind":"movie","imdb":"tt00633%02d","state":"left","position":10,"length":100,"at":"2030-01-01T12:00:00Z","change":%d%s}`, change, change, more)
	}
	whole := func(places ...string) string {
		return `{"version":1,"id":"00112233aabbccdd","changes":3,"places":[` + strings.Join(places, ",") + `]}`
	}
	many := make([]string, domain.StandingsMost+1)
	for i := range many {
		many[i] = fmt.Sprintf(`{"kind":"series","imdb":"tt0108778","season":1,"episode":%d,"state":"watched","at":"2030-01-01T12:00:00Z","change":%d}`, i+1, i+1)
	}
	for name, c := range map[string]struct {
		text string
		good bool
	}{
		"as it is written":                {whole(one(1, ""), one(3, "")), true},
		"none":                            {whole(), true},
		"cut short":                       {whole(one(1, ""))[:60], false},
		"not JSON":                        {"places", false},
		"of another version":              {strings.Replace(whole(one(1, "")), `"version":1`, `"version":2`, 1), false},
		"a member nobody knows":           {whole(one(1, `,"device":"The television"`)), false},
		"a member of the file's":          {strings.Replace(whole(), `"changes":3`, `"changes":3,"owner":"x"`, 1), false},
		"no keeping said":                 {strings.Replace(whole(one(1, "")), `"id":"00112233aabbccdd"`, `"id":""`, 1), false},
		"a keeping that is no word":       {strings.Replace(whole(one(1, "")), `00112233aabbccdd`, `../../../etc/pass`, 1), false},
		"a second outside its length":     {whole(strings.Replace(one(1, ""), `"position":10`, `"position":101`, 1)), false},
		"a state there is none of":        {whole(strings.Replace(one(1, ""), `"left"`, `"paused"`, 1)), false},
		"a title that is none":            {whole(strings.Replace(one(1, ""), `tt0063301`, `../x`, 1)), false},
		"no moment":                       {whole(strings.Replace(one(1, ""), `"at":"2030-01-01T12:00:00Z",`, ``, 1)), false},
		"two of one film":                 {whole(one(1, ""), strings.Replace(one(2, ""), `tt0063302`, `tt0063301`, 1)), false},
		"a change counted twice":          {whole(one(2, ""), strings.Replace(one(3, ""), `"change":3`, `"change":2`, 1)), false},
		"a change the file did not count": {whole(one(4, "")), false},
		"a change that is none":           {whole(one(0, "")), false},
		"more than a profile has":         {`{"version":1,"id":"00112233aabbccdd","changes":999,"places":[` + strings.Join(many, ",") + `]}`, false},
		"larger than is read":             {whole(one(1, "")) + strings.Repeat(" ", 256<<10), false},
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			folder := filepath.Join(dir, "people", "home")
			file := filepath.Join(folder, hexOf("everyone")+".places.json")
			if err := errors.Join(os.MkdirAll(folder, 0o700), os.WriteFile(file, []byte(c.text), 0o600)); err != nil {
				t.Fatal(err)
			}
			people := open(t, dir).People()
			got, err := people.Standings("", "everyone")
			if c.good {
				if err != nil {
					t.Fatalf("%v", err)
				}
				return
			}
			if !errors.Is(err, domain.ErrStandingsUnreadable) || len(got.All) != 0 {
				t.Fatalf("%+v %v", got, err)
			}
			if !strings.Contains(err.Error(), "home/"+hexOf("everyone")+".places.json") && !strings.Contains(err.Error(), `home\`+hexOf("everyone")+".places.json") {
				t.Errorf("the failure does not name the file: %v", err)
			}
			if left, _ := os.ReadFile(file); string(left) != c.text {
				t.Fatal("the file was changed by being read")
			}
			if err := people.SetStandingsAside("", "everyone"); err != nil {
				t.Fatal(err)
			}
			if aside, _ := os.ReadFile(file + ".unreadable"); string(aside) != c.text {
				t.Fatal("what was set aside is not what was there")
			}
			if none, err := people.Standings("", "everyone"); err != nil || len(none.All) != 0 {
				t.Fatalf("after it was set aside: %+v %v", none, err)
			}
		})
	}
}

// Nothing is written of a profile's places that would not be read again.
func TestPlacesAreNeverWrittenLargerThanTheyAreRead(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	fits := standings(t, film)
	if err := people.KeepStandings("", "everyone", fits); err != nil {
		t.Fatal(err)
	}
	// More than the acts would ever hand over: each place is some 150
	// bytes as it is written.
	large := domain.Standings{ID: fits.ID}
	for n := 1; n <= 4000; n++ {
		large.Changes++
		large.All = append(large.All, domain.Standing{Asked: episode(n), State: domain.StandsWatched, At: since, Change: large.Changes})
	}
	if err := people.KeepStandings("", "everyone", large); !errors.Is(err, domain.ErrRecordsFull) {
		t.Fatalf("a file larger than is read: %v", err)
	}
	if kept, err := people.Standings("", "everyone"); err != nil || !reflect.DeepEqual(kept, fits) {
		t.Fatalf("what was kept before: %+v %v", kept, err)
	}
	if names := below(t, dir); len(names) != 1 {
		t.Fatalf("what a write that was refused left: %v", names)
	}
}

// A profile takes its places along, and a guest everything under them; the
// home's people are nobody's to take whole.
func TestAProfileAndAGuestTakeTheirPlacesAlong(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	for _, of := range theFive() {
		if err := people.KeepStandings(of.Guest, of.Profile, standings(t, film)); err != nil {
			t.Fatal(err)
		}
	}
	// One that could not be read and was set aside goes with its profile.
	if err := errors.Join(os.WriteFile(filepath.Join(dir, "people", "home", hexOf("second")+".places.json"), []byte("no places"), 0o600),
		people.SetStandingsAside("", "second")); err != nil {
		t.Fatal(err)
	}
	// What was not written here is left alone, and named by nobody.
	stray := filepath.Join(dir, "people", "home", "notes.txt")
	strays := filepath.Join(dir, "people", "somebody's")
	if err := errors.Join(os.WriteFile(stray, []byte("mine"), 0o600), os.Mkdir(strays, 0o700)); err != nil {
		t.Fatal(err)
	}
	kept, err := people.StandingsKept()
	slices.SortFunc(kept, func(a, b domain.StandingsOf) int {
		return strings.Compare(a.Guest+"/"+a.Profile, b.Guest+"/"+b.Profile)
	})
	if want := theFive(); err != nil || !slices.Equal(kept, want) {
		t.Fatalf("who something is kept of: %+v %v", kept, err)
	}
	if err := errors.Join(people.RemoveStandings("", "second"), people.RemoveStandings("", "nobody"), people.RemoveStandings("ion", "everyone")); err != nil {
		t.Fatal(err)
	}
	if err := people.RemoveStandingsUnder("ana"); err != nil {
		t.Fatal(err)
	}
	if err := people.RemoveStandingsUnder(""); err == nil {
		t.Fatal("the home's people were taken whole")
	}
	if got := below(t, dir); !slices.Equal(got, []string{"home/" + hexOf("everyone") + ".places.json", "home/notes.txt"}) {
		t.Fatalf("what is left: %v", got)
	}
	if _, err := os.Stat(filepath.Join(dir, "people", hexOf("ana"))); !errors.Is(err, fs.ErrNotExist) {
		t.Fatal("a guest's folder stayed")
	}
	// A guest of whom only the folder is left is still named, so that it
	// goes with them.
	left, _ := people.StandingsKept()
	if !slices.Contains(left, domain.StandingsOf{Guest: "ion"}) || slices.ContainsFunc(left, func(of domain.StandingsOf) bool { return of.Guest == "ana" }) {
		t.Fatalf("after they went: %+v", left)
	}
	if _, err := os.Stat(strays); err != nil {
		t.Fatal("a folder that was not written here was taken")
	}
}

// What a write that did not finish left behind is taken away at a start,
// and the places are what they were before it.
func TestWhatAnUnfinishedWriteOfPlacesLeftIsTakenAway(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	kept := standings(t, film)
	if err := f.People().KeepStandings("", "everyone", kept); err != nil {
		t.Fatal(err)
	}
	f.Close()
	left := filepath.Join(dir, "people", "home", hexOf("everyone")+".places.json.new-123")
	if err := os.WriteFile(left, []byte(`{"version":1`), 0o600); err != nil {
		t.Fatal(err)
	}
	people := open(t, dir).People()
	if _, err := os.Stat(left); !errors.Is(err, fs.ErrNotExist) {
		t.Fatal("it is still there")
	}
	if got, err := people.Standings("", "everyone"); err != nil || !reflect.DeepEqual(got, kept) {
		t.Fatalf("%+v %v", got, err)
	}
	if of, _ := people.StandingsKept(); !slices.Equal(of, []domain.StandingsOf{{Guest: "", Profile: "everyone"}}) {
		t.Fatalf("who something is kept of: %+v", of)
	}
}
