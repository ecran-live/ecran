package box

import (
	"bufio"
	"context"
	"errors"
	"io"
	"os/exec"
	"strings"
	"time"

	"ecran.live/server/internal/domain"
)

// child is one child, from the server's side.
type child struct {
	command *exec.Cmd
	to      *bufio.Writer
	from    *bufio.Reader
	pipes   []io.Closer
}

// start starts the program again as a child.
//
// It is given nothing of the server's: no variable of the environment, and
// of descriptors only a pipe to read and a pipe to write. Every other one
// the server opened is closed in a child by Go itself, and one the server
// was itself started with is marked here to be. What it writes as it falls
// goes nowhere: a file is not to write into the server's log.
func start(ctx context.Context, program, word string) (*child, error) {
	command := exec.CommandContext(ctx, program, word)
	command.Env = []string{}
	command.Stderr = nil
	keepFromAChild()
	in, err := command.StdinPipe()
	if err != nil {
		return nil, err
	}
	out, err := command.StdoutPipe()
	if err != nil {
		in.Close()
		return nil, err
	}
	if err := command.Start(); err != nil {
		in.Close()
		out.Close()
		return nil, err
	}
	return &child{
		command: command,
		to:      bufio.NewWriterSize(in, 64<<10),
		from:    bufio.NewReaderSize(out, 64<<10),
		pipes:   []io.Closer{in, out},
	}, nil
}

// end kills the child and waits until it is gone.
func (c *child) end() {
	_ = c.command.Process.Kill()
	for _, pipe := range c.pipes {
		_ = pipe.Close()
	}
	_ = c.command.Wait()
}

// ask hands the child its file and its ask, fetches what the file wants,
// and takes the outcome. The child is somebody else's code by then: every
// frame it sends is held to its kind and its bounds, and one that is not is
// the box broken.
func (c *child) ask(ctx context.Context, file, ask []byte, own time.Duration, fetch domain.Fetch) ([]byte, error) {
	// fell is the child gone, or out of form: by the clock, by whoever
	// asked leaving, or by itself.
	fell := func() error {
		switch err := ctx.Err(); {
		case errors.Is(err, context.DeadlineExceeded):
			return domain.ErrBoxEnded
		case err != nil:
			return err
		}
		return domain.ErrBoxFell
	}
	if err := send(c.to, theFile, file); err != nil {
		return nil, fell()
	}
	if err := send(c.to, theAsk, number(uint32(own.Milliseconds())), ask); err != nil {
		return nil, fell()
	}
	fetches := 0
	for {
		kind, bytes, err := receive(c.from)
		if err != nil {
			return nil, fell()
		}
		switch kind {
		case answered:
			if len(bytes) > domain.FileAnswerMost {
				return nil, domain.ErrBoxFell
			}
			return bytes, nil
		case failed:
			return nil, &domain.FileSaid{Text: strings.ToValidUTF8(string(bytes[:min(len(bytes), domain.FileSaidMost)]), "?")}
		case ended:
			return nil, domain.ErrBoxEnded
		case wanted:
			if fetches == domain.FileFetchesMost || len(bytes) > domain.FetchAddressMost {
				return nil, domain.ErrBoxFell
			}
			fetches++
			got, err := fetch(ctx, string(bytes))
			if ctx.Err() != nil {
				return nil, fell()
			}
			if err != nil {
				why := err.Error()
				err = send(c.to, refused, []byte(why[:min(len(why), domain.FileSaidMost)]))
			} else {
				err = send(c.to, fetched, number(uint32(got.Status)), got.Body[:min(len(got.Body), domain.FetchedMost)])
			}
			if err != nil {
				return nil, fell()
			}
		default:
			return nil, domain.ErrBoxFell
		}
	}
}
