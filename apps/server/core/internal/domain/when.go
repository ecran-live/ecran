package domain

import (
	"time"
)

// When a thing was, or will be, as a person says it to somebody who reads
// it now: "today, 21:14", "yesterday", "Sunday", "19 December". The place is
// the reading moment's own: the server runs where the home is, so its
// clock's place is the home's. Both are handed in.

// SaidDay says the day of a moment, as it is said at now, where now is.
func SaidDay(moment, now time.Time) string {
	moment = moment.In(now.Location())
	switch apart := daysApart(moment, now); {
	case apart == 0:
		return "today"
	case apart == -1:
		return "yesterday"
	case apart == 1:
		return "tomorrow"
	case apart > -7 && apart < 7:
		// Within the week either way a day has a name; which way is said by
		// the sentence it stands in.
		return moment.Weekday().String()
	case moment.Year() == now.Year():
		return moment.Format("2 January")
	}
	return moment.Format("2 January 2006")
}

// SaidMoment says a moment with its hour, as it is said at now, where now
// is. An hour by the world's clock says so: it is the reader's own only
// where the machine was told no place.
func SaidMoment(moment, now time.Time) string {
	moment = moment.In(now.Location())
	hour := moment.Format("15:04")
	if name, offset := moment.Zone(); name == "UTC" && offset == 0 {
		hour += " UTC"
	}
	return SaidDay(moment, now) + ", " + hour
}

// SaidKeptDay says a day that is kept as a day and no more (the day a
// device was last used, a guest's last day), as it is said at now, where
// now is. What is no day is said as it is.
func SaidKeptDay(day string, now time.Time) string {
	moment, err := time.ParseInLocation(time.DateOnly, day, now.Location())
	if err != nil {
		return day
	}
	return SaidDay(moment, now)
}

// DaysLeft is how many days after today a guest's last day is, where now
// is: none on the last day itself, and less than none once it is over.
func (g Guest) DaysLeft(now time.Time) int {
	last, err := time.ParseInLocation(time.DateOnly, g.LastDay(now.Location()), now.Location())
	if err != nil {
		return -1
	}
	return daysApart(last, now)
}

// daysApart is how many days of the calendar the moment's day is after
// now's, both where now is: a day is not twenty-four hours where a clock is
// moved on or back.
func daysApart(moment, now time.Time) int {
	moment = moment.In(now.Location())
	a := time.Date(moment.Year(), moment.Month(), moment.Day(), 0, 0, 0, 0, time.UTC)
	b := time.Date(now.Year(), now.Month(), now.Day(), 0, 0, 0, 0, time.UTC)
	return int(a.Sub(b).Hours() / 24)
}
