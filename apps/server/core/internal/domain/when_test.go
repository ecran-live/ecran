package domain_test

import (
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// A time is said as a person says it, where the server is: the day by its
// name while it is near, and the hour by the home's clock.
func TestATimeIsSaidAsAPersonSaysItWhereTheServerIs(t *testing.T) {
	home := time.FixedZone("home", 2*3600)
	now := time.Date(2030, 3, 14, 0, 30, 0, 0, home) // a Thursday, half an hour old
	for _, c := range []struct {
		moment     time.Time
		day, whole string
	}{
		// The same moment is yesterday by the world's clock, and today at home.
		{time.Date(2030, 3, 13, 22, 10, 0, 0, time.UTC), "today", "today, 00:10"},
		{time.Date(2030, 3, 13, 21, 14, 0, 0, home), "yesterday", "yesterday, 21:14"},
		{time.Date(2030, 3, 15, 4, 0, 0, 0, home), "tomorrow", "tomorrow, 04:00"},
		{time.Date(2030, 3, 10, 9, 5, 0, 0, home), "Sunday", "Sunday, 09:05"},
		// A Saturday night by the world's clock is Sunday at home.
		{time.Date(2030, 3, 9, 23, 0, 0, 0, time.UTC), "Sunday", "Sunday, 01:00"},
		{time.Date(2030, 3, 20, 9, 5, 0, 0, home), "Wednesday", "Wednesday, 09:05"},
		{time.Date(2030, 3, 7, 9, 5, 0, 0, home), "7 March", "7 March, 09:05"},
		{time.Date(2030, 3, 21, 9, 5, 0, 0, home), "21 March", "21 March, 09:05"},
		{time.Date(2029, 12, 19, 9, 5, 0, 0, home), "19 December 2029", "19 December 2029, 09:05"},
	} {
		if got := domain.SaidDay(c.moment, now); got != c.day {
			t.Errorf("the day of %v is said %q, not %q", c.moment, got, c.day)
		}
		if got := domain.SaidMoment(c.moment, now); got != c.whole {
			t.Errorf("%v is said %q, not %q", c.moment, got, c.whole)
		}
	}

	// A machine that was told no place says so beside an hour, and beside
	// nothing else.
	world := now.UTC()
	if got := domain.SaidMoment(world.Add(-time.Hour), world); got != "today, 21:30 UTC" {
		t.Errorf("an hour by the world's clock is said %q", got)
	}
	if got := domain.SaidDay(world.Add(-time.Hour), world); got != "today" {
		t.Errorf("a day by the world's clock is said %q", got)
	}

	// A day that is kept as a day is said the same way, and what is no day
	// as it is.
	for day, said := range map[string]string{"2030-03-14": "today", "2030-03-13": "yesterday", "2030-03-09": "Saturday", "2030-01-05": "5 January", "2031-01-05": "5 January 2031", "soon": "soon"} {
		if got := domain.SaidKeptDay(day, now); got != said {
			t.Errorf("the day %s is said %q, not %q", day, got, said)
		}
	}

	// A day in which a clock is moved on is one day.
	if place, err := time.LoadLocation("Europe/Paris"); err == nil {
		after := time.Date(2030, 3, 31, 12, 0, 0, 0, place)
		if got := domain.SaidDay(time.Date(2030, 3, 30, 23, 30, 0, 0, place), after); got != "yesterday" {
			t.Errorf("the day before a clock is moved on is said %q", got)
		}
	}
}

// The days a guest has left are counted where the server is: none on their
// last day, and less than none after it.
func TestAGuestsDaysLeftAreCountedWhereTheServerIs(t *testing.T) {
	home := time.FixedZone("home", 2*3600)
	now := time.Date(2030, 3, 14, 23, 0, 0, 0, home)
	until, err := domain.ReadLastDay("2030-03-17", now)
	if err != nil {
		t.Fatal(err)
	}
	guest := domain.Guest{Until: until}
	for moment, left := range map[time.Time]int{
		now: 3,
		time.Date(2030, 3, 17, 0, 10, 0, 0, home): 0,
		// Their last day ends in the morning after it: until then it is over
		// by a day, and they are still let in.
		time.Date(2030, 3, 18, 2, 0, 0, 0, home):  -1,
		time.Date(2030, 3, 20, 12, 0, 0, 0, home): -3,
	} {
		if got := guest.DaysLeft(moment); got != left {
			t.Errorf("at %v a guest until %v has %d days left, not %d", moment, until, got, left)
		}
	}
}
