package fetch_test

import (
	"bytes"
	"context"
	"crypto/x509"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"os"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/fetch"
	"ecran.live/server/internal/domain"
)

// No test asks the internet, or the network of the machine it runs on. A
// name is looked up in a name server of the test's own (zone_test.go), and
// the host it leads to stands on the loopback, on a port of its own, with a
// certificate the test trusts for the name "example.com".
//
// A proxy is named in the environment for all of them, as a machine's may
// have one: nothing listens there, and a fetch that asked it would fail.
func TestMain(m *testing.M) {
	os.Setenv("HTTPS_PROXY", "http://127.0.0.1:9")
	os.Setenv("HTTP_PROXY", "http://127.0.0.1:9")
	os.Setenv("ALL_PROXY", "http://127.0.0.1:9")
	os.Unsetenv("NO_PROXY")
	os.Unsetenv("no_proxy")
	// As on a system that trusts no authority: Go then uses the list it was
	// told of, whatever the machine the tests run on has.
	os.Setenv("GODEBUG", "x509usefallbackroots=1")
	os.Exit(m.Run())
}

// name is the name the tests' host has a certificate for.
const name = "example.com"

var hosts = []string{name}

// asked is one request as a host saw it.
type asked struct {
	method, host, address, proto string
	head                         http.Header
}

// host is a web server on the loopback, speaking TLS, and what it saw.
type host struct {
	port  uint16
	roots *x509.CertPool

	connections atomic.Int32
	mu          sync.Mutex
	saw         []asked
}

func newHost(t *testing.T, answer http.HandlerFunc) *host {
	t.Helper()
	h := &host{roots: x509.NewCertPool()}
	server := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h.mu.Lock()
		h.saw = append(h.saw, asked{r.Method, r.Host, r.RequestURI, r.Proto, r.Header.Clone()})
		h.mu.Unlock()
		answer(w, r)
	}))
	// It speaks HTTP/2 to whoever asks for it.
	server.EnableHTTP2 = true
	server.Config.ErrorLog = log.New(io.Discard, "", 0)
	server.Config.ConnState = func(_ net.Conn, state http.ConnState) {
		if state == http.StateNew {
			h.connections.Add(1)
		}
	}
	server.StartTLS()
	t.Cleanup(server.Close)
	h.roots.AddCert(server.Certificate())
	h.port = uint16(server.Listener.Addr().(*net.TCPAddr).Port)
	return h
}

func (h *host) seen() []asked {
	h.mu.Lock()
	defer h.mu.Unlock()
	return slices.Clone(h.saw)
}

// hello answers every request the same way.
func hello(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	io.WriteString(w, `{"hello":true}`)
}

// onTheLoopback is what the internet is to a test whose host has to be
// reached: the loopback, and nothing else.
func onTheLoopback(ip netip.Addr) bool { return ip.IsLoopback() }

var patient = fetch.Times{Whole: 10 * time.Second, Connect: 5 * time.Second, Handshake: 5 * time.Second, Head: 10 * time.Second}

// reaching is a fetcher that reaches a host through a zone, and a zone where
// the tests' name leads to the loopback.
func reaching(t *testing.T, h *host, public func(netip.Addr) bool, times fetch.Times) (*fetch.Fetcher, *zone) {
	t.Helper()
	z := newZone(t)
	z.leads(name, addresses("127.0.0.1"))
	return fetch.Reaching(times, public, h.port, z.resolver(), h.roots), z
}

// refused holds a fetch that was not made, or had no answer, to the one
// sentence it should come to: that very error and no other around it, so
// that nothing of Go's own error is told with it.
func refused(t *testing.T, what string, got domain.Fetched, err, want error) {
	t.Helper()
	if err != want || got.Status != 0 || got.Body != nil {
		t.Errorf("%s: the fetch came to %d, %d bytes and %q, and should have come to %q", what, got.Status, len(got.Body), fmt.Sprint(err), want)
	}
}

func TestAFetchIsOneGetOfAnApprovedHost(t *testing.T) {
	t.Parallel()
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Set-Cookie", "kept=by-nobody")
		w.WriteHeader(http.StatusAccepted)
		io.WriteString(w, `[{"imdb":"tt0000001"}]`)
	})
	fetcher, z := reaching(t, h, onTheLoopback, patient)
	got, err := fetcher.Fetch(context.Background(), hosts, "https://Example.com:443/films/of a year?year=2031&kind=%C3%A9#the-third")
	if err != nil || got.Status != http.StatusAccepted || string(got.Body) != `[{"imdb":"tt0000001"}]` {
		t.Fatalf("the fetch came to %d, %q and %v", got.Status, got.Body, err)
	}
	saw := h.seen()
	if len(saw) != 1 {
		t.Fatalf("the host was asked %d times", len(saw))
	}
	// The name is sent as it is, with no port and no dot; the address as it
	// was written, and nothing of what stands after the "#".
	if one := saw[0]; one.method != http.MethodGet || one.host != name || one.address != "/films/of%20a%20year?year=2031&kind=%C3%A9" || one.proto != "HTTP/1.1" {
		t.Errorf("the host was asked %s %s of %q over %s", one.method, one.address, one.host, one.proto)
	}
	// What the host is told beyond that: what asks, what it would like, and
	// that the connection is not kept. Nothing asks for a packed answer, and
	// nothing is said of the server, the file, a device or the home.
	want := http.Header{"User-Agent": {"Ecran-plugin/1 (https://ecran.live)"}, "Accept": {"application/json, */*;q=0.1"}, "Connection": {"close"}}
	if got := saw[0].head; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("the host was sent\n%v\nand should have been sent\n%v", got, want)
	}
	// The name was looked up as it is written, a dot after it.
	if got, want := z.wasAsked(), []string{name + ". A", name + ". AAAA"}; !slices.Equal(got, want) {
		t.Errorf("the name server was asked %q, and should have been asked %q", got, want)
	}
	// A second fetch remembers nothing of the first: no cookie.
	if _, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/"); err != nil {
		t.Fatal(err)
	}
	if again := h.seen()[1].head; again.Get("Cookie") != "" {
		t.Errorf("the host's cookie was sent back: %q", again.Get("Cookie"))
	}
}

// What the server asks by itself is held as a file plugin's fetch is, and
// says that a server asks: nothing of a file plugin, and never its version.
func TestTheServersOwnAskSaysWhatItIsAndNoMore(t *testing.T) {
	t.Parallel()
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) { io.WriteString(w, "a list\n") })
	z := newZone(t)
	z.leads(name, addresses("127.0.0.1"))
	fetcher := fetch.ReachingForTheServer(patient, onTheLoopback, h.port, z.resolver(), h.roots)
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/releases/newest.txt")
	if err != nil || got.Status != http.StatusOK || string(got.Body) != "a list\n" {
		t.Fatalf("the ask came to %d, %q and %v", got.Status, got.Body, err)
	}
	want := http.Header{"User-Agent": {"Ecran-server (https://ecran.live)"}, "Accept": {"application/json, */*;q=0.1"}, "Connection": {"close"}}
	if got := h.seen()[0].head; fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("the host was sent\n%v\nand should have been sent\n%v", got, want)
	}
	if strings.Contains(fmt.Sprint(h.seen()[0].head), domain.Version) {
		t.Errorf("the host was told the server's version: %v", h.seen()[0].head)
	}
	// Held the same: a name that leads to this machine is refused, and
	// another host than the one it asks is not asked.
	strict := fetch.ReachingForTheServer(patient, nil, h.port, z.resolver(), h.roots)
	got, err = strict.Fetch(context.Background(), hosts, "https://example.com/releases/newest.txt")
	refused(t, "a name that leads here", got, err, domain.ErrFetchNotOnTheInternet)
	got, err = fetcher.Fetch(context.Background(), hosts, "https://example.org/releases/newest.txt")
	refused(t, "another host", got, err, domain.ErrFetchHostNotApproved)
}

// An address is held as it is written before anything is asked of anybody:
// no name is looked up for one that is refused, and no host is reached.
func TestAnAddressRefusedAsksNobody(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	fetcher, z := reaching(t, h, onTheLoopback, patient)
	z.leads("other.example.org", addresses("127.0.0.1"))
	for address, want := range map[string]error{
		"http://example.com/":                          domain.ErrNotAFetchAddress,
		"https://user:word@example.com/":               domain.ErrNotAFetchAddress,
		fmt.Sprintf("https://example.com:%d/", h.port): domain.ErrNotAFetchAddress,
		"https://example.com./":                        domain.ErrNotAFetchAddress,
		"https://127.0.0.1/":                           domain.ErrFetchHostNotApproved,
		"https://other.example.org/":                   domain.ErrFetchHostNotApproved,
		"https://www.example.com/":                     domain.ErrFetchHostNotApproved,
		"https://example.com.example.org/":             domain.ErrFetchHostNotApproved,
	} {
		got, err := fetcher.Fetch(context.Background(), hosts, address)
		refused(t, address, got, err, want)
	}
	if asked := z.wasAsked(); len(asked) != 0 {
		t.Errorf("the name server was asked %q for addresses that were refused", asked)
	}
	if h.connections.Load() != 0 {
		t.Errorf("the host was reached %d times for addresses that were refused", h.connections.Load())
	}
	// The control: the address that is not refused is fetched.
	if got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/"); err != nil || got.Status != 200 {
		t.Errorf("the approved host was answered %d and %v", got.Status, err)
	}
}

// What is the internet's is here the server's own list, and the tests' host
// stands on the loopback: every name that leads there is refused, whatever
// way the address is written, and the host is never reached.
func TestEveryAddressIsHeldWhereTheNameLeads(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	fetcher, z := reaching(t, h, nil, patient)
	approved := []string{name}
	for host, leads := range map[string]string{
		"four.example.org":   "127.0.0.1",
		"other.example.org":  "127.0.0.2",
		"any.example.org":    "0.0.0.0",
		"six.example.org":    "::1",
		"inside.example.org": "::ffff:127.0.0.1",
		"anysix.example.org": "::",
	} {
		z.leads(host, addresses(leads))
		approved = append(approved, host)
	}
	for _, host := range approved {
		got, err := fetcher.Fetch(context.Background(), approved, "https://"+host+"/")
		refused(t, host, got, err, domain.ErrFetchNotOnTheInternet)
	}
	// Each name was looked up: it is where it leads that was refused.
	if asked := z.wasAsked(); len(asked) != 2*len(approved) {
		t.Errorf("the name server was asked %q", asked)
	}
	if h.connections.Load() != 0 {
		t.Errorf("the host on the loopback was reached %d times", h.connections.Load())
	}
}

// A name that is one of the internet's when somebody checks it, and this
// machine when the connection is made: a check before the fetch would have
// let it through.
func TestANameThatLeadsElsewhereTheNextTimeIsHeld(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	fetcher, z := reaching(t, h, nil, patient)
	z.leads(name, addresses("93.184.216.34"), addresses("127.0.0.1"))
	checked, err := z.resolver().LookupNetIP(context.Background(), "ip4", name+".")
	if err != nil || len(checked) != 1 || !domain.OnTheInternet(checked[0]) {
		t.Fatalf("the name, checked before the fetch, led to %v (%v), and should have led to the internet", checked, err)
	}
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "a name that turned", got, err, domain.ErrFetchNotOnTheInternet)
	if h.connections.Load() != 0 {
		t.Errorf("the host on the loopback was reached %d times", h.connections.Load())
	}
}

// Each address a name has is held by itself: one that is refused is passed
// over, and the name is fetched at one that is taken. All three are this
// machine's own, and the test's host listens at the last.
func TestANameWithSeveralAddressesIsFetchedAtOneThatIsTaken(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	var held []string
	var mu sync.Mutex
	fetcher, z := reaching(t, h, func(ip netip.Addr) bool {
		mu.Lock()
		held = append(held, ip.String())
		mu.Unlock()
		return ip == netip.MustParseAddr("127.0.0.1")
	}, patient)
	z.leads(name, addresses("127.0.0.3", "127.0.0.2", "127.0.0.1"))
	if got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/"); err != nil || got.Status != 200 {
		t.Fatalf("the fetch came to %d and %v", got.Status, err)
	}
	mu.Lock()
	defer mu.Unlock()
	if want := []string{"127.0.0.3", "127.0.0.2", "127.0.0.1"}; !slices.Equal(held, want) {
		t.Errorf("the addresses held were %q, and should have been %q", held, want)
	}
	if h.connections.Load() != 1 {
		t.Errorf("the host was reached %d times", h.connections.Load())
	}
}

func TestAProxyNamedInTheEnvironmentIsNotAsked(t *testing.T) {
	t.Parallel()
	if os.Getenv("HTTPS_PROXY") == "" {
		t.Fatal("the tests should run with a proxy named in the environment")
	}
	h := newHost(t, hello)
	fetcher, _ := reaching(t, h, onTheLoopback, patient)
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
	if err != nil || got.Status != 200 {
		t.Fatalf("with a proxy named in the environment, the fetch came to %d and %v", got.Status, err)
	}
	if saw := h.seen(); len(saw) != 1 || saw[0].method != http.MethodGet {
		t.Errorf("the host saw %v", saw)
	}
}

func TestARedirectIsTheAnswerAndIsNotFollowed(t *testing.T) {
	t.Parallel()
	for _, status := range []int{301, 302, 303, 307, 308} {
		h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path == "/elsewhere" {
				hello(w, r)
				return
			}
			w.Header().Set("Location", "/elsewhere")
			w.WriteHeader(status)
			io.WriteString(w, "it moved")
		})
		fetcher, _ := reaching(t, h, onTheLoopback, patient)
		got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
		if err != nil || got.Status != status || string(got.Body) != "it moved" {
			t.Errorf("a redirect of %d came to %d, %q and %v", status, got.Status, got.Body, err)
		}
		if saw := h.seen(); len(saw) != 1 {
			t.Errorf("after a redirect of %d the host was asked %d times", status, len(saw))
		}
	}
}

func TestEachFetchIsAConnectionOfItsOwn(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	var held atomic.Int32
	fetcher, _ := reaching(t, h, func(ip netip.Addr) bool {
		held.Add(1)
		return onTheLoopback(ip)
	}, patient)
	for range 3 {
		if _, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/"); err != nil {
			t.Fatal(err)
		}
	}
	if h.connections.Load() != 3 || held.Load() != 3 {
		t.Errorf("three fetches were %d connections, %d of them held", h.connections.Load(), held.Load())
	}
}

func TestAPackedAnswerIsRefused(t *testing.T) {
	t.Parallel()
	packing := "gzip"
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		// A few bytes on the wire that are megabytes once unpacked.
		w.Header().Set("Content-Encoding", packing)
		w.Write([]byte{0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 0xff, 0x62, 0x18, 5, 0xa3, 0x60, 0x14, 0x8c, 0x58, 0, 8, 0, 0, 0xff, 0xff, 0xf9, 0xe0, 0x23, 0x4c, 0, 0, 0x40, 0})
	})
	fetcher, _ := reaching(t, h, onTheLoopback, patient)
	for _, packing = range []string{"gzip", "br", "deflate", "zstd", "GZIP", "identity, gzip"} {
		got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
		refused(t, "an answer packed with "+packing, got, err, domain.ErrFetchPacked)
	}
	// Nothing asked for it.
	for _, saw := range h.seen() {
		if saw.head.Get("Accept-Encoding") != "" {
			t.Errorf("the host was asked for an answer packed with %q", saw.head.Get("Accept-Encoding"))
		}
	}
	// The control: an answer that says it is not packed is one.
	packing = "identity"
	if got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/"); err != nil || len(got.Body) == 0 {
		t.Errorf("an answer that says it is as it stands came to %d bytes and %v", len(got.Body), err)
	}
}

func TestAnAnswerHasAMost(t *testing.T) {
	t.Parallel()
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		var size int
		fmt.Sscan(r.URL.Query().Get("bytes"), &size)
		if r.URL.Path == "/counted" {
			w.Header().Set("Content-Length", fmt.Sprint(size))
		} else {
			// Sent without its length, in pieces.
			w.WriteHeader(200)
			w.(http.Flusher).Flush()
		}
		w.Write(bytes.Repeat([]byte("a"), size))
	})
	fetcher, _ := reaching(t, h, onTheLoopback, patient)
	for _, path := range []string{"/counted", "/in-pieces"} {
		got, err := fetcher.Fetch(context.Background(), hosts, fmt.Sprintf("https://example.com%s?bytes=%d", path, domain.FetchedMost))
		if err != nil || len(got.Body) != domain.FetchedMost {
			t.Errorf("%s: the most an answer may be came to %d bytes and %v", path, len(got.Body), err)
		}
		got, err = fetcher.Fetch(context.Background(), hosts, fmt.Sprintf("https://example.com%s?bytes=%d", path, domain.FetchedMost+1))
		refused(t, path+": one byte more than an answer may be", got, err, domain.ErrFetchTooLarge)
	}
}

// An answer that never ends is read to the most and no further: the fetch is
// over long before its time is.
func TestAnAnswerWithoutEndIsReadToTheMost(t *testing.T) {
	t.Parallel()
	var sent atomic.Int64
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		piece := bytes.Repeat([]byte("a"), 64<<10)
		for {
			n, err := w.Write(piece)
			sent.Add(int64(n))
			if err != nil {
				return
			}
		}
	})
	fetcher, _ := reaching(t, h, onTheLoopback, fetch.Times{Whole: 3 * time.Second, Connect: time.Second, Handshake: 3 * time.Second, Head: 3 * time.Second})
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "an answer without end", got, err, domain.ErrFetchTooLarge)
	// What the host got to send is what was read, and what stood in the
	// buffers between the two when the reading stopped.
	if most := int64(8 * domain.FetchedMost); sent.Load() > most {
		t.Errorf("the host sent %d bytes of an answer without end, and at most %d should have been taken", sent.Load(), most)
	}
}

// raw answers a request with bytes of its own, and ends the connection.
func raw(says string) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		conn, pipe, err := w.(http.Hijacker).Hijack()
		if err != nil {
			return
		}
		pipe.WriteString(says)
		pipe.Flush()
		conn.Close()
	}
}

func TestAnAnswerThatIsNotWholeIsNone(t *testing.T) {
	t.Parallel()
	for what, c := range map[string]struct {
		says string
		want error
	}{
		"an answer that ends in the middle of its body": {"HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nshort", domain.ErrFetchCutShort},
		"an answer in pieces, without its last":         {"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5\r\nshort\r\n", domain.ErrFetchCutShort},
		"a head with a line of the host's own":          {"HTTP/1.1 200 OK\r\nA-WORD-OF-THE-HOST'S-OWN\r\n\r\n", domain.ErrFetchSilent},
		"a first line of the host's own":                {"A-WORD-OF-THE-HOST'S-OWN\r\n\r\n", domain.ErrFetchSilent},
		"a head of 64 KiB":                              {"HTTP/1.1 200 OK\r\nX-Long: " + strings.Repeat("a", 64<<10) + "\r\n\r\n", domain.ErrFetchSilent},
		"nothing at all":                                {"", domain.ErrFetchSilent},
	} {
		h := newHost(t, raw(c.says))
		fetcher, _ := reaching(t, h, onTheLoopback, patient)
		got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
		refused(t, what, got, err, c.want)
	}
}

func TestAFetchHasATime(t *testing.T) {
	t.Parallel()
	short := fetch.Times{Whole: 500 * time.Millisecond, Connect: 5 * time.Second, Handshake: 5 * time.Second, Head: 5 * time.Second}
	for what, answer := range map[string]http.HandlerFunc{
		"a host that says nothing": func(w http.ResponseWriter, r *http.Request) {
			select {
			case <-r.Context().Done():
			case <-time.After(20 * time.Second):
			}
		},
		"a host whose answer drips": func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(200)
			for range 400 {
				if _, err := io.WriteString(w, "a drop "); err != nil {
					return
				}
				w.(http.Flusher).Flush()
				time.Sleep(50 * time.Millisecond)
			}
		},
	} {
		h := newHost(t, answer)
		fetcher, _ := reaching(t, h, onTheLoopback, short)
		began := time.Now()
		got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
		refused(t, what, got, err, domain.ErrFetchSlow)
		if took := time.Since(began); took > 5*time.Second {
			t.Errorf("%s: the fetch went on for %v", what, took)
		}
	}
	// The head's own time, with the whole out of reach.
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		select {
		case <-r.Context().Done():
		case <-time.After(20 * time.Second):
		}
	})
	fetcher, _ := reaching(t, h, onTheLoopback, fetch.Times{Whole: 15 * time.Second, Connect: 5 * time.Second, Handshake: 5 * time.Second, Head: 300 * time.Millisecond})
	began := time.Now()
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "a host that sends no head", got, err, domain.ErrFetchSlow)
	if took := time.Since(began); took > 5*time.Second {
		t.Errorf("a host that sends no head was waited for %v", took)
	}
}

// A host that takes the connection and then says nothing, not even how it
// encrypts: the handshake has a time of its own.
func TestAHandshakeHasATime(t *testing.T) {
	t.Parallel()
	mute, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { mute.Close() })
	go func() {
		for {
			conn, err := mute.Accept()
			if err != nil {
				return
			}
			t.Cleanup(func() { conn.Close() })
		}
	}()
	z := newZone(t)
	z.leads(name, addresses("127.0.0.1"))
	fetcher := fetch.Reaching(fetch.Times{Whole: 15 * time.Second, Connect: 5 * time.Second, Handshake: 300 * time.Millisecond, Head: 15 * time.Second},
		onTheLoopback, uint16(mute.Addr().(*net.TCPAddr).Port), z.resolver(), nil)
	began := time.Now()
	got, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "a host that never encrypts", got, err, domain.ErrFetchSlow)
	if took := time.Since(began); took > 5*time.Second {
		t.Errorf("a host that never encrypts was waited for %v", took)
	}
}

// Whoever asked leaving ends the fetch.
func TestWhoeverAskedLeavingEndsTheFetch(t *testing.T) {
	t.Parallel()
	began := make(chan struct{})
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		close(began)
		select {
		case <-r.Context().Done():
		case <-time.After(20 * time.Second):
		}
	})
	fetcher, _ := reaching(t, h, onTheLoopback, patient)
	leaving, leave := context.WithCancel(context.Background())
	go func() {
		<-began
		leave()
	}()
	at := time.Now()
	if _, err := fetcher.Fetch(leaving, hosts, "https://example.com/"); err == nil {
		t.Error("a fetch whose asker left was answered")
	}
	if took := time.Since(at); took > 5*time.Second {
		t.Errorf("the fetch went on for %v after its asker left", took)
	}
}

func TestAHostIsHeldToItsNameByACertificate(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	// A host whose certificate is for another name.
	fetcher, z := reaching(t, h, onTheLoopback, patient)
	z.leads("other.example.org", addresses("127.0.0.1"))
	got, err := fetcher.Fetch(context.Background(), []string{"other.example.org"}, "https://other.example.org/")
	refused(t, "a certificate for another name", got, err, domain.ErrFetchNotTrusted)
	// A host whose certificate no authority of the system's vouches for.
	stranger := fetch.Reaching(patient, onTheLoopback, h.port, z.resolver(), nil)
	got, err = stranger.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "a certificate nobody vouches for", got, err, domain.ErrFetchNotTrusted)
	if saw := h.seen(); len(saw) != 0 {
		t.Errorf("a host that was not trusted was asked %d times", len(saw))
	}
	// A host that does not speak TLS at all.
	plain := httptest.NewServer(http.HandlerFunc(hello))
	t.Cleanup(plain.Close)
	bare := fetch.Reaching(patient, onTheLoopback, uint16(plain.Listener.Addr().(*net.TCPAddr).Port), z.resolver(), h.roots)
	got, err = bare.Fetch(context.Background(), hosts, "https://example.com/")
	refused(t, "a host that does not encrypt", got, err, domain.ErrFetchSilent)
}

func TestWhatIsNotThereIsSaidSo(t *testing.T) {
	t.Parallel()
	h := newHost(t, hello)
	fetcher, z := reaching(t, h, onTheLoopback, patient)
	approved := []string{"nowhere.example.org", "empty.example.org", "closed.example.org"}
	// A name there is none of: it is asked as it is written, and under no
	// suffix of the machine's own after it.
	got, err := fetcher.Fetch(context.Background(), approved, "https://nowhere.example.org/")
	refused(t, "a name there is none of", got, err, domain.ErrFetchNoSuchHost)
	if asked, want := z.wasAsked(), []string{"nowhere.example.org. A", "nowhere.example.org. AAAA"}; !slices.Equal(asked, want) {
		t.Errorf("the name server was asked %q, and should have been asked %q", asked, want)
	}
	// A name with no address.
	z.leads("empty.example.org")
	got, err = fetcher.Fetch(context.Background(), approved, "https://empty.example.org/")
	refused(t, "a name with no address", got, err, domain.ErrFetchNoSuchHost)
	// A host where nothing listens: a port of the loopback that was just
	// given back.
	gone, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	port := uint16(gone.Addr().(*net.TCPAddr).Port)
	gone.Close()
	z.leads("closed.example.org", addresses("127.0.0.1"))
	nobody := fetch.Reaching(patient, onTheLoopback, port, z.resolver(), h.roots)
	got, err = nobody.Fetch(context.Background(), approved, "https://closed.example.org/")
	refused(t, "a host where nothing listens", got, err, domain.ErrFetchSilent)
}

// The hold as the server's own fetcher has it, asked directly: nothing is
// connected to.
func TestAConnectionIsHeldToTheInternetAndTheOnePort(t *testing.T) {
	for _, taken := range [][2]string{
		{"tcp4", "93.184.216.34:443"},
		{"tcp6", "[2606:2800:220:1:248:1893:25c8:1946]:443"},
	} {
		if err := fetch.Held(taken[0], taken[1]); err != nil {
			t.Errorf("a connection to %s over %s was refused: %v", taken[1], taken[0], err)
		}
	}
	for _, refused := range [][2]string{
		// Another port.
		{"tcp4", "93.184.216.34:80"}, {"tcp4", "93.184.216.34:8443"}, {"tcp4", "93.184.216.34:22"}, {"tcp6", "[2606:2800:220:1:248:1893:25c8:1946]:80"},
		// Not the internet's.
		{"tcp4", "127.0.0.1:443"}, {"tcp4", "10.0.0.1:443"}, {"tcp4", "192.168.1.1:443"}, {"tcp4", "169.254.169.254:443"}, {"tcp4", "100.64.0.1:443"},
		{"tcp4", "0.0.0.0:443"}, {"tcp6", "[::1]:443"}, {"tcp6", "[::]:443"}, {"tcp6", "[fd00::1]:443"}, {"tcp6", "[fe80::1]:443"},
		{"tcp6", "[64:ff9b::5db8:d822]:443"}, {"tcp6", "[2002:5db8:d822::1]:443"}, {"tcp6", "[::ffff:93.184.216.34]:443"},
		// A link's own, with its zone.
		{"tcp6", "[fe80::1%lo0]:443"}, {"tcp6", "[2606:2800:220:1:248:1893:25c8:1946%lo0]:443"},
		// Another way to connect, and what is no address.
		{"udp4", "93.184.216.34:443"}, {"unix", "/var/run/docker.sock"}, {"tcp", "93.184.216.34:443"}, {"tcp4", "example.com:443"}, {"tcp4", "93.184.216.34"}, {"tcp4", ""},
	} {
		if err := fetch.Held(refused[0], refused[1]); err != domain.ErrFetchNotOnTheInternet {
			t.Errorf("a connection to %q over %s was answered %v", refused[1], refused[0], err)
		}
	}
}

// What the server's own fetcher hands on to be looked up: the name with a
// dot after it, and the one port whatever port it was handed.
func TestANameIsLookedUpAsItIsWritten(t *testing.T) {
	for handed, want := range map[string]string{
		"lists.example.org:443":  "lists.example.org.:443",
		"lists.example.org.:443": "lists.example.org.:443",
		"lists.example.org:8443": "lists.example.org.:443",
		"lists.example.org:80":   "lists.example.org.:443",
		"93.184.216.34:443":      "93.184.216.34:443",
		"[2606:2800:220:1::1]:1": "[2606:2800:220:1::1]:443",
	} {
		if got, err := fetch.Dialled(handed); err != nil || got != want {
			t.Errorf("%q is handed on as %q, %v, and should be as %q", handed, got, err, want)
		}
	}
	if got, err := fetch.Dialled("lists.example.org"); err != domain.ErrNotAFetchAddress || got != "" {
		t.Errorf("a host without a port is handed on as %q, %v", got, err)
	}
}

// A key is said to the host it is meant for, in a header, and to nobody
// else: a host that sends the fetch elsewhere is the answer, a host that is
// not approved is asked nothing, and a fetch without a key says none.
func TestAKeyIsSaidToItsHostInAHeaderAndToNoOther(t *testing.T) {
	t.Parallel()
	const key = "a-made-up-catalogue-key-0123456789"
	h := newHost(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/moved" {
			w.Header().Set("Location", "https://elsewhere.example.net/takes-the-key")
			w.WriteHeader(http.StatusFound)
			return
		}
		hello(w, r)
	})
	fetcher, _ := reaching(t, h, onTheLoopback, patient)
	if got, err := fetcher.FetchWithKey(context.Background(), hosts, "https://example.com/3/configuration", key); err != nil || got.Status != 200 {
		t.Fatalf("with a key: %d, %v", got.Status, err)
	}
	if got, err := fetcher.FetchWithKey(context.Background(), hosts, "https://example.com/moved", key); err != nil || got.Status != http.StatusFound {
		t.Fatalf("a host that sends the fetch elsewhere: %d, %v", got.Status, err)
	}
	if _, err := fetcher.Fetch(context.Background(), hosts, "https://example.com/t/p/w500/a.jpg"); err != nil {
		t.Fatal(err)
	}
	// A host the key is not for is refused before anything is sent.
	_, err := fetcher.FetchWithKey(context.Background(), hosts, "https://elsewhere.example.net/takes-the-key", key)
	if !errors.Is(err, domain.ErrFetchHostNotApproved) || strings.Contains(err.Error(), key) {
		t.Fatalf("a host that is not approved: %v", err)
	}
	saw := h.seen()
	if len(saw) != 3 {
		t.Fatalf("the host was asked %d times", len(saw))
	}
	for i, want := range []string{"Bearer " + key, "Bearer " + key, ""} {
		if got := saw[i].head.Get("Authorization"); got != want {
			t.Errorf("ask %d said %q for its key", i, got)
		}
		if strings.Contains(saw[i].address, key) {
			t.Errorf("the key is in an address: %s", saw[i].address)
		}
	}
}
