package web

import (
	"net/http"
	"time"

	"ecran.live/server/internal/domain"
)

// Limits are the ends a connection is given. Go's HTTP server has none of
// its own: without them a client that sends one byte a minute holds a
// connection for good.
type Limits struct {
	// ReadHeader is how long a request's head may take to arrive.
	ReadHeader time.Duration
	// Read is how long a whole request may take to arrive.
	Read time.Duration
	// Write is how long an answer may take to be taken.
	Write time.Duration
	// Idle is how long a connection is kept between two requests.
	Idle time.Duration
	// HeaderBytes is the most a request's head may be.
	HeaderBytes int
	// Asking is how long an app's question that a plugin answers may take,
	// past Read and Write: the longest a plugin is given, and a margin.
	Asking time.Duration
	// Trying is how long the owner's page may wait for a file plugin that
	// is tried, past Write: a file's minute and what a box takes around it,
	// as long again for its turn where the server's own clock is asking the
	// files just then, and a margin. The try itself is ended a margin
	// before, so that the page says so and is not cut.
	Trying time.Duration
	// PlayHead is how long a play may wait for its plugin's head, past
	// Write: the time a plugin is given for it, and a margin.
	PlayHead time.Duration
	// Playing is how long a device may take no byte of a play before its
	// connection is ended. A play that flows has no end: the deadline is
	// moved on at every write.
	Playing time.Duration
}

// DefaultLimits are the limits the server runs with.
var DefaultLimits = Limits{
	ReadHeader:  5 * time.Second,
	Read:        15 * time.Second,
	Write:       30 * time.Second,
	Idle:        2 * time.Minute,
	HeaderBytes: 16 << 10,
	Asking:      domain.VersionsWait + 10*time.Second,
	Trying:      150 * time.Second,
	PlayHead:    domain.PlayHeadWait + 10*time.Second,
	Playing:     domain.PlayStall,
}

// maxFormBytes is the most that is read of a form somebody sends.
const maxFormBytes = 16 << 10

// tryingMargin is how long before a try's limit the try is ended.
const tryingMargin = 10 * time.Second

// maxFileFormBytes is the most that is read of a form that carries a file
// plugin's text. A browser sends a line's end as two characters, each written
// as three bytes: a text of nothing but lines' ends arrives six times as
// large as it is kept. Beside it the form's other words have a form's room.
const maxFileFormBytes = 6*domain.FileTextMost + maxFormBytes

// maxMessageBytes is the most that is read of what an app sends. A step of
// a pairing is a few hundred bytes.
const maxMessageBytes = 4 << 10

// NewHTTPServer is an HTTP server with its limits set, and with a log of
// its own: what Go's server writes by itself is read first and handed to
// say a line at a time, without a caller's address (said.go). Left
// without one, Go writes to the program's own output, past the server's
// log. A say that is nil writes nothing.
func NewHTTPServer(handler http.Handler, limits Limits, say func(string)) *http.Server {
	return &http.Server{
		Handler:           handler,
		ReadHeaderTimeout: limits.ReadHeader,
		ReadTimeout:       limits.Read,
		WriteTimeout:      limits.Write,
		IdleTimeout:       limits.Idle,
		MaxHeaderBytes:    limits.HeaderBytes,
		ErrorLog:          logOfGosOwn(say),
	}
}
