package domain

import (
	"context"
	"io"
	"mime"
	"strconv"
	"strings"
	"time"
)

// A play is the bytes of one version, passed from the plugin it is of to
// whoever hands back its reference in a play's address. The server sends on
// a short list of its own: a status of three, a length, a range, a type of a
// few. Nothing of a play is kept.

const (
	// PlayHeadWait is how long a plugin is given for a play's head: a plugin
	// may hold it while it fetches the bytes from elsewhere.
	PlayHeadWait = 60 * time.Second
	// PlayStall is how long a play's bytes may stop, on either side, before
	// its connection is ended. A play that flows has no end.
	PlayStall = 60 * time.Second
	// PlaysAtOnce is how many versions a device of the owner's may have
	// flowing at once, and a guest over all of their devices.
	PlaysAtOnce = 2
	// PlayConnectionsMost is how many connections one play may have open at
	// once: a player asks for ranges on several, and an app probes one that
	// seems stuck from another.
	PlayConnectionsMost = 8
	// PlayHold is how long a play keeps its place after its last connection
	// closed: between two of its ranges it is still playing.
	PlayHold = 5 * time.Second
	// PlayRetry is how long a device is told to wait before it asks again,
	// where it is told to.
	PlayRetry = 5 * time.Second
)

// PlayTypes are what a play's bytes may be said to be. A browser that is
// told one of these does not take the bytes for a page or a script.
var PlayTypes = []string{
	"video/mp4",
	"video/x-matroska",
	"video/webm",
	"video/quicktime",
	"video/mp2t",
	"video/x-msvideo",
	"application/octet-stream",
}

// ReadPlayType is a type a plugin gave its bytes, written as the server
// sends it on, and whether it is one of PlayTypes. What it says beyond the
// type itself is not sent on.
func ReadPlayType(given string) (string, bool) {
	kind, _, err := mime.ParseMediaType(given)
	if err != nil {
		return "", false
	}
	for _, known := range PlayTypes {
		if kind == known {
			return known, true
		}
	}
	return "", false
}

// numberMost is the most digits a byte's place is written with.
const numberMost = 18

func readNumber(given string) (int64, bool) {
	if given == "" || len(given) > numberMost {
		return 0, false
	}
	for i := 0; i < len(given); i++ {
		if given[i] < '0' || given[i] > '9' {
			return 0, false
		}
	}
	n, err := strconv.ParseInt(given, 10, 64)
	return n, err == nil
}

// ReadRange is what a device asks of a version's bytes, written as the
// server asks its plugin: nothing for the whole, or one range of bytes
// ("bytes=0-", "bytes=100-199", "bytes=-500"). Anything else (another unit,
// several ranges, a range backwards) is no range the server asks for.
func ReadRange(given string) (string, bool) {
	if given == "" {
		return "", true
	}
	spec, ok := strings.CutPrefix(given, "bytes=")
	if !ok {
		return "", false
	}
	first, last, ok := strings.Cut(spec, "-")
	if !ok {
		return "", false
	}
	if first == "" {
		n, ok := readNumber(last)
		if !ok || n < 1 {
			return "", false
		}
		return "bytes=-" + strconv.FormatInt(n, 10), true
	}
	from, ok := readNumber(first)
	if !ok {
		return "", false
	}
	if last == "" {
		return "bytes=" + strconv.FormatInt(from, 10) + "-", true
	}
	to, ok := readNumber(last)
	if !ok || to < from {
		return "", false
	}
	return "bytes=" + strconv.FormatInt(from, 10) + "-" + strconv.FormatInt(to, 10), true
}

// ReadContentRange is the range a 206 says it holds, "bytes 100-199/1000":
// its first and last byte and the whole's size, which must be known.
func ReadContentRange(given string) (first, last, size int64, ok bool) {
	spec, found := strings.CutPrefix(given, "bytes ")
	if !found {
		return 0, 0, 0, false
	}
	span, whole, found := strings.Cut(spec, "/")
	if !found {
		return 0, 0, 0, false
	}
	from, to, found := strings.Cut(span, "-")
	if !found {
		return 0, 0, 0, false
	}
	var okFirst, okLast, okSize bool
	first, okFirst = readNumber(from)
	last, okLast = readNumber(to)
	size, okSize = readNumber(whole)
	if !okFirst || !okLast || !okSize || last < first || size <= last {
		return 0, 0, 0, false
	}
	return first, last, size, true
}

// ReadUnsatisfied is the size a 416 says the whole is, "bytes */1000".
func ReadUnsatisfied(given string) (int64, bool) {
	whole, found := strings.CutPrefix(given, "bytes */")
	if !found {
		return 0, false
	}
	return readNumber(whole)
}

// PlayAnswer is what the server sends on of a plugin's answer to a play:
// its own short list, and the bytes.
type PlayAnswer struct {
	// Status is 200 (the whole), 206 (a range) or 416 (a range past the
	// end).
	Status int
	// Length is how many bytes follow, for a 200 and a 206.
	Length int64
	// Range is the range a 206 holds, "bytes 100-199/1000", and the size a
	// 416 names, "bytes */1000", as the server writes them.
	Range string
	// Type is one of PlayTypes, for a 200 and a 206.
	Type string
	// Body is the bytes, for a GET's 200 or 206; nil otherwise. Reading it
	// fails where the plugin ends short or stops for PlayStall.
	Body io.ReadCloser
}

// PlayCalls is how a version's bytes are asked of the plugin it is of. Its
// answer is held to the short list above, or it is an error: a plugin that
// refuses, says the version is gone or not there yet, or answers anything
// else. The context ends the plugin's side, whenever it ends.
type PlayCalls interface {
	Play(ctx context.Context, plugin NamedPlugin, asker Asker, method, path, byteRange string) (PlayAnswer, error)
}
