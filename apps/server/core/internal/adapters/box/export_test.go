package box

import (
	"bufio"
	"io"

	"ecran.live/server/internal/adapters/box/qjs"
	"ecran.live/server/internal/domain"
)

// What a test forges a frame with, and holds the bounds by.
const (
	FrameMost = frameMost
	StackMost = stackMost
	TheFile   = theFile
	TheAsk    = theAsk
	Fetched   = fetched
	Refused   = refused
	Wanted    = wanted
	Answered  = answered
	Failed    = failed
	Ended     = ended
)

// Saying is the boxes of the same program started with another word: a
// test's stand-in for a child, which does what a child must not.
func (b *Boxes) Saying(word string) *Boxes {
	return &Boxes{program: b.program, word: word, times: b.times, places: make(chan struct{}, domain.BoxesAtOnce)}
}

// Send and Receive are a frame written and read, as both sides do.
func Send(to io.Writer, kind byte, parts ...[]byte) error {
	return send(bufio.NewWriter(to), kind, parts...)
}

func Receive(from *bufio.Reader) (byte, []byte, error) { return receive(from) }

// Number is four bytes as a count.
func Number(n uint32) []byte { return number(n) }

// Refusals is what the interpreter is answered when it asks its system.
func Refusals() qjs.Xwasi_snapshot_preview1 { return &refusals{} }

// Fall is a child whose own Go code recurses without end, held as a child
// is: what a fault in the interpreter past its own check would be.
func Fall() {
	hold()
	deeper(0)
}

//go:noinline
func deeper(n int) int {
	var pad [256]byte
	pad[n%256] = byte(n)
	return deeper(n+1) + int(pad[(n+1)%256])
}
