package web_test

import (
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/serverkey"
	"ecran.live/server/internal/web"
)

// The log holds no caller's address, and nobody outside makes it grow: not
// by Go's own lines either.

// gosLines is a server's log of Go's own lines, and what it wrote.
func gosLines() (*http.Server, *[]string) {
	var said []string
	server := web.NewHTTPServer(http.NotFoundHandler(), web.DefaultLimits, func(line string) { said = append(said, line) })
	return server, &said
}

func TestAHandshakeThatDidNotEndIsWrittenNowhere(t *testing.T) {
	server, said := gosLines()
	// As Go's server writes them: whoever left, whatever went wrong.
	server.ErrorLog.Printf("http: TLS handshake error from %s: %v", "192.0.2.10:64104", io.EOF)
	server.ErrorLog.Printf("http: TLS handshake error from %s: %v", "[2001:db8::10]:64104", errors.New("tls: client offered only unsupported versions: [302 301]"))
	server.ErrorLog.Printf("http: TLS handshake error from %s: %v", "192.0.2.10:64105", errors.New("remote error: tls: unknown certificate"))
	if len(*said) != 0 {
		t.Fatalf("a handshake that did not end was written: %q", *said)
	}
}

func TestARequestThatFailedInsideIsWrittenWithoutWhoAsked(t *testing.T) {
	for _, caller := range []string{"192.0.2.10:64104", "[2001:db8::10]:64104", "[fe80::1%en0]:5000"} {
		server, said := gosLines()
		server.ErrorLog.Printf("http: panic serving %v: %v\n%s", caller, "runtime error: index out of range [5] with length 3", "goroutine 7 [running]:\nmain.fails()\n\t/src/fails.go:12 +0x1c")
		if len(*said) != 1 {
			t.Fatalf("%s: wrote %q", caller, *said)
		}
		line := (*said)[0]
		if !strings.HasPrefix(line, web.SaidOfAFailedRequest+"runtime error: index out of range [5] with length 3\ngoroutine 7") {
			t.Errorf("%s: what failed, and where, is not said: %q", caller, line)
		}
		if !strings.HasSuffix(line, "fails.go:12 +0x1c") {
			t.Errorf("%s: the line is not whole: %q", caller, line)
		}
		for _, of := range []string{"192.0.2.10", "2001:db8", "fe80", "64104", "5000", "panic serving"} {
			if strings.Contains(line, of) {
				t.Errorf("%s: the line says who asked (%q): %q", caller, of, line)
			}
		}
	}
}

func TestALineThatNamesNobodyIsWrittenAndAnyOtherIsNot(t *testing.T) {
	server, said := gosLines()
	named := []string{
		"http: Accept error: accept tcp [::]:32726: accept: too many open files; retrying in 5ms",
		"http: superfluous response.WriteHeader call from ecran.live/server/internal/web.(*Server).page (page.go:90)",
		"http: URL query contains semicolon, which is no longer a supported separator; parts of the query may be stripped when parsed; see golang.org/issue/25192",
	}
	for _, line := range named {
		server.ErrorLog.Print(line)
	}
	if strings.Join(*said, "|") != strings.Join(named, "|") {
		t.Fatalf("a line that names nobody was not written as it is: %q", *said)
	}

	// A line Go has no known beginning for may name a caller: it is not
	// passed on, and the log says that one was not.
	server, said = gosLines()
	server.ErrorLog.Printf("http2: server: error reading preface from client %v: %v", "192.0.2.10:64104", io.EOF)
	server.ErrorLog.Print("http: a line of a Go to come, from 192.0.2.10:64104")
	if len(*said) != 2 || (*said)[0] != web.SaidOfALineNotPassedOn || (*said)[1] != web.SaidOfALineNotPassedOn {
		t.Fatalf("a line that may name a caller: %q", *said)
	}

	// A server handed nothing to say with writes nothing, and not to the
	// program's own output either.
	quiet := web.NewHTTPServer(http.NotFoundHandler(), web.DefaultLimits, nil)
	quiet.ErrorLog.Print("http: Accept error: nothing hears this")
}

// The same on a server that listens: a caller that begins a handshake and
// leaves, then a request the server fails inside of.
func TestACallerThatLeavesWritesNoLineOnAServerThatListens(t *testing.T) {
	b := unclaimed(t)
	lines := make(chan string, 16)
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/fails" {
			panic("the test's own failure")
		}
		w.WriteHeader(http.StatusNoContent)
	})
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	server := web.NewHTTPServer(handler, web.DefaultLimits, func(line string) { lines <- line })
	go server.Serve(web.BothWays(listener, serverkey.NewCertificates(b.kept).Certificate, web.DefaultLimits))
	t.Cleanup(func() { server.Close() })
	at := listener.Addr().String()

	// The first bytes of a handshake, and nothing more.
	leaving, err := net.Dial("tcp", at)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := leaving.Write([]byte{0x16, 0x03, 0x01, 0x00, 0x40, 0x01}); err != nil {
		t.Fatal(err)
	}
	leaving.Close()

	asking, err := net.Dial("tcp", at)
	if err != nil {
		t.Fatal(err)
	}
	defer asking.Close()
	fmt.Fprintf(asking, "GET /fails HTTP/1.1\r\nHost: %s\r\n\r\n", at)
	asking.SetReadDeadline(time.Now().Add(5 * time.Second))
	io.ReadAll(asking)

	select {
	case line := <-lines:
		if !strings.HasPrefix(line, web.SaidOfAFailedRequest+"the test's own failure") {
			t.Fatalf("the first line is not the request that failed: %q", line)
		}
		if strings.Contains(line, "127.0.0.1") || strings.Contains(line, asking.LocalAddr().String()) {
			t.Fatalf("the line says who asked: %q", line)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("a request that failed inside the server was written nowhere")
	}
	select {
	case line := <-lines:
		t.Fatalf("one line more was written: %q", line)
	case <-time.After(300 * time.Millisecond):
	}
}
