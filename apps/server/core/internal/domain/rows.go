package domain

// Rows are lists of titles for an app's first screen. A title in a row is
// named by its ids, with its name and its year as words to draw while the
// app's catalogue is asked for the rest. A row holds no address: no picture,
// no link.

const (
	// MaxRows is the most rows taken of one plugin's answer.
	MaxRows = 20
	// MaxRowTitles is the most titles taken of one row.
	MaxRowTitles = 100
	// RowNameMost and TitleNameMost are the most characters of a row's
	// name and of a title's.
	RowNameMost   = 60
	TitleNameMost = 200
	// rowIDMost is the most characters of a row's id.
	rowIDMost = 32
	// The years a title may be of.
	minYear = 1870
	maxYear = 2999
)

// Row is one list.
type Row struct {
	// ID is the row's, as its plugin names it; an app is told it after the
	// plugin's name ("media/new"), so that two plugins' rows never share one.
	ID     string
	Name   string
	Titles []RowTitle
}

// RowTitle is one title of a row.
type RowTitle struct {
	Title
	// Name and Year are words to draw, where the plugin says them.
	Name string
	Year int
	// Here is whether there is something to play of it, where that is known.
	Here *bool
}

// ReadRowID is a row's id as its plugin names it: small letters, digits and
// dashes, beginning with a letter or a digit.
func ReadRowID(given string) (string, bool) {
	if len(given) < 1 || len(given) > rowIDMost || given[0] == '-' {
		return "", false
	}
	for _, r := range given {
		if (r < 'a' || r > 'z') && (r < '0' || r > '9') && r != '-' {
			return "", false
		}
	}
	return given, true
}

// ReadYear is a title's year, and whether it is one.
func ReadYear(given int) bool { return given >= minYear && given <= maxYear }
