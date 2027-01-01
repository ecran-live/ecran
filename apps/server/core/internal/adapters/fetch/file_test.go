package fetch_test

import (
	"bytes"
	"context"
	"errors"
	"net/http"
	"strconv"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/fetch"
	"ecran.live/server/internal/domain"
)

// A release's file is fetched into where its caller writes it: a fetch as
// any other, but for its size, which is said beforehand, and its time.

var patientWithAFile = fetch.Times{Whole: 10 * time.Second, Connect: 5 * time.Second, Handshake: 5 * time.Second, Head: 10 * time.Second, File: 10 * time.Second}

const aFileAt = "https://example.com/releases/0.2.0/a-file"

// into fetches a file of a size from a host, and gives what was written.
func into(t *testing.T, h *host, times fetch.Times, size int64) (int, []byte, error) {
	t.Helper()
	fetcher, _ := reaching(t, h, onTheLoopback, times)
	var written bytes.Buffer
	status, err := fetcher.FetchInto(context.Background(), hosts, aFileAt, size, &written)
	return status, written.Bytes(), err
}

func TestAFileIsFetchedWholeIntoWhereItIsWritten(t *testing.T) {
	t.Parallel()
	// Larger than any answer a fetch hands to a file plugin, so that the
	// most of that is not this fetch's.
	file := bytes.Repeat([]byte("a release's file, "), (domain.FetchedMost+1<<20)/18)
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Length", strconv.Itoa(len(file)))
		w.Write(file)
	})
	status, written, err := into(t, h, patientWithAFile, int64(len(file)))
	if err != nil || status != 200 || !bytes.Equal(written, file) {
		t.Fatalf("the file: %d, %d bytes of %d, %v", status, len(written), len(file), err)
	}
	// Asked as every fetch of the server's is: one GET, what asks, nothing
	// of the server.
	seen := h.seen()
	if len(seen) != 1 || seen[0].method != "GET" || seen[0].address != "/releases/0.2.0/a-file" {
		t.Fatalf("the host saw %+v", seen)
	}
	for name := range seen[0].head {
		if name != "User-Agent" && name != "Accept" && name != "Connection" {
			t.Errorf("the host was told %s: %q", name, seen[0].head.Get(name))
		}
	}
}

// A host that says another length is refused before a byte of its answer is
// written, and one that sends more than was asked for has nothing more
// written than the size: a host cannot fill the disk.
func TestAFileOfAnotherSizeIsRefused(t *testing.T) {
	t.Parallel()
	for what, c := range map[string]struct {
		says  string
		size  int64
		want  error
		wrote int
	}{
		"a length that is larger":           {"HTTP/1.1 200 OK\r\nContent-Length: 11\r\n\r\nhello world", 5, domain.ErrFetchOtherSize, 0},
		"a length that is smaller":          {"HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhello", 11, domain.ErrFetchOtherSize, 0},
		"no length, and more than the size": {"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nb\r\nhello world\r\n0\r\n\r\n", 5, domain.ErrFetchOtherSize, 5},
		"no length, and cut short":          {"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nhello\r\n", 11, domain.ErrFetchCutShort, 5},
		"the length, and cut short":         {"HTTP/1.1 200 OK\r\nContent-Length: 11\r\n\r\nhello", 11, domain.ErrFetchCutShort, 5},
		"a size that is none":               {"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n", 0, domain.ErrFetchOtherSize, 0},
	} {
		status, written, err := into(t, newHost(t, raw(c.says)), patientWithAFile, c.size)
		if err != c.want || status != 0 || len(written) != c.wrote {
			t.Errorf("%s: %d, %d bytes written, %q; should have come to %q with %d written", what, status, len(written), err, c.want, c.wrote)
		}
	}
}

// Another status than 200 is that status, and nothing of its answer is
// written: a redirect is not followed, and a page that says "not found" is
// no file.
func TestAFileThatIsNotThereIsItsStatus(t *testing.T) {
	t.Parallel()
	elsewhere := newHost(t, hello)
	for what, c := range map[string]struct {
		answer http.HandlerFunc
		status int
	}{
		"not found": {func(w http.ResponseWriter, r *http.Request) { http.Error(w, strings.Repeat("a page ", 1000), 404) }, 404},
		"a redirect": {func(w http.ResponseWriter, r *http.Request) {
			http.Redirect(w, r, "https://example.com:"+strconv.Itoa(int(elsewhere.port))+"/", http.StatusFound)
		}, 302},
	} {
		status, written, err := into(t, newHost(t, c.answer), patientWithAFile, 14)
		if err != nil || status != c.status || len(written) != 0 {
			t.Errorf("%s: %d, %d bytes written, %v", what, status, len(written), err)
		}
	}
	if seen := elsewhere.seen(); len(seen) != 0 {
		t.Fatalf("a redirect was followed: %+v", seen)
	}
}

// A file is held as every fetch is: an address of a host that was not
// approved asks nobody, and a packed answer is refused.
func TestAFilesFetchIsHeldAsEveryFetch(t *testing.T) {
	t.Parallel()
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Encoding", "gzip")
		w.Write([]byte("hello"))
	})
	if status, written, err := into(t, h, patientWithAFile, 5); err != domain.ErrFetchPacked || status != 0 || len(written) != 0 {
		t.Fatalf("a packed file: %d, %d bytes, %v", status, len(written), err)
	}
	fetcher, _ := reaching(t, h, onTheLoopback, patientWithAFile)
	before := len(h.seen())
	for _, address := range []string{"https://other.example.com/a-file", "http://example.com/a-file", "https://user@example.com/a-file"} {
		var written bytes.Buffer
		if status, err := fetcher.FetchInto(context.Background(), hosts, address, 5, &written); err == nil || status != 0 || written.Len() != 0 {
			t.Errorf("%s: %d, %v", address, status, err)
		}
	}
	if len(h.seen()) != before {
		t.Fatal("an address that was refused asked the host")
	}
}

// A file has a time of its own, and a fetch that is not whole within it is
// ended and said so in the file's sentence.
func TestAFilesFetchHasATime(t *testing.T) {
	t.Parallel()
	short := patientWithAFile
	short.File = 400 * time.Millisecond
	release := make(chan struct{})
	t.Cleanup(func() { close(release) })
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Length", "11")
		w.Write([]byte("hello"))
		w.(http.Flusher).Flush()
		select {
		case <-release:
		case <-r.Context().Done():
		}
	})
	began := time.Now()
	status, written, err := into(t, h, short, 11)
	if err != domain.ErrUpdateFileSlow || status != 0 || len(written) > 5 {
		t.Fatalf("a file that does not end: %d, %d bytes, %v", status, len(written), err)
	}
	if took := time.Since(began); took > 5*time.Second {
		t.Fatalf("it was waited for %s", took)
	}
}

type fullDisk struct{ err error }

func (f fullDisk) Write([]byte) (int, error) { return 0, f.err }

// Where the file is written to cannot take it, the fetch ends with that
// very failure: it is no word of the host's.
func TestWhereAFileIsWrittenFailingEndsTheFetch(t *testing.T) {
	t.Parallel()
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) { w.Write([]byte("hello")) })
	fetcher, _ := reaching(t, h, onTheLoopback, patientWithAFile)
	full := errors.New("the disk is full")
	if status, err := fetcher.FetchInto(context.Background(), hosts, aFileAt, 5, fullDisk{full}); err != full || status != 0 {
		t.Fatalf("%d, %v", status, err)
	}
}
