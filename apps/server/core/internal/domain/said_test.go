package domain_test

import (
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// What a file said is shown as lines that are drawn: every way a line ends
// ends one, a space of any kind is a space, and what is not drawn is a mark
// that is.
func TestWhatAFileSaidIsHeldToWhatIsDrawn(t *testing.T) {
	lines, more := domain.SaidLines("Error: one\r\n    at rows (file:5:14)\rthree\u2028four\u2029five\u0085six\vseven\feight\n\n\n")
	if want := []string{"Error: one", "    at rows (file:5:14)", "three", "four", "five", "six", "seven", "eight"}; !slices.Equal(lines, want) || more != 0 {
		t.Errorf("the lines of what a file said are %q, and %d more", lines, more)
	}
	// A line in the middle that is empty stays: a line's number is a place.
	if lines, _ := domain.SaidLines("one\n\nthree"); !slices.Equal(lines, []string{"one", "", "three"}) {
		t.Errorf("an empty line in the middle: %q", lines)
	}
	for said, want := range map[string]string{
		"a\tb\u00a0c\u3000d":             "a b c d",   // spaces of every kind
		"seen\u202enot\u202c":            "seen?not?", // a change of direction
		"zero\u200bwidth\u200djoin":      "zero?width?join",
		"bell\x07 escape\x1b[31m":        "bell? escape?[31m",
		"a tag\U000e0041":                "a tag?",
		"no byte order mark\ufeff":       "no byte order mark?",
		"Seven Samurai, 七人の侍, și altele": "Seven Samurai, 七人の侍, și altele",
	} {
		if lines, _ := domain.SaidLines(said); len(lines) != 1 || lines[0] != want {
			t.Errorf("%q is shown as %q, not %q", said, lines, want)
		}
	}
	if lines, more := domain.SaidLines(""); lines != nil || more != 0 {
		t.Errorf("nothing said is %q", lines)
	}
	if lines, more := domain.SaidLines("\n\n"); lines != nil || more != 0 {
		t.Errorf("empty lines alone are %q", lines)
	}
	lines, more = domain.SaidLines(strings.Repeat("a line\n", domain.SaidLinesMost+3))
	if len(lines) != domain.SaidLinesMost || more != 3 {
		t.Errorf("more lines than are shown: %d, and %d more", len(lines), more)
	}
}
