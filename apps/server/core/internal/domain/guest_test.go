package domain_test

import (
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// T5: a guest is let in until a day, and sees what they were given.

func TestAGuestsLastDayEndsTheMorningAfter(t *testing.T) {
	home := time.FixedZone("home", 2*60*60)
	now := time.Date(2030, 1, 1, 12, 0, 0, 0, home)
	until, err := domain.ReadLastDay("2030-01-06", now)
	if err != nil || !until.Equal(time.Date(2030, 1, 7, 4, 0, 0, 0, home)) {
		t.Fatalf("%v %v", until, err)
	}
	guest := domain.Guest{Until: until}
	if guest.LastDay(home) != "2030-01-06" {
		t.Fatalf("shown as %s", guest.LastDay(home))
	}
	if guest.Over(until.Add(-time.Second)) || !guest.Over(until) {
		t.Fatal("the last day does not end when it ends")
	}
	// Today is a last day, and a year ahead; yesterday, a day further off
	// and what is no day are not.
	for given, is := range map[string]bool{"2030-01-01": true, "2031-01-02": true, "2029-12-31": false, "2031-01-03": false,
		"": false, "2030-02-30": false, "06/01/2030": false, "9999-12-31": false} {
		if _, err := domain.ReadLastDay(given, now); errors.Is(err, domain.ErrNotALastDay) == is {
			t.Errorf("%q: %v", given, err)
		}
	}
}

func TestAGuestSeesOnlyWhatIsNamed(t *testing.T) {
	guest := domain.Guest{Plugins: []string{"media"}}
	if !guest.Sees("media") || guest.Sees("other") || guest.Sees(domain.CollectionName) || guest.Sees("") {
		t.Fatal("not what was given")
	}
	guest = domain.Guest{Collection: true}
	if !guest.Sees(domain.CollectionName) || guest.Sees("media") {
		t.Fatal("not the collection alone")
	}
}

func TestAGuestsName(t *testing.T) {
	if name, err := domain.ReadGuestName("  Ana-Maria și Ion "); err != nil || name != "Ana-Maria și Ion" {
		t.Fatalf("%q %v", name, err)
	}
	for _, given := range []string{"", "   ", "two\nlines", strings.Repeat("a", domain.GuestNameMaxCharacters+1), "a\u202eb", "\xff"} {
		if _, err := domain.ReadGuestName(given); !errors.Is(err, domain.ErrNotAGuestName) {
			t.Errorf("%q: %v", given, err)
		}
	}
}
