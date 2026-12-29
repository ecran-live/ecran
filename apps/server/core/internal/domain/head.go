package domain

import (
	"bytes"
	"strconv"
	"strings"
)

// A file of the collection is sent as what its first bytes say it is, never
// as what its name says: a list of addresses, a page or a script dressed as
// a film is no film.

// TypeOfHead is the play's type a file's first bytes name, of PlayTypes:
// Matroska and WebM by their EBML header and its DocType, MP4 and QuickTime
// by their ftyp box, AVI by RIFF, MPEG-TS by its sync byte every 188 bytes
// (every 192 for Blu-ray's). Anything else names none.
func TypeOfHead(head []byte) (string, bool) {
	switch {
	case bytes.HasPrefix(head, []byte{0x1A, 0x45, 0xDF, 0xA3}):
		switch docType(head) {
		case "matroska":
			return "video/x-matroska", true
		case "webm":
			return "video/webm", true
		}
	case len(head) >= 12 && string(head[4:8]) == "ftyp":
		if string(head[8:12]) == "qt  " {
			return "video/quicktime", true
		}
		return "video/mp4", true
	case len(head) >= 12 && string(head[:4]) == "RIFF" && string(head[8:12]) == "AVI ":
		return "video/x-msvideo", true
	case syncEvery(head, 0, 188), syncEvery(head, 4, 192):
		return "video/mp2t", true
	}
	return "", false
}

// docType is the DocType an EBML header names (its element 0x4282), where
// its size is one byte long.
func docType(head []byte) string {
	at := bytes.Index(head, []byte{0x42, 0x82})
	if at < 0 || at+3 > len(head) || head[at+2]&0x80 == 0 {
		return ""
	}
	size := int(head[at+2] &^ 0x80)
	if at+3+size > len(head) {
		return ""
	}
	return string(head[at+3 : at+3+size])
}

// syncEvery says whether MPEG-TS's sync byte is at from and at three more
// steps after it.
func syncEvery(head []byte, from, step int) bool {
	if len(head) <= from+3*step {
		return false
	}
	for i := range 4 {
		if head[from+i*step] != 0x47 {
			return false
		}
	}
	return true
}

// The statuses of a file's answer.
const (
	statusWhole = 200
	statusRange = 206
	statusPast  = 416
)

// Span is what of a file of size bytes a range asks for, as the server
// answers it: the whole (200), one range (206), or nothing, the range being
// past the end (416).
type Span struct {
	Status int
	// From and Length are the bytes sent, for a 200 and a 206.
	From, Length int64
	// Range is the Content-Range of a 206 or a 416.
	Range string
}

// SpanOf is the answer to a range as ReadRange wrote it ("", "bytes=100-",
// "bytes=100-199", "bytes=-500"), for a file of size bytes.
func SpanOf(byteRange string, size int64) Span {
	whole := Span{Status: statusWhole, Length: size}
	spec, found := strings.CutPrefix(byteRange, "bytes=")
	if !found {
		return whole
	}
	first, last, _ := strings.Cut(spec, "-")
	past := Span{Status: statusPast, Range: "bytes */" + strconv.FormatInt(size, 10)}
	var from, to int64
	if first == "" {
		n, _ := strconv.ParseInt(last, 10, 64)
		if size == 0 {
			return past
		}
		from, to = max(size-n, 0), size-1
	} else {
		from, _ = strconv.ParseInt(first, 10, 64)
		to = size - 1
		if last != "" {
			n, _ := strconv.ParseInt(last, 10, 64)
			to = min(n, size-1)
		}
		if from >= size {
			return past
		}
	}
	return Span{
		Status: statusRange, From: from, Length: to - from + 1,
		Range: "bytes " + strconv.FormatInt(from, 10) + "-" + strconv.FormatInt(to, 10) + "/" + strconv.FormatInt(size, 10),
	}
}
