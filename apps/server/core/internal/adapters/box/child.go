package box

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"io"
	"runtime/debug"
	"time"
	"unicode/utf8"

	"ecran.live/server/internal/adapters/box/qjs"
	"ecran.live/server/internal/domain"
)

// stackMost is the most Go's own stack grows to in a child, in bytes. The
// interpreter is Go code here and recurses on Go's stack. It stops a file
// that recurses by a check of its own, long before this; a fault in it that
// passed that check would otherwise take a gigabyte before Go ended the
// child.
const stackMost = 64 << 20

// hold sets what the child's own process is held to.
func hold() {
	debug.SetMaxStack(stackMost)
}

// saidMost is the most bytes the child reads of what a file said as it
// failed.
const saidMost = domain.FileSaidMost

// What the child says of a file in the box's words, where the file said
// nothing itself.
const (
	saidTooMuch    = "its answer is larger than the most a file may answer"
	saidNothing    = "it waits for nothing and has not answered: rows has to return its answer, or a promise of it"
	saidOutOfForm  = "it changed what the box asks it by, and the box cannot read its answer"
	saidNotFetched = "the address was not fetched"
)

var (
	saidTooMany = fmt.Sprintf("a file gets at most %d fetches in one ask", domain.FileFetchesMost)
	saidTooLong = fmt.Sprintf("an address to fetch is at most %d bytes", domain.FetchAddressMost)
)

// theFilesName is the name a file's text is read under as a module: the
// box's own script asks for it by this name, and an error says it before the
// line it was thrown at.
const theFilesName = "file"

// errOutOfForm is the server saying what is not its to say: the child ends.
var errOutOfForm = errors.New("the box was told something out of form")

// Child is the child's side of a box, and the whole of what a child does: it
// is handed one file and one ask over the pipe, runs the file, asks the
// server for each fetch the file wants, says the outcome and returns. It
// reads no file, no variable and no argument.
//
// An error is the child with nothing to say: what it was told was out of
// form, or the pipe ended. The program then ends without a word.
func Child(in io.Reader, out io.Writer) error {
	hold()
	from, to := bufio.NewReaderSize(in, 64<<10), bufio.NewWriterSize(out, 64<<10)

	kind, file, err := receive(from)
	if err != nil || kind != theFile {
		return errors.Join(errOutOfForm, err)
	}
	kind, ask, err := receive(from)
	if err != nil || kind != theAsk {
		return errors.Join(errOutOfForm, err)
	}
	given, told, ok := numbered(ask)
	if !ok || given == 0 {
		return errOutOfForm
	}

	// The child's own clock, over everything the file does. The server's
	// kill stands behind it.
	clock, stop := context.WithTimeout(context.Background(), time.Duration(given)*time.Millisecond)
	defer stop()
	outcome, words, err := asked(clock, file, told, func(address string) (uint32, []byte, bool, error) {
		if err := send(to, wanted, []byte(address)); err != nil {
			return 0, nil, false, err
		}
		kind, bytes, err := receive(from)
		if err != nil {
			return 0, nil, false, err
		}
		switch kind {
		case fetched:
			status, body, ok := numbered(bytes)
			if !ok {
				return 0, nil, false, errOutOfForm
			}
			return status, body, true, nil
		case refused:
			return 0, bytes, false, nil
		}
		return 0, nil, false, errOutOfForm
	})
	if err != nil {
		return err
	}
	return send(to, outcome, words)
}

// asked is one file asked once, and its outcome as the frame that says it:
// its answer, what it said as it failed, or that the clock ended it. An
// error is the pipe's, or the server out of form.
//
// fetch asks the server for an address: a status and a body, or the
// server's words for why it was not fetched.
func asked(clock context.Context, file, told []byte, fetch func(address string) (uint32, []byte, bool, error)) (outcome byte, words []byte, err error) {
	// The made code panics where it stands once the clock has run out. That
	// is the one panic taken here: any other is the interpreter's own code
	// broken, and the child falls with it.
	defer func() {
		if r := recover(); r != nil {
			if r != any(qjs.TrapInterrupted) {
				panic(r)
			}
			outcome, words, err = ended, nil, nil
		}
	}()
	box := newInterpreter()
	stop := box.module.InterruptOn(clock)
	defer stop()

	fail := func(err error) (byte, []byte, error) {
		var thrown *said
		if errors.As(err, &thrown) {
			return failed, cut(thrown.text), nil
		}
		return failed, []byte(err.Error()), nil
	}
	if _, _, err := box.evaluate([]byte(prelude), "box", 0); err != nil {
		return fail(err)
	}
	// The file's own text, the one thing of somebody else's that is run: it
	// is read here as a module, and run when the box's own script asks for
	// it by its name.
	if err := box.read(file, theFilesName); err != nil {
		return fail(err)
	}
	// What the file is told goes in as text, and is read there as JSON.
	if err := box.hand("__told", told); err != nil {
		return fail(err)
	}
	if _, _, err := box.evaluate([]byte("__start(__told)"), "box", 0); err != nil {
		return fail(err)
	}
	fetches := 0
	for {
		if err := box.settle(); err != nil {
			return fail(err)
		}
		// What comes back is the file's own text, whatever it looks like:
		// its first character is read, and the rest is bytes.
		turn, length, err := box.evaluate([]byte("__turn()"), "box", 1+domain.FileAnswerMost)
		if err != nil {
			return fail(err)
		}
		if turn == "" {
			return failed, []byte(saidOutOfForm), nil
		}
		switch rest := turn[1:]; turn[0] {
		case 'O':
			if length > 1+domain.FileAnswerMost {
				return failed, []byte(saidTooMuch), nil
			}
			return answered, []byte(rest), nil
		case 'E':
			return failed, cut(rest), nil
		case 'W':
			return failed, []byte(saidNothing), nil
		case 'Q':
			var why string
			switch {
			case length > 1+domain.FetchAddressMost:
				why = saidTooLong
			case fetches == domain.FileFetchesMost:
				why = saidTooMany
			default:
				fetches++
				status, body, made, err := fetch(rest)
				if err != nil {
					return 0, nil, err
				}
				if !made {
					// The file is told why in the server's words, or that
					// there are none: its promise is not left to wait.
					if why = string(body); why == "" {
						why = saidNotFetched
					}
				} else if err := box.hand("__body", body); err != nil {
					why = err.Error()
				} else if _, _, err := box.evaluate([]byte(fmt.Sprintf("__settle(%d, __body)", status)), "box", 0); err != nil {
					return fail(err)
				}
			}
			if why != "" {
				if err := box.hand("__why", []byte(why)); err != nil {
					return fail(err)
				}
				if _, _, err := box.evaluate([]byte("__refuse(__why)"), "box", 0); err != nil {
					return fail(err)
				}
			}
		default:
			return failed, []byte(saidOutOfForm), nil
		}
	}
}

// cut is what a file said as it failed, at most saidMost bytes of it, ended
// where a character ends.
func cut(text string) []byte {
	if len(text) > saidMost {
		text = text[:saidMost]
		for len(text) > 0 {
			if r, size := utf8.DecodeLastRuneInString(text); r != utf8.RuneError || size != 1 {
				break
			}
			text = text[:len(text)-1]
		}
	}
	return []byte(text)
}
