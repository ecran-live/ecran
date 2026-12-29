package records_test

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of the file of a profile's history: one that cannot be
// read is started over; it grows past what is read of it; it names a device
// by anything but its id; it stays when its profile or its guest goes.

const (
	aTelevision = "AAAAAAAAAAAAAAAAAAAAAA"
	aMac        = "AQEBAQEBAQEBAQEBAQEBAQ"
)

// played is a history of so many plays, a day apart, the newest first.
func played(t *testing.T, many int) domain.History {
	t.Helper()
	var history domain.History
	for n := many; n >= 1; n-- {
		began := since.Add(time.Duration(n) * 24 * time.Hour)
		line, err := domain.NewHistoryLine(fmt.Sprintf("%016x", n), episode(n), aTelevision, domain.StandsLeft, 100.5, 5760, began, began.Add(time.Hour))
		if err != nil {
			t.Fatal(err)
		}
		history.Lines = append(history.Lines, line)
	}
	return history
}

func TestAProfilesHistoryOutlivesTheServerBesideItsPlaces(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	people := f.People()
	if none, err := people.History("", "everyone"); err != nil || len(none.Lines) != 0 {
		t.Fatalf("nothing kept yet: %+v %v", none, err)
	}
	if below(t, dir) != nil {
		t.Fatal("a look made a file")
	}
	homes, anas := played(t, 3), played(t, 1)
	watched, _ := domain.NewHistoryLine("00000000000000ff", film, aMac, domain.StandsWatched, 0, 0, since.Add(96*time.Hour), since.Add(98*time.Hour))
	homes.Lines = append([]domain.HistoryLine{watched}, homes.Lines...)
	if err := errors.Join(people.KeepHistory("", "everyone", homes), people.KeepHistory("ana", "everyone", anas), people.KeepStandings("", "everyone", standings(t, film))); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir).People()
	if got, err := again.History("", "everyone"); err != nil || !reflect.DeepEqual(got, homes) {
		t.Fatalf("the home's:\n got  %+v\n want %+v (%v)", got, homes, err)
	}
	if got, err := again.History("ana", "everyone"); err != nil || !reflect.DeepEqual(got, anas) {
		t.Fatalf("a guest's: %+v %v", got, err)
	}
	if got, err := again.History("ion", "everyone"); err != nil || len(got.Lines) != 0 {
		t.Fatalf("another guest's: %+v %v", got, err)
	}
	want := []string{hexOf("ana") + "/" + hexOf("everyone") + ".history.json", "home/" + hexOf("everyone") + ".history.json", "home/" + hexOf("everyone") + ".places.json"}
	if got := below(t, dir); !slices.Equal(got, want) {
		t.Fatalf("the files: %v", got)
	}
	// What is written names a title by its id and a device by its id, and
	// nothing by a name.
	text, _ := os.ReadFile(filepath.Join(dir, "people", "home", hexOf("everyone")+".history.json"))
	for _, member := range []string{`"imdb": "tt0063350"`, `"state": "watched"`, `"device": "` + aMac + `"`, `"began": "2030-01-05T12:00:00Z"`, `"heard": "2030-01-05T14:00:00Z"`, `"position": 100.5`} {
		if !strings.Contains(string(text), member) {
			t.Errorf("the file has no %s:\n%s", member, text)
		}
	}
	for _, member := range []string{"name", "platform", "title", "address"} {
		if strings.Contains(string(text), member) {
			t.Errorf("the file says %q:\n%s", member, text)
		}
	}
}

func TestAFileOfAHistoryThatIsNotOneIsLeftAsItIs(t *testing.T) {
	one := func(n int, more string) string {
		return fmt.Sprintf(`{"id":"%016x","kind":"movie","imdb":"tt00633%02d","device":"%s","began":"2030-01-%02dT12:00:00Z","heard":"2030-01-%02dT13:00:00Z","state":"left","position":10,"length":100%s}`, n, n, aTelevision, n, n, more)
	}
	whole := func(lines ...string) string {
		return `{"version":1,"lines":[` + strings.Join(lines, ",") + `]}`
	}
	many := make([]string, domain.HistoryMost+1)
	for i := range many {
		many[i] = fmt.Sprintf(`{"id":"%016x","kind":"movie","imdb":"tt0063350","device":"%s","began":"2030-01-01T12:00:00Z","heard":"2030-01-01T12:00:00Z","state":"watched"}`, len(many)-i, aTelevision)
	}
	for name, c := range map[string]struct {
		text string
		good bool
	}{
		"as it is written":              {whole(one(3, ""), one(1, "")), true},
		"none":                          {whole(), true},
		"two that began together":       {whole(strings.Replace(one(3, ""), `01-03T12`, `01-01T12`, 1), one(1, "")), true},
		"cut short":                     {whole(one(1, ""))[:60], false},
		"not JSON":                      {"history", false},
		"of another version":            {strings.Replace(whole(one(1, "")), `"version":1`, `"version":2`, 1), false},
		"a member nobody knows":         {whole(one(1, `,"name":"The television"`)), false},
		"a member of the file's":        {strings.Replace(whole(), `"version":1`, `"version":1,"owner":"x"`, 1), false},
		"an id of a device's own":       {whole(strings.Replace(one(1, ""), `0000000000000001`, `the-first-play`, 1)), false},
		"a device by its name":          {whole(strings.Replace(one(1, ""), aTelevision, `The television`, 1)), false},
		"no device":                     {whole(strings.Replace(one(1, ""), `"device":"`+aTelevision+`",`, ``, 1)), false},
		"a second outside its length":   {whole(strings.Replace(one(1, ""), `"position":10`, `"position":101`, 1)), false},
		"forgotten":                     {whole(strings.Replace(one(1, ""), `"state":"left","position":10,"length":100`, `"state":"forgotten"`, 1)), false},
		"a title that is none":          {whole(strings.Replace(one(1, ""), `tt0063301`, `../x`, 1)), false},
		"no moment it began":            {whole(strings.Replace(one(1, ""), `"began":"2030-01-01T12:00:00Z",`, ``, 1)), false},
		"heard of before it had begun":  {whole(strings.Replace(one(1, ""), `01-01T13`, `01-01T11`, 1)), false},
		"two of one id":                 {whole(one(3, ""), strings.Replace(one(1, ""), `0000000000000001`, `0000000000000003`, 1)), false},
		"the older first":               {whole(one(1, ""), one(3, "")), false},
		"two in one place of the order": {whole(strings.Replace(one(1, ""), `01-01T12`, `01-03T12`, 1), one(3, "")), false},
		"more than a profile has":       {whole(many...), false},
		"larger than is read":           {whole(one(1, "")) + strings.Repeat(" ", 1<<20), false},
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			folder := filepath.Join(dir, "people", "home")
			file := filepath.Join(folder, hexOf("everyone")+".history.json")
			if err := errors.Join(os.MkdirAll(folder, 0o700), os.WriteFile(file, []byte(c.text), 0o600)); err != nil {
				t.Fatal(err)
			}
			people := open(t, dir).People()
			got, err := people.History("", "everyone")
			if c.good {
				if err != nil {
					t.Fatalf("%v", err)
				}
				return
			}
			if !errors.Is(err, domain.ErrHistoryUnreadable) || len(got.Lines) != 0 {
				t.Fatalf("%+v %v", got, err)
			}
			if !strings.Contains(err.Error(), "home/"+hexOf("everyone")+".history.json") && !strings.Contains(err.Error(), `home\`+hexOf("everyone")+".history.json") {
				t.Errorf("the failure does not name the file: %v", err)
			}
			if left, _ := os.ReadFile(file); string(left) != c.text {
				t.Fatal("the file was changed by being read")
			}
			if err := people.SetHistoryAside("", "everyone"); err != nil {
				t.Fatal(err)
			}
			if aside, _ := os.ReadFile(file + ".unreadable"); string(aside) != c.text {
				t.Fatal("what was set aside is not what was there")
			}
			if none, err := people.History("", "everyone"); err != nil || len(none.Lines) != 0 {
				t.Fatalf("after it was set aside: %+v %v", none, err)
			}
		})
	}
}

// Nothing is written of a profile's history that would not be read again,
// and the most lines there may be, each as long as one may be, are written.
func TestAHistoryIsNeverWrittenLargerThanItIsRead(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	longest := domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt1234567890"}, Season: 9999, Episode: 99999}
	line := func(n int) domain.HistoryLine {
		began := since.Add(-time.Duration(n)*24*time.Hour + 123456789)
		one, err := domain.NewHistoryLine(fmt.Sprintf("%016x", 1<<60+n), longest, aTelevision, domain.StandsLeft, 172799.99999999997, domain.StandingLongest.Seconds(), began, began.Add(time.Hour))
		if err != nil {
			t.Fatal(err)
		}
		return one
	}
	var full domain.History
	for n := range domain.HistoryMost {
		full.Lines = append(full.Lines, line(n))
	}
	if err := people.KeepHistory("", "everyone", full); err != nil {
		t.Fatalf("the most lines there may be, each the longest: %v", err)
	}
	if kept, err := people.History("", "everyone"); err != nil || !reflect.DeepEqual(kept, full) {
		t.Fatalf("read again: %d lines, %v", len(kept.Lines), err)
	}
	// More than the acts would ever hand over.
	large := domain.History{Lines: slices.Clone(full.Lines)}
	for n := domain.HistoryMost; n < 3*domain.HistoryMost; n++ {
		large.Lines = append(large.Lines, line(n))
	}
	if err := people.KeepHistory("", "everyone", large); !errors.Is(err, domain.ErrRecordsFull) {
		t.Fatalf("a file larger than is read: %v", err)
	}
	if kept, err := people.History("", "everyone"); err != nil || len(kept.Lines) != domain.HistoryMost {
		t.Fatalf("what was kept before: %d lines, %v", len(kept.Lines), err)
	}
	if names := below(t, dir); len(names) != 1 {
		t.Fatalf("what a write that was refused left: %v", names)
	}
}

// A profile takes its history along, and a guest everything under them; a
// profile of which a history alone is kept is still somebody something is
// kept of.
func TestAProfileAndAGuestTakeTheirHistoryAlong(t *testing.T) {
	dir := t.TempDir()
	people := open(t, dir).People()
	for _, of := range theFive() {
		if err := people.KeepHistory(of.Guest, of.Profile, played(t, 2)); err != nil {
			t.Fatal(err)
		}
	}
	kept, err := people.StandingsKept()
	if err != nil || len(kept) != 5 {
		t.Fatalf("who a history is kept of: %v %v", kept, err)
	}
	// One that was set aside goes with its profile too.
	aside := filepath.Join(dir, "people", "home", hexOf("second")+".history.json.unreadable")
	if err := errors.Join(os.WriteFile(aside, []byte("x"), 0o600), people.RemoveHistory("", "second"), people.RemoveHistory("", "second")); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(aside); !errors.Is(err, os.ErrNotExist) {
		t.Fatal("what was set aside of a profile's history stayed when the profile went")
	}
	if err := people.RemoveStandingsUnder("ana"); err != nil {
		t.Fatal(err)
	}
	want := []string{hexOf("ion") + "/" + hexOf("everyone") + ".history.json", "home/" + hexOf("everyone") + ".history.json"}
	if got := below(t, dir); !slices.Equal(got, want) {
		t.Fatalf("what is left: %v", got)
	}
	// A profile's places stay when its history goes, and the other way.
	if err := errors.Join(people.KeepStandings("", "everyone", standings(t, film)), people.RemoveHistory("", "everyone")); err != nil {
		t.Fatal(err)
	}
	if got, err := people.Standings("", "everyone"); err != nil || len(got.All) != 1 {
		t.Fatalf("the places of a profile whose history went: %+v %v", got, err)
	}
	if err := errors.Join(people.KeepHistory("", "everyone", played(t, 1)), people.RemoveStandings("", "everyone")); err != nil {
		t.Fatal(err)
	}
	if got, err := people.History("", "everyone"); err != nil || len(got.Lines) != 1 {
		t.Fatalf("the history of a profile whose places went: %+v %v", got, err)
	}
}
