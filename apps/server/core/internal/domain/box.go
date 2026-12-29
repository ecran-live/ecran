package domain

import (
	"context"
	"time"
)

// A file plugin is one JavaScript file that somebody else wrote. The server
// runs it in a box: a process of its own with no file and no network, a
// memory it cannot pass and a time it cannot pass. What the file wants
// fetched it asks the server for, and the server decides.

const (
	// BoxMemory is the most memory a file has in its box, in bytes.
	BoxMemory = 64 << 20
	// BoxesAtOnce is the most boxes there are at once: a file past that
	// waits its turn.
	BoxesAtOnce = 4
	// FileFetchesMost is the most fetches a file gets in one ask.
	FileFetchesMost = 8
	// FetchAddressMost is the most bytes of an address a file may ask for.
	FetchAddressMost = 8 << 10
	// FetchedMost is the most bytes of a fetched answer handed to a file:
	// a larger one is not fetched, and the box cuts what is past it.
	FetchedMost = 2 << 20
	// FileAnswerMost is the most bytes a file may answer.
	FileAnswerMost = 1 << 20
	// FileSaidMost is the most bytes kept of what a file said as it failed.
	FileSaidMost = 4 << 10
)

// Fetched is what came back of a fetch for a file.
type Fetched struct {
	Status int
	Body   []byte
}

// Fetch is how an address is fetched for a file. A box has no network: it
// hands the address to this, and what this refuses is not fetched. It ends
// when its context does. The words of an error it gives are told to the
// file, so they are the server's own and carry nothing of the host's.
type Fetch func(ctx context.Context, address string) (Fetched, error)

// Box is where a file plugin's text is run.
type Box interface {
	// Rows runs a file in a box of its own and asks it once for its rows.
	// The file is told the day and nothing else. Its answer is what it
	// said, at most FileAnswerMost bytes of somebody else's text: nothing
	// has read it.
	//
	// It answers a *FileSaid when the file failed in words of its own,
	// ErrBoxEnded when its time was over, ErrBoxFell when the box broke,
	// and ErrFileTooLarge for a text no box is handed.
	Rows(ctx context.Context, file string, now time.Time, fetch Fetch) ([]byte, error)
}

// FileSaid is a file that failed and said why: an error it threw, or what
// the box found wrong with its answer.
type FileSaid struct {
	// Text is the file's own, cut at FileSaidMost: somebody else's text of
	// several lines. It is shown to the owner alone, as text.
	Text string
}

// Error says that the file failed and not what it said: its words go
// nowhere by being an error.
func (*FileSaid) Error() string { return "the file ended with an error of its own" }
