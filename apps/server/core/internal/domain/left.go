package domain

import "fmt"

// What is not what it should be in a plugin's rows is left out, and the rest
// is taken. Of a file plugin's answer its owner is told what was left out
// and why: whoever wrote the file was not there when it ran, and cannot mend
// what nobody names.
//
// Each is said in the server's own words, with numbers and nothing else of
// the file's: which row, counted from the first, and how many titles.

// LeftOutMost is the most that is listed of what one answer had left out;
// past it, one line says that there is more.
const LeftOutMost = 24

// LeftWhy is why something was left out of a file's answer.
type LeftWhy int

const (
	// LeftRowsPastMost: rows after MaxRows.
	LeftRowsPastMost LeftWhy = iota + 1
	// LeftRowID: a row whose id is not a row's id.
	LeftRowID
	// LeftRowName: a row whose name is not a line of text.
	LeftRowName
	// LeftRowTwice: a row whose id a row before it has.
	LeftRowTwice
	// LeftTitlesPastMost: a row's titles after MaxRowTitles.
	LeftTitlesPastMost
	// LeftTitleKind: titles whose kind is none.
	LeftTitleKind
	// LeftTitleIMDb: titles without an IMDb id.
	LeftTitleIMDb
	// LeftTitleName: titles whose name is not a line of text.
	LeftTitleName
	// LeftTitleYear: titles whose year is none.
	LeftTitleYear
	// LeftMore: more was left out than is listed.
	LeftMore
)

// LeftOut is one thing that was left out of a file's answer as it was read.
type LeftOut struct {
	Why LeftWhy
	// Row is which row of the answer it is, or is in, the first being 1; 0
	// where it is no one row.
	Row int
	// Count is how many: titles of the row, or rows.
	Count int
}

// String says it, as a line of the server's own.
func (l LeftOut) String() string {
	titles := fmt.Sprintf("%d titles", l.Count)
	if l.Count == 1 {
		titles = "1 title"
	}
	switch l.Why {
	case LeftRowsPastMost:
		return fmt.Sprintf("%d rows were left out, those after the %d that were taken: an answer has at most %d rows", l.Count, MaxRows, MaxRows)
	case LeftRowID:
		return fmt.Sprintf("row %d was left out: its id is not 1 to %d small letters, digits and dashes, beginning with a letter or a digit", l.Row, rowIDMost)
	case LeftRowName:
		return fmt.Sprintf("row %d was left out: its name is not one line of text (a name over %d characters is cut)", l.Row, RowNameMost)
	case LeftRowTwice:
		return fmt.Sprintf("row %d was left out: a row before it has the same id", l.Row)
	case LeftTitlesPastMost:
		return fmt.Sprintf("row %d: %s were left out, those after the %d that were taken: a row has at most %d titles", l.Row, titles, MaxRowTitles, MaxRowTitles)
	case LeftTitleKind:
		return fmt.Sprintf(`row %d: %s were left out for a kind that is neither "movie" nor "series"`, l.Row, titles)
	case LeftTitleIMDb:
		return fmt.Sprintf(`row %d: %s were left out for having no IMDb id: a title has ids: { imdb: "tt0000001" }, tt and 7 to 10 digits`, l.Row, titles)
	case LeftTitleName:
		return fmt.Sprintf("row %d: %s were left out for a name that is not one line of text: leave a name out where there is none", l.Row, titles)
	case LeftTitleYear:
		return fmt.Sprintf("row %d: %s were left out for a year that is not a whole number from %d to %d: leave a year out where there is none", l.Row, titles, minYear, maxYear)
	case LeftMore:
		return "and more was left out than is listed here"
	}
	return "something was left out"
}

// Left gathers what is left out of one answer: a count for each row and
// reason, in the order they were first met, and at most LeftOutMost of them.
type Left struct {
	out  []LeftOut
	more bool
}

// Out notes one thing left out: a row, or one title of a row.
func (l *Left) Out(why LeftWhy, row int) { l.Many(why, row, 1) }

// Many notes so many left out at once.
func (l *Left) Many(why LeftWhy, row, count int) {
	if l == nil || count <= 0 {
		return
	}
	for at := range l.out {
		if l.out[at].Why == why && l.out[at].Row == row {
			l.out[at].Count += count
			return
		}
	}
	if len(l.out) == LeftOutMost {
		l.more = true
		return
	}
	l.out = append(l.out, LeftOut{Why: why, Row: row, Count: count})
}

// All is what was noted, with a last line where there was more.
func (l *Left) All() []LeftOut {
	if l == nil || len(l.out) == 0 {
		return nil
	}
	all := append([]LeftOut(nil), l.out...)
	if l.more {
		all = append(all, LeftOut{Why: LeftMore})
	}
	return all
}
