package web

import (
	"log"
	"strings"
)

// Go's HTTP server writes lines of its own: a handshake that failed, a
// request it failed inside of, a connection it could not take. Left alone
// it writes them to the program's own output with the caller's address in
// them, past the server's log and against what the log is: no line of it
// holds an address, and nobody outside can make it grow.
//
// So the server is handed where those lines go, and each is read before it
// is written:
//
//   - A handshake that did not end is written nowhere. It is no failure of
//     the server's: a device that left before it was answered, a caller
//     that speaks no TLS this server takes, somebody who connects and says
//     nothing more. Whoever reaches the port can make as many as they
//     like, and a line for each would be theirs to fill the log with.
//   - A request the server failed inside of is written, in the server's
//     words and without who asked: that is the server's own failure, and
//     where it failed is what mends it.
//   - A line that is known to name nobody is written as Go wrote it.
//   - Any other line is not passed on, and the log says that one was not:
//     a line Go writes tomorrow may name a caller.
type gosOwn struct{ say func(string) }

// Write is one line of Go's: the logger hands each over whole.
func (g gosOwn) Write(line []byte) (int, error) {
	if g.say != nil {
		if said, is := ofGosOwn(string(line)); is {
			g.say(said)
		}
	}
	return len(line), nil
}

// logOfGosOwn is the logger Go's HTTP server is given in place of the
// program's own.
func logOfGosOwn(say func(string)) *log.Logger {
	return log.New(gosOwn{say}, "", 0)
}

const (
	gosHandshake = "http: TLS handshake error"
	gosPanic     = "http: panic serving "

	// SaidOfAFailedRequest is how the log begins of a request the server
	// failed inside of.
	SaidOfAFailedRequest = "a request failed inside the server: "
	// SaidOfALineNotPassedOn is what the log says in place of a line of
	// Go's that may name a caller.
	SaidOfALineNotPassedOn = "the HTTP server wrote a line that is not passed on: it may name a caller"
)

// gosNamingNobody are the beginnings of the lines Go's HTTP server writes
// that hold no caller's address: what they name is a place in the code, a
// header's value of the server's own, or the listener itself.
var gosNamingNobody = []string{
	"http: Accept error",
	"http: superfluous response.WriteHeader call",
	"http: response.WriteHeader on hijacked connection",
	"http: response.Write on hijacked connection",
	"http: invalid Content-Length",
	"http: URL query contains semicolon",
}

// ofGosOwn is what the log writes of a line Go's HTTP server wrote, and
// whether it writes anything.
func ofGosOwn(line string) (string, bool) {
	line = strings.TrimRight(line, "\n")
	if strings.HasPrefix(line, gosHandshake) {
		return "", false
	}
	if rest, is := strings.CutPrefix(line, gosPanic); is {
		// "<the caller's address>: <what failed>" and the stack under it. An
		// address has colons in it and no colon before a space.
		if _, failed, has := strings.Cut(rest, ": "); has {
			return SaidOfAFailedRequest + failed, true
		}
		return SaidOfAFailedRequest + "Go did not say what", true
	}
	for _, known := range gosNamingNobody {
		if strings.HasPrefix(line, known) {
			return line, true
		}
	}
	return SaidOfALineNotPassedOn, true
}
