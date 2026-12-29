package domain

import (
	"strings"
	"unicode"
)

// What a file said as it failed is somebody else's text: the file's own
// words, and a site's where the file put what it was answered into them.
// Its owner pastes it back to whoever wrote the file, mostly unread. So it
// is held to what is drawn before it is shown: lines, each of characters
// that are seen, and no more of them than a person looks through.

const (
	// SaidLinesMost is the most lines shown of what a file said.
	SaidLinesMost = 40
	// SaidNotDrawn stands where a character was that is not drawn.
	SaidNotDrawn = '?'
)

// SaidLines is what a file said, as the lines that are shown of it, and how
// many lines more it had. A line ends at a line feed, at a carriage return
// and at each of the other characters that end one; a space of any kind and
// a tab are a space; whatever else is not drawn (a control character, a
// change of direction, a joiner of no width) is SaidNotDrawn. Empty lines at
// its end are none.
func SaidLines(said string) (lines []string, more int) {
	said = strings.NewReplacer("\r\n", "\n", "\r", "\n", "\u0085", "\n", "\u2028", "\n", "\u2029", "\n", "\v", "\n", "\f", "\n").Replace(said)
	said = strings.TrimRight(said, "\n")
	if said == "" {
		return nil, 0
	}
	for line := range strings.SplitSeq(said, "\n") {
		if len(lines) == SaidLinesMost {
			more++
			continue
		}
		lines = append(lines, strings.Map(func(r rune) rune {
			switch {
			case r == '\t' || unicode.Is(unicode.Zs, r):
				return ' '
			case unicode.IsPrint(r):
				return r
			}
			return SaidNotDrawn
		}, line))
	}
	return lines, more
}
