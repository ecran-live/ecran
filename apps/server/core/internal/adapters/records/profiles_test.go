package records_test

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
)

func profile(guest, id, name string) domain.Profile {
	return domain.Profile{ID: id, Guest: guest, Name: name, Colour: 2, Picture: "fox", Since: since}
}

func names(profiles []domain.Profile) string {
	var said []string
	for _, p := range profiles {
		said = append(said, p.Name)
	}
	return strings.Join(said, ",")
}

// The profiles outlive the server, each under whose it is: the home's
// apart from a guest's, and one guest's apart from another's, though every
// device calls its first profile by the same id.
func TestTheProfilesOutliveTheServerEachUnderWhoseItIs(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if err := errors.Join(f.AddGuest(guest("ana")), f.AddGuest(guest("ion")),
		f.KeepProfile(profile("ana", "everyone", "Their own")),
		f.KeepProfile(profile("", "everyone", "Everyone")),
		f.KeepProfile(profile("", "second", "Maria")),
		f.KeepProfile(profile("ion", "everyone", "Ion's")),
	); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir)
	if home := again.Profiles(""); names(home) != "Everyone,Maria" || !reflect.DeepEqual(home[0], profile("", "everyone", "Everyone")) {
		t.Fatalf("the home's: %+v", home)
	}
	if got := names(again.Profiles("ana")) + "/" + names(again.Profiles("ion")) + "/" + names(again.Profiles("nobody")); got != "Their own/Ion's/" {
		t.Fatalf("the guests': %s", got)
	}
	if all := names(again.AllProfiles()); all != "Everyone,Maria,Their own,Ion's" {
		t.Fatalf("everybody's, the home's first: %s", all)
	}
}

// A profile said again is the same profile: what it is called and how it is
// drawn changes, when it was first kept does not, and one said as it is
// writes nothing.
func TestAProfileSaidAgainIsKeptOnce(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if err := f.KeepProfile(profile("", "second", "Maria")); err != nil {
		t.Fatal(err)
	}
	renamed := profile("", "second", "Mara")
	renamed.Colour, renamed.Picture, renamed.Since = 4, "", since.Add(48*60*60*1e9)
	if err := f.KeepProfile(renamed); err != nil {
		t.Fatal(err)
	}
	kept := f.Profiles("")
	if len(kept) != 1 || kept[0].Name != "Mara" || kept[0].Colour != 4 || kept[0].Picture != "" || !kept[0].Since.Equal(since) {
		t.Fatalf("kept: %+v", kept)
	}
	before, _ := os.Stat(filepath.Join(dir, "records.json"))
	written, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if err := f.KeepProfile(renamed); err != nil {
		t.Fatal(err)
	}
	after, _ := os.Stat(filepath.Join(dir, "records.json"))
	again, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !os.SameFile(before, after) || string(written) != string(again) {
		t.Fatal("a profile said as it is kept wrote the records anew")
	}
}

// A home, and a guest, has so many profiles and no two of one name. What
// one of them has does not count against another.
func TestAHomeAndAGuestHaveSoManyProfilesAndNoTwoOfOneName(t *testing.T) {
	f := open(t, t.TempDir())
	if err := f.AddGuest(guest("ana")); err != nil {
		t.Fatal(err)
	}
	for _, whose := range []string{"", "ana"} {
		for i := range domain.ProfilesMost {
			if err := f.KeepProfile(profile(whose, fmt.Sprint("p", i), fmt.Sprint("Person ", i))); err != nil {
				t.Fatalf("%q, the %d.: %v", whose, i, err)
			}
		}
		if err := f.KeepProfile(profile(whose, "one-more", "One more")); !errors.Is(err, domain.ErrTooManyProfiles) {
			t.Errorf("%q, one more: %v", whose, err)
		}
		// One that is there is changed still, but not to another's name.
		if err := f.KeepProfile(profile(whose, "p0", "Somebody else")); err != nil {
			t.Errorf("%q, changed at the most: %v", whose, err)
		}
		if err := f.KeepProfile(profile(whose, "p0", "PERSON 1")); !errors.Is(err, domain.ErrProfileNameTaken) {
			t.Errorf("%q, another's name: %v", whose, err)
		}
		if err := f.KeepProfile(profile(whose, "p1", "PERSON 1")); err != nil {
			t.Errorf("%q, its own name in capitals: %v", whose, err)
		}
	}
	if err := f.KeepProfile(profile("nobody", "p0", "Person")); !errors.Is(err, domain.ErrNoSuchGuest) {
		t.Errorf("under a guest there is none of: %v", err)
	}
}

// A profile is taken out among those of whose it is said to be, and no
// other: the same id under somebody else stays.
func TestAProfileIsTakenOutUnderWhoseItIsAlone(t *testing.T) {
	f := open(t, t.TempDir())
	if err := errors.Join(f.AddGuest(guest("ana")), f.KeepProfile(profile("", "everyone", "Everyone")), f.KeepProfile(profile("ana", "everyone", "Theirs"))); err != nil {
		t.Fatal(err)
	}
	if had, err := f.RemoveProfile("ana", "everyone"); !had || err != nil {
		t.Fatalf("%v %v", had, err)
	}
	if had, err := f.RemoveProfile("ana", "everyone"); had || err != nil {
		t.Fatalf("twice: %v %v", had, err)
	}
	if home := f.Profiles(""); names(home) != "Everyone" {
		t.Fatalf("the home's: %+v", home)
	}
}

// A guest who is taken back takes their profiles with them in the same
// step, and nobody else's; and what stayed its time is taken out whole.
func TestAGuestsProfilesGoWithTheGuest(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if err := errors.Join(f.AddGuest(guest("ana")), f.AddGuest(guest("ion")),
		f.KeepProfile(profile("", "everyone", "Everyone")), f.KeepProfile(profile("ana", "everyone", "Ana's")),
		f.KeepProfile(profile("ana", "second", "Ana's other")), f.KeepProfile(profile("ion", "everyone", "Ion's")),
	); err != nil {
		t.Fatal(err)
	}
	if err := f.RemoveGuest("ana"); err != nil {
		t.Fatal(err)
	}
	if all := names(f.AllProfiles()); all != "Everyone,Ion's" {
		t.Fatalf("after the guest was taken back: %s", all)
	}
	if err := f.RemoveProfilesOf("ion"); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir)
	if all := names(again.AllProfiles()); all != "Everyone" {
		t.Fatalf("read back: %s", all)
	}
	if _, has := again.Guest("ion"); !has {
		t.Fatal("the guest went with what was kept of them")
	}
}

// A profile under a guest there is none of would be somebody's that nobody
// can take back, and one that is not as a device may say one would be drawn
// on the owner's page: a file that has either is refused whole.
func TestProfilesThatCannotBeAreARefusal(t *testing.T) {
	const ana = `{"id":"ana","name":"Ana","since":"2030-01-01T00:00:00Z","until":"2030-02-01T00:00:00Z"}`
	one := func(guest, id, name string) string {
		if guest != "" {
			guest = `"guest":"` + guest + `",`
		}
		return `{"id":"` + id + `",` + guest + `"name":"` + name + `","colour":1,"since":"2030-01-01T00:00:00Z"}`
	}
	var seven []string
	for i := range domain.ProfilesMost + 1 {
		seven = append(seven, one("", fmt.Sprint("p", i), fmt.Sprint("Person ", i)))
	}
	for name, c := range map[string]struct {
		body string
		good bool
	}{
		"the home's and a guest's":       {`"guests":[` + ana + `],"profiles":[` + one("", "everyone", "Everyone") + `,` + one("ana", "everyone", "Everyone") + `]`, true},
		"one under nobody":               {`"profiles":[` + one("ana", "everyone", "Everyone") + `]`, false},
		"two with one id":                {`"profiles":[` + one("", "everyone", "Everyone") + `,` + one("", "everyone", "Another") + `]`, false},
		"two with one name":              {`"profiles":[` + one("", "everyone", "Everyone") + `,` + one("", "second", "EVERYONE") + `]`, false},
		"more than a home has":           {`"profiles":[` + strings.Join(seven, ",") + `]`, false},
		"a name of two lines":            {`"profiles":[` + one("", "everyone", `Every\none`) + `]`, false},
		"an id that is a path":           {`"profiles":[` + one("", "../everyone", "Everyone") + `]`, false},
		"a colour there is none of":      {`"profiles":[` + strings.Replace(one("", "everyone", "Everyone"), `"colour":1`, `"colour":9`, 1) + `]`, false},
		"a member the server knows not":  {`"profiles":[` + strings.Replace(one("", "everyone", "Everyone"), `"colour":1`, `"colour":1,"watched":[]`, 1) + `]`, false},
		"a picture that is no such name": {`"profiles":[` + strings.Replace(one("", "everyone", "Everyone"), `"colour":1`, `"colour":1,"picture":"A Fox"`, 1) + `]`, false},
	} {
		dir := t.TempDir()
		os.WriteFile(filepath.Join(dir, "records.json"), []byte(`{"version":1,`+c.body+`}`), 0o600)
		f, err := records.Open(dir)
		if c.good != (err == nil) || !c.good && !errors.Is(err, records.ErrUnreadable) {
			t.Errorf("%s: %v", name, err)
		}
		if err == nil {
			f.Close()
		}
	}
}
