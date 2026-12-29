package domain_test

import (
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// A profile is what a device said, and a device may be anybody's: every
// part of it is held to what a profile is before it is kept, drawn on the
// owner's page or handed to another device.
func TestAProfileIsHeldToItsBounds(t *testing.T) {
	good := func(id, name string, colour int, picture string) {
		t.Helper()
		profile, err := domain.ReadProfile(id, name, colour, picture)
		if err != nil || profile.ID != id || profile.Name != name || profile.Colour != colour || profile.Picture != picture {
			t.Errorf("%q %q %d %q: %+v %v", id, name, colour, picture, profile, err)
		}
	}
	good("everyone", "Everyone", 0, "")
	good("3F2504E0-4F89-41D3-9A0C-0305E82C3301", "Ana", domain.ProfileColours-1, "fox")
	good("a_b-9", "Ana Maria", 2, "night-owl2")
	good("x", strings.Repeat("ș", domain.ProfileNameMaxCharacters), 1, "")
	good("x", "Ana \U0001F468\u200d\U0001F469\u200d\U0001F467", 1, "")

	for name, said := range map[string]struct {
		id, name string
		colour   int
		picture  string
	}{
		"no id":                      {"", "Ana", 0, ""},
		"an id too long":             {strings.Repeat("a", 37), "Ana", 0, ""},
		"an id with a slash":         {"every/one", "Ana", 0, ""},
		"an id with a dot":           {"..", "Ana", 0, ""},
		"an id with a space":         {"every one", "Ana", 0, ""},
		"no name":                    {"everyone", "", 0, ""},
		"a name of spaces":           {"everyone", "   ", 0, ""},
		"a name that begins spaced":  {"everyone", " Ana", 0, ""},
		"a name that ends spaced":    {"everyone", "Ana ", 0, ""},
		"a name too long":            {"everyone", strings.Repeat("a", domain.ProfileNameMaxCharacters+1), 0, ""},
		"a name of two lines":        {"everyone", "Ana\nMaria", 0, ""},
		"a name with a tab":          {"everyone", "Ana\tMaria", 0, ""},
		"a name that is not text":    {"everyone", "Ana\xff", 0, ""},
		"a name with what is unseen": {"everyone", "Ana\u200b", 0, ""},
		"a colour below":             {"everyone", "Ana", -1, ""},
		"a colour there is none of":  {"everyone", "Ana", domain.ProfileColours, ""},
		"a picture with a capital":   {"everyone", "Ana", 0, "Fox"},
		"a picture that is a path":   {"everyone", "Ana", 0, "../fox"},
		"a picture begun by a digit": {"everyone", "Ana", 0, "9lives"},
		"a picture too long":         {"everyone", "Ana", 0, strings.Repeat("a", 33)},
	} {
		if _, err := domain.ReadProfile(said.id, said.name, said.colour, said.picture); !errors.Is(err, domain.ErrNotAProfile) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

// Two names are one where only their capitals differ: a home has no two
// people of one name.
func TestCapitalsDoNotTellTwoNamesApart(t *testing.T) {
	if !domain.SameProfileName("Ana", "ANA") || !domain.SameProfileName("Știu", "știu") {
		t.Error("two names that differ in their capitals alone were told apart")
	}
	if domain.SameProfileName("Ana", "Anna") || domain.SameProfileName("Ana", "Ana ") {
		t.Error("two names were taken for one")
	}
}

// What is kept of a guest stays for a time after their last day, and no
// longer.
func TestWhatIsKeptOfAGuestStaysItsTimeAfterTheirLastDay(t *testing.T) {
	until := time.Date(2030, 1, 7, 4, 0, 0, 0, time.UTC)
	guest := domain.Guest{Until: until}
	for moment, gone := range map[time.Time]bool{
		until.Add(-time.Hour): false,
		until:                 false,
		until.Add(domain.KeptAfterLastDay - time.Second):  false,
		until.Add(domain.KeptAfterLastDay):                true,
		until.Add(domain.KeptAfterLastDay + 24*time.Hour): true,
	} {
		if guest.KeptNoLonger(moment) != gone {
			t.Errorf("at %s: gone %v", moment, !gone)
		}
	}
	if day := guest.KeptUntil(time.UTC); day != "2030-02-06" {
		t.Errorf("kept until %s", day)
	}
}
