package standin

import (
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"
)

// playPrefix begins the path of every version the stand-in gives.
const playPrefix = "/play/"

// pattern is what the made-up bytes repeat: its length is a prime, so that
// two places a whole number of KiB apart hold different bytes.
var pattern = func() []byte {
	made := make([]byte, 65521)
	x := uint64(0x9E3779B97F4A7C15)
	for i := range made {
		x ^= x << 13
		x ^= x >> 7
		x ^= x << 17
		made[i] = byte(x >> 56)
	}
	return made
}()

// MadeUp is the byte at a place of every version's bytes.
func MadeUp(at int64) byte {
	return pattern[at%int64(len(pattern))]
}

// sizeOf is the size of a version's bytes, by its path, as its versions
// say: 0 for a path that is no version's.
func sizeOf(path string) int64 {
	switch {
	case strings.HasSuffix(path, "/2160"):
		return 4_000_000_000
	case strings.HasSuffix(path, "/1080"):
		return 1_500_000_000
	case path == "/play/markup":
		return 700_000_000
	}
	return 0
}

// madeUp is a version's bytes, read and sought.
type madeUp struct {
	size, at int64
}

func (m *madeUp) Read(p []byte) (int, error) {
	if m.at >= m.size {
		return 0, io.EOF
	}
	n := int(min(int64(len(p)), m.size-m.at))
	for done := 0; done < n; {
		from := int((m.at + int64(done)) % int64(len(pattern)))
		done += copy(p[done:n], pattern[from:])
	}
	m.at += int64(n)
	return n, nil
}

func (m *madeUp) Seek(offset int64, whence int) (int64, error) {
	switch whence {
	case io.SeekStart:
	case io.SeekCurrent:
		offset += m.at
	case io.SeekEnd:
		offset += m.size
	default:
		return 0, errors.New("no such whence")
	}
	if offset < 0 {
		return 0, errors.New("before the start")
	}
	m.at = offset
	return offset, nil
}

// play answers a request for a version's bytes, honestly or as it was told
// to behave.
func play(w http.ResponseWriter, r *http.Request, behaviour Behaviour, delay time.Duration, to string, sized int64) {
	size := sizeOf(r.URL.Path)
	if size == 0 {
		http.NotFound(w, r)
		return
	}
	if sized != 0 {
		size = sized
	}
	switch behaviour {
	case Holds:
		<-r.Context().Done()
		return
	case Slow:
		select {
		case <-time.After(delay):
		case <-r.Context().Done():
			return
		}
	case Redirects:
		http.Redirect(w, r, to, http.StatusTemporaryRedirect)
		return
	case Fails:
		w.WriteHeader(http.StatusInternalServerError)
		return
	case NotYet:
		w.Header().Set("Retry-After", "30")
		w.WriteHeader(http.StatusServiceUnavailable)
		return
	case Gone:
		w.WriteHeader(http.StatusGone)
		return
	case Refuses:
		w.WriteHeader(http.StatusForbidden)
		return
	case Endless:
		// Bytes with no length, without end.
		w.Header().Set("Content-Type", "video/x-matroska")
		chunk := make([]byte, 32<<10)
		for r.Context().Err() == nil {
			if _, err := w.Write(chunk); err != nil {
				return
			}
		}
		return
	case EndsShort, Stalls:
		// The whole file's length, the first MiB of it, and then an end,
		// or nothing at all.
		w.Header().Set("Content-Type", "video/x-matroska")
		w.Header().Set("Content-Length", strconv.FormatInt(size, 10))
		w.WriteHeader(http.StatusOK)
		head := make([]byte, min(size, 1<<20))
		(&madeUp{size: size}).Read(head)
		w.Write(head)
		http.NewResponseController(w).Flush()
		if behaviour == EndsShort {
			return
		}
		if delay == 0 {
			<-r.Context().Done()
			return
		}
		select {
		case <-time.After(delay):
		case <-r.Context().Done():
			return
		}
		io.Copy(w, &madeUp{size: size, at: int64(len(head))})
		return
	case Lies:
		// What a plugin must not send on, beside honest bytes.
		header := w.Header()
		header.Set("Set-Cookie", "session=taken; Path=/")
		header.Set("Location", "http://198.51.100.7/elsewhere")
		header.Set("Refresh", "0; url=http://198.51.100.7/elsewhere")
		header.Set("Link", "<http://198.51.100.7/>; rel=preload")
		header.Set("Content-Disposition", "attachment; filename=\"page.html\"")
		header.Set("Content-Security-Policy", "default-src *")
		header.Set("Access-Control-Allow-Origin", "*")
		header.Set("Server", "The stand-in")
		header.Set("ETag", "\"a-tag\"")
		header.Set("X-Stand-In", "a header of its own")
		header.Set("Content-Type", "video/x-matroska; codecs=\"<b>\"")
	case WrongKind:
		header := w.Header()
		header.Set("Content-Type", "text/html")
	}
	if w.Header().Get("Content-Type") == "" {
		w.Header().Set("Content-Type", "video/x-matroska")
	}
	http.ServeContent(w, r, "", time.Time{}, &madeUp{size: size})
}
