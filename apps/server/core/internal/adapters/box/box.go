// Package box runs a file plugin's text where it can reach nothing.
//
// A file is JavaScript that somebody else wrote. It runs inside two walls.
// The first is the interpreter: QuickJS-NG's own build for WebAssembly, turned
// into Go source (the folder qjs), whose every ask of a system is one of the
// 21 refusals written here, and whose memory has a most it cannot pass. The
// second is a process: each ask runs in a child of the server's own program,
// started with no environment and no descriptor of the server's, spoken to
// over a pipe, and killed when its time is over or when it says anything that
// is not a box's to say. A child is asked once and never again.
//
// A file reaches the network by asking: the child hands the address over the
// pipe, and the function the box was given fetches it or refuses.
package box

import (
	"context"
	"time"

	"ecran.live/server/internal/domain"
)

// Word is the first word of the program's arguments that makes it a child:
// "ecran-server box". It is said by the server to itself and by nobody else.
const Word = "box"

// Times are a box's two clocks.
type Times struct {
	// Own is how long a child gives a file, by a clock of its own: the
	// file is stopped where it stands, and the child says so.
	Own time.Duration
	// Kill is when the server kills a child, whatever it says or does not.
	// It stands behind the child's own clock, for a child that did not keep
	// its own.
	Kill time.Duration
}

// DefaultTimes are the two clocks as the server runs them: a file answers
// within a minute, fetches and all.
var DefaultTimes = Times{Own: 60 * time.Second, Kill: 65 * time.Second}

// Boxes runs each ask in a child of a program: the server's own.
type Boxes struct {
	program string
	word    string
	times   Times
	places  chan struct{}
}

// The boxes are the domain's port for where a file is run.
var _ domain.Box = (*Boxes)(nil)

// New is the boxes of a program, which is the server's own file: started
// with Word, it has to be a child (Child).
func New(program string, times Times) *Boxes {
	return &Boxes{program: program, word: Word, times: times, places: make(chan struct{}, domain.BoxesAtOnce)}
}

// Rows runs a file in a child of its own and asks it once.
func (b *Boxes) Rows(ctx context.Context, file string, now time.Time, fetch domain.Fetch) ([]byte, error) {
	if len(file) > frameMost {
		return nil, domain.ErrFileTooLarge
	}
	// What a file is told: the day, and nothing of a device, a person or the
	// server.
	ask := []byte(`{"date":"` + now.UTC().Format(time.DateOnly) + `"}`)
	// A place among the boxes there may be at once, or the wait for one.
	select {
	case b.places <- struct{}{}:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	defer func() { <-b.places }()

	// The server's clock: when it runs out, the child is killed.
	ctx, stop := context.WithTimeout(ctx, b.times.Kill)
	defer stop()
	child, err := start(ctx, b.program, b.word)
	if err != nil {
		if ctx.Err() != nil {
			return nil, ctx.Err()
		}
		// Go's own error names where the server's program is, and what is
		// said of an ask goes into a text its owner hands to an assistant.
		return nil, domain.ErrBoxFell
	}
	// Killed and waited for, whatever it said: a child is never asked twice.
	defer child.end()
	return child.ask(ctx, []byte(file), ask, b.times.Own, fetch)
}
