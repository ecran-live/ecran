package domain

import (
	"strings"
	"unicode"
	"unicode/utf8"
)

// What a plugin says is somebody else's text. It reaches an app's screen and
// the owner's page as text and nothing else, one line of it, with an end.

// ReadLine is a line of somebody else's text as it is drawn. A space of any
// kind is a space; the line is trimmed, and cut at most characters, the cut
// marked with an ellipsis. It is refused (false) when it is empty, is not
// UTF-8, is longer than can be meant for a line of that length, or holds
// anything that is not drawn: a line's end or a control character (neither
// is printed), a character that only steers the text (a change of
// direction, a joiner of no width).
func ReadLine(given string, most int) (string, bool) {
	if !utf8.ValidString(given) || len(given) > 16*most {
		return "", false
	}
	var line strings.Builder
	for _, r := range given {
		switch {
		case unicode.Is(unicode.Zs, r):
			line.WriteRune(' ')
		case unicode.IsPrint(r):
			line.WriteRune(r)
		default:
			return "", false
		}
	}
	text := strings.TrimSpace(line.String())
	if text == "" {
		return "", false
	}
	if utf8.RuneCountInString(text) > most {
		runes := []rune(text)
		text = strings.TrimSpace(string(runes[:most-1])) + "…"
	}
	return text, true
}

// ReadName is a line of somebody else's text that names a thing and is not
// cut: a file's name. One that is longer than most is refused.
func ReadName(given string, most int) (string, bool) {
	if utf8.RuneCountInString(given) > most {
		return "", false
	}
	return ReadLine(given, most)
}
