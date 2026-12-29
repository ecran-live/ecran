package web_test

import (
	"bufio"
	"io"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/web"
)

// Go's HTTP server gives a connection no end unless it is told to.

func TestTheServerRunsWithEveryLimitSet(t *testing.T) {
	l := web.DefaultLimits
	if l.ReadHeader <= 0 || l.Read <= 0 || l.Write <= 0 || l.Idle <= 0 || l.HeaderBytes <= 0 {
		t.Fatalf("a limit is not set: %+v", l)
	}
	s := web.NewHTTPServer(http.NotFoundHandler(), l, nil)
	if s.ReadHeaderTimeout != l.ReadHeader || s.ReadTimeout != l.Read || s.WriteTimeout != l.Write ||
		s.IdleTimeout != l.Idle || s.MaxHeaderBytes != l.HeaderBytes {
		t.Fatalf("a limit did not reach the server: %+v", s)
	}
	// And a log of its own: without one Go writes its lines, with a caller's
	// address in them, to the program's output.
	if s.ErrorLog == nil {
		t.Fatal("the server was given no log of its own: Go's lines go past the server's")
	}
}

// listen is the server on the loopback, with limits short enough to wait
// out in a test.
func listen(t *testing.T, limits web.Limits) string {
	t.Helper()
	return unclaimed(t).listens(limits)
}

var short = web.Limits{
	ReadHeader:  200 * time.Millisecond,
	Read:        400 * time.Millisecond,
	Write:       time.Second,
	Idle:        300 * time.Millisecond,
	HeaderBytes: 4 << 10,
}

// endsWithin reads until the server ends the connection, and fails if it
// has not by then.
func endsWithin(t *testing.T, conn net.Conn, within time.Duration) string {
	t.Helper()
	conn.SetReadDeadline(time.Now().Add(within))
	answer, err := io.ReadAll(conn)
	if err != nil {
		t.Fatalf("the server did not end the connection within %s: %v", within, err)
	}
	return string(answer)
}

func TestAHeadThatNeverEndsIsEnded(t *testing.T) {
	conn, err := net.Dial("tcp", listen(t, short))
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	conn.Write([]byte("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Slow: "))
	endsWithin(t, conn, 3*time.Second)
}

func TestABodyThatNeverEndsIsEnded(t *testing.T) {
	conn, err := net.Dial("tcp", listen(t, short))
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	conn.Write([]byte("POST /sign-in HTTP/1.1\r\nHost: 127.0.0.1\r\nSec-Fetch-Site: same-origin\r\n" +
		"Content-Type: application/x-www-form-urlencoded\r\nContent-Length: 1000\r\n\r\npassword="))
	endsWithin(t, conn, 3*time.Second)
}

func TestAnIdleConnectionIsEnded(t *testing.T) {
	conn, err := net.Dial("tcp", listen(t, short))
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	conn.Write([]byte("GET /v1/server HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n"))
	response, err := http.ReadResponse(bufio.NewReader(conn), nil)
	if err != nil || response.StatusCode != http.StatusOK {
		t.Fatalf("the first request: %v", err)
	}
	io.Copy(io.Discard, response.Body)
	endsWithin(t, conn, 3*time.Second)
}

func TestAHeadWithoutEndIsRefused(t *testing.T) {
	conn, err := net.Dial("tcp", listen(t, short))
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	conn.Write([]byte("GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Long: " + strings.Repeat("a", 64<<10) + "\r\n\r\n"))
	answer := endsWithin(t, conn, 3*time.Second)
	if !strings.HasPrefix(answer, "HTTP/1.1 431") {
		t.Fatalf("%.60q", answer)
	}
}
