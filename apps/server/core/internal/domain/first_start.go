package domain

import (
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base32"
	"strings"
	"sync"
	"time"
)

const (
	// FirstStartLife is how long the first start's word is taken.
	FirstStartLife = 10 * time.Minute
	// FirstStartTries is how many wrong words are heard before it closes.
	FirstStartTries = 10
	// firstStartBytes is the word's size before it is written out: 160 bits.
	firstStartBytes = 20
	// firstStartMaxInput bounds what is read of a word somebody sends.
	firstStartMaxInput = 128
	// firstStartShown bounds a word that came with the page's address and
	// is written into its field: a word as it is written, 39 characters,
	// and room for one typed with more dashes.
	firstStartShown = 64
)

// FirstStart is the one way a server without an owner gets one: a long word,
// shown once where only whoever started the server sees it. It is taken for
// some minutes and some tries, and then not until the server starts again.
type FirstStart struct {
	mu     sync.Mutex
	word   [sha256.Size]byte
	opened time.Time
	tries  int
	closed bool
}

// NewFirstStart opens a first start and gives its word, to be shown once.
func NewFirstStart(random Random, now time.Time) (*FirstStart, string, error) {
	raw, err := random.Bytes(firstStartBytes)
	if err != nil {
		return nil, "", err
	}
	plain := base32.StdEncoding.WithPadding(base32.NoPadding).EncodeToString(raw)
	return &FirstStart{word: sha256.Sum256([]byte(plain)), opened: now}, group(plain, 4), nil
}

// Open says whether a word would still be heard.
func (f *FirstStart) Open(now time.Time) bool {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.open(now)
}

func (f *FirstStart) open(now time.Time) bool {
	return !f.closed && f.tries < FirstStartTries && now.Sub(f.opened) < FirstStartLife
}

// Try hears a word. A wrong one is counted; the right one is not used up
// here: Close is called once the owner is kept.
func (f *FirstStart) Try(word string, now time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if !f.open(now) {
		return ErrFirstStartClosed
	}
	if len(word) > firstStartMaxInput {
		f.tries++
		return ErrWrongWord
	}
	given := sha256.Sum256([]byte(plainWord(word)))
	if subtle.ConstantTimeCompare(given[:], f.word[:]) != 1 {
		f.tries++
		return ErrWrongWord
	}
	return nil
}

// Held is what was kept of the word, for the proof an app asks for: the two
// prove to each other that they hold it, and it is never sent. Nothing is
// counted here: Guessed counts.
func (f *FirstStart) Held(now time.Time) ([]byte, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if !f.open(now) {
		return nil, ErrFirstStartClosed
	}
	return f.word[:], nil
}

// Guessed counts an answer that was given to an app: until its proof shows
// otherwise it is one guess at the word, as a wrong word in the page's form
// is.
func (f *FirstStart) Guessed() {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.tries++
}

// Proved takes back the count of an answer whose asker proved that it holds
// the word: the right word costs no try, here as in the form. It is refused
// once the word's minutes are over.
func (f *FirstStart) Proved(now time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.closed || now.Sub(f.opened) >= FirstStartLife {
		return ErrFirstStartClosed
	}
	if f.tries > 0 {
		f.tries--
	}
	return nil
}

// HeldOfWord is what a word hashes to, as whoever was typed it works it out:
// the word as it was made, whatever case and grouping it was typed in.
func HeldOfWord(word string) []byte {
	held := sha256.Sum256([]byte(plainWord(word)))
	return held[:]
}

// Close ends the first start for good.
func (f *FirstStart) Close() {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.closed = true
}

// WordToShow is a word that came with the address of the first start's
// page, as the page may write it into its field: a word's own letters,
// digits and dashes, no longer than a word is written, or nothing. Whatever
// started the server hands the word to a browser so. It is not tried here:
// only the form tries a word, and a wrong one in an address costs no try.
func WordToShow(given string) string {
	if len(given) == 0 || len(given) > firstStartShown {
		return ""
	}
	for _, r := range given {
		switch {
		case r >= 'A' && r <= 'Z', r >= 'a' && r <= 'z', r >= '0' && r <= '9', r == '-':
		default:
			return ""
		}
	}
	return given
}

// plainWord is a word as it was made, whatever case and grouping it was
// typed in.
func plainWord(word string) string {
	return strings.Map(func(r rune) rune {
		switch {
		case r == '-' || r == ' ' || r == '\t':
			return -1
		case r >= 'a' && r <= 'z':
			return r - 'a' + 'A'
		}
		return r
	}, word)
}

// group writes a word in groups, to be read and typed more easily.
func group(plain string, size int) string {
	var b strings.Builder
	for i := 0; i < len(plain); i += size {
		if i > 0 {
			b.WriteByte('-')
		}
		b.WriteString(plain[i:min(i+size, len(plain))])
	}
	return b.String()
}
