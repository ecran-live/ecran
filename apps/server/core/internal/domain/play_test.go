package domain_test

import (
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// T10's play half: what a device asks of a version's bytes is one range, and
// what a plugin answers is sent on only as the server's own short list.

func TestAPlayAsksTheWholeOrOneRange(t *testing.T) {
	for given, asked := range map[string]string{
		"":                "",
		"bytes=0-":        "bytes=0-",
		"bytes=100-199":   "bytes=100-199",
		"bytes=-500":      "bytes=-500",
		"bytes=7-7":       "bytes=7-7",
		"bytes=0012-0013": "bytes=12-13",
	} {
		if got, ok := domain.ReadRange(given); !ok || got != asked {
			t.Errorf("%q: %q %v", given, got, ok)
		}
	}
	for _, refused := range []string{
		"bytes=0-1,5-6", "bytes=200-100", "bytes=-0", "bytes=-", "bytes=", "items=0-", "bytes 0-", "Bytes=0-",
		"bytes=0x10-", "bytes= 0-", "bytes=-1-2", "bytes=1--2", "bytes=+1-", "bytes=" + strings.Repeat("9", 19) + "-",
		"bytes=0-\r\nX-Other: 1", "0-5", "=0-5", "bytes=1000000000000000000-",
	} {
		if got, ok := domain.ReadRange(refused); ok {
			t.Errorf("%q was taken as %q", refused, got)
		}
	}
}

func TestARangeAnsweredNamesItsSize(t *testing.T) {
	first, last, size, ok := domain.ReadContentRange("bytes 100-199/1000")
	if !ok || first != 100 || last != 199 || size != 1000 {
		t.Fatalf("%d %d %d %v", first, last, size, ok)
	}
	for _, refused := range []string{
		"bytes 100-199/*", "bytes 199-100/1000", "bytes 100-1000/1000", "bytes */1000", "bytes 0-1/1, bytes 3-4/5",
		"items 0-1/2", "bytes 0-1", "bytes -1-2/3", "",
	} {
		if _, _, _, ok := domain.ReadContentRange(refused); ok {
			t.Errorf("%q was taken", refused)
		}
	}
	if size, ok := domain.ReadUnsatisfied("bytes */1000"); !ok || size != 1000 {
		t.Fatalf("%d %v", size, ok)
	}
	for _, refused := range []string{"bytes */", "bytes 0-1/1000", "bytes */x", "*/1000"} {
		if _, ok := domain.ReadUnsatisfied(refused); ok {
			t.Errorf("%q was taken", refused)
		}
	}
}

// A type is sent on only where it is a film's, and only as itself: a
// browser told it is a page, a script or a picture would treat the bytes as
// one.
func TestAPlaysTypeIsAFilmsOrItIsNone(t *testing.T) {
	for given, sent := range map[string]string{
		"video/mp4":                        "video/mp4",
		"Video/X-Matroska":                 "video/x-matroska",
		"video/x-matroska; codecs=\"<b>\"": "video/x-matroska",
		"application/octet-stream":         "application/octet-stream",
		"video/webm;charset=utf-8":         "video/webm",
		"video/quicktime":                  "video/quicktime",
		"video/mp2t":                       "video/mp2t",
		"video/x-msvideo":                  "video/x-msvideo",
	} {
		if got, ok := domain.ReadPlayType(given); !ok || got != sent {
			t.Errorf("%q: %q %v", given, got, ok)
		}
	}
	for _, refused := range []string{
		"text/html", "application/json", "image/svg+xml", "text/plain", "application/x-mpegurl", "application/vnd.apple.mpegurl",
		"video/*", "", "video", "text/html; video/mp4",
	} {
		if got, ok := domain.ReadPlayType(refused); ok {
			t.Errorf("%q was taken as %q", refused, got)
		}
	}
}
