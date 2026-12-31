// Package piece is everything of the app that is not a call of Windows' own:
// what a line of the server's means, how the server stands, what the menu
// then says, which address is opened, where things are, and what an install
// writes. It is the same on every system, and is tested on every system.
package piece

import "strings"

// Kind is what a line of the server's is to the app.
type Kind int

const (
	// Other is anything else.
	Other Kind = iota
	// Word is a first start's word. It is in this kind and nowhere else.
	Word
	// OpensAt is where a browser on this machine opens the server.
	OpensAt
	// Listens is that the server listens: it runs.
	Listens
	// Newer is that a newer version of the server is out.
	Newer
	// Mends is that a version is out which mends a fault of security in the
	// one that runs.
	Mends
	// Refused is that the server did not start, and why.
	Refused
)

// Said is a line the server wrote, as the app understands it. The sentences
// are the server's own (apps/server/core/cmd/ecran-server/testdata/said, which
// the server's tests hold to what it writes and this package's tests read).
type Said struct {
	Kind Kind
	// Text is the word, the address, the version or the reason.
	Text string
}

// Line is one line of the server's, with what of it may be kept for its
// owner to read later. A first start's word is never in Written.
type Line struct {
	Said    Said
	Written string
}

const (
	// LineMost is how many bytes of a line are read; the rest of it is
	// passed over.
	LineMost = 4096
	// WordWritten stands in a word's place in what is kept.
	WordWritten = "    (the word: handed to the browser, and kept nowhere)"
)

// Reading reads what the server writes, as its bytes come.
type Reading struct {
	held      []byte
	cut       bool
	wordComes bool
}

// Take is given the next bytes, and gives the lines they end.
func (r *Reading) Take(bytes []byte) []Line {
	var lines []Line
	for _, b := range bytes {
		switch {
		case b == '\n':
			lines = append(lines, r.read(string(r.held), r.cut))
			r.held = r.held[:0]
			r.cut = false
		case len(r.held) < LineMost:
			r.held = append(r.held, b)
		default:
			r.cut = true
		}
	}
	return lines
}

func (r *Reading) read(whole string, cut bool) Line {
	line := strings.TrimSuffix(whole, "\r")
	// The word is the first line after the sentence that asks for it that
	// is not empty, set in, alone. Whatever stands there is not kept, a
	// word or not.
	if r.wordComes {
		if line == "" {
			return Line{Written: line}
		}
		r.wordComes = false
		bare := strings.Trim(line, " \t")
		if !cut && strings.HasPrefix(line, "    ") && CouldBeAWord(bare) {
			return Line{Said: Said{Word, bare}, Written: WordWritten}
		}
		return Line{Written: WordWritten}
	}
	if cut {
		return Line{Written: line}
	}
	if strings.HasSuffix(line, "type this word:") {
		r.wordComes = true
		return Line{Written: line}
	}
	if rest, ok := strings.CutPrefix(line, "On this machine, open it at "); ok {
		if here, ok := Local(rest); ok {
			return Line{Said: Said{OpensAt, here}, Written: line}
		}
	}
	if why, ok := strings.CutPrefix(line, "ecran-server: "); ok && why != "" {
		return Line{Said: Said{Refused, why}, Written: line}
	}
	if rest, ok := unstamped(line); ok {
		words := strings.Split(rest, " ")
		if len(words) == 5 && words[0] == "ecran-server" && words[2] == "listens" && words[3] == "on" {
			return Line{Said: Said{Kind: Listens}, Written: line}
		}
		// "version 0.2.0 of the server is out; this one is 0.1.0"
		if len(words) == 11 && words[0] == "version" && isVersion(words[1]) && strings.Join(words[2:7], " ") == "of the server is out;" {
			return Line{Said: Said{Newer, words[1]}, Written: line}
		}
		// "version 0.2.1 of the server is out, a security fix; this one is 0.2.0"
		if len(words) == 14 && words[0] == "version" && isVersion(words[1]) && strings.Join(words[2:10], " ") == "of the server is out, a security fix;" {
			return Line{Said: Said{Mends, words[1]}, Written: line}
		}
	}
	return Line{Written: line}
}

// CouldBeAWord says whether a text is a word as the server writes one:
// capital letters, digits and dashes, 16 to 64 of them.
func CouldBeAWord(text string) bool {
	if len(text) < 16 || len(text) > 64 {
		return false
	}
	for i := 0; i < len(text); i++ {
		c := text[i]
		if !(c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-') {
			return false
		}
	}
	return true
}

// isVersion says whether a text is a version as the server writes one: three
// numbers, and of a beta "-beta." and its own number after them.
func isVersion(text string) bool {
	isNumber := func(part string) bool {
		if part == "" || len(part) > 5 {
			return false
		}
		for i := 0; i < len(part); i++ {
			if part[i] < '0' || part[i] > '9' {
				return false
			}
		}
		return true
	}
	numbers, beta, isBeta := strings.Cut(text, "-beta.")
	if isBeta && !isNumber(beta) {
		return false
	}
	parts := strings.Split(numbers, ".")
	if len(parts) != 3 {
		return false
	}
	for _, part := range parts {
		if !isNumber(part) {
			return false
		}
	}
	return true
}

// unstamped is a line of the server's log without its day and time
// ("2026/01/31 12:00:00 "), or nothing where it has none.
func unstamped(line string) (string, bool) {
	const shape = "dddd/dd/dd dd:dd:dd "
	if len(line) <= len(shape) {
		return "", false
	}
	for i := 0; i < len(shape); i++ {
		if shape[i] == 'd' {
			if line[i] < '0' || line[i] > '9' {
				return "", false
			}
		} else if line[i] != shape[i] {
			return "", false
		}
	}
	return line[len(shape):], true
}
