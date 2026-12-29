// Package fetch asks the internet: for what a file plugin wants fetched, and
// for the one thing the server asks by itself, whether a newer version of it
// is out. It is the one place of the server that asks the internet anything.
//
// It asks on the word of a file somebody else wrote, so the word is held
// twice. The address is held as it is written, before anything is looked up:
// https, a host the file was approved for by its exact name, no user, the one
// port. And every address a connection is about to be made to is held again,
// after the name was looked up: one of the internet's, or refused. A name
// says nothing of where it leads, and may lead somewhere else the next time
// it is asked.
//
// What comes back is a status and bytes, within a size and a time. What goes
// wrong is said in a sentence of the server's own: an error of Go's carries
// the address dialled, the machine's own resolver's address and bytes of the
// host's, and none of it leaves this package.
package fetch

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"io"
	"net"
	"net/http"
	"net/netip"
	"strconv"
	"strings"
	"syscall"
	"time"

	"ecran.live/server/internal/domain"
)

// Times are how long a fetch is given.
type Times struct {
	// Whole is the fetch from its first step to the last byte read.
	Whole time.Duration
	// Connect, Handshake and Head are a connection made, encrypted, and
	// answered with a head: each within the whole.
	Connect, Handshake, Head time.Duration
}

// DefaultTimes are the times the server runs with.
var DefaultTimes = Times{Whole: domain.FetchWait, Connect: 10 * time.Second, Handshake: 10 * time.Second, Head: domain.FetchWait}

// headMost is the most read of an answer's head.
const headMost = 16 << 10

// accept is what a fetch says it would like: a file reads an answer as JSON
// or as text.
const accept = "application/json, */*;q=0.1"

// Fetcher fetches: for file plugins, or for the server itself.
type Fetcher struct {
	client *http.Client
	times  Times
	// says is what a fetch says it is.
	says string
}

// The fetcher is the domain's port for the internet, and for the internet
// asked with a key.
var _ domain.KeyedInternet = (*Fetcher)(nil)

// reach is where a fetch may lead and how it gets there. The server's own
// is the internet's addresses, the one port, the system's resolver and the
// system's trusted authorities; a test's is a host on its own loopback.
type reach struct {
	public   func(netip.Addr) bool
	port     uint16
	resolver *net.Resolver
	roots    *x509.CertPool
}

// New is the fetcher for file plugins, with its times.
func New(times Times) *Fetcher {
	return made(times, reach{public: domain.OnTheInternet, port: domain.FetchPort}, domain.FetchUserAgent)
}

// NewForTheServer is the fetcher for what the server asks by itself. It is
// held in everything as a file plugin's is; it differs in what it says it
// is, which is no file plugin's.
func NewForTheServer(times Times) *Fetcher {
	return forTheServer(times, reach{public: domain.OnTheInternet, port: domain.FetchPort})
}

func forTheServer(times Times, to reach) *Fetcher {
	return made(times, to, domain.UpdatesUserAgent)
}

func made(times Times, to reach, says string) *Fetcher {
	// Where the system trusts no authority, the build's own are used.
	ownAuthorities()
	dialer := &net.Dialer{Timeout: times.Connect, Resolver: to.resolver, ControlContext: to.held}
	transport := &http.Transport{
		// No proxy, whatever the environment says: with one, the address
		// held would be the proxy's, and the name would be looked up by
		// somebody else.
		Proxy:       nil,
		DialContext: to.dial(dialer.DialContext),
		// The host is held to its name by the authorities the system
		// trusts, or the build's own where the system has none.
		TLSClientConfig:     &tls.Config{RootCAs: to.roots, MinVersion: tls.VersionTLS12},
		TLSHandshakeTimeout: times.Handshake,
		// A connection each fetch: one that is kept is not held again.
		DisableKeepAlives: true,
		// An answer is read as it was sent, and counted so: none is asked
		// to be packed, and none is unpacked.
		DisableCompression:     true,
		ResponseHeaderTimeout:  times.Head,
		MaxResponseHeaderBytes: headMost,
	}
	return &Fetcher{
		client: &http.Client{
			Transport: transport,
			// A redirect is not followed: it is the answer. Go's own
			// following would connect again, tell the second host the first
			// address, and take the file where it was not approved for.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		times: times,
		says:  says,
	}
}

// dial hands a host on to be looked up as it is written, a dot after its
// name: without one a resolver that finds nothing asks again under the
// machine's own search suffix, and a file's host is then asked of the home's
// name server as a name of the home's. The dot changes neither the name the
// host is sent nor the one its certificate is held to. The port is the
// fetch's own, whatever it was handed.
func (r reach) dial(next func(ctx context.Context, network, address string) (net.Conn, error)) func(ctx context.Context, network, address string) (net.Conn, error) {
	return func(ctx context.Context, network, address string) (net.Conn, error) {
		host, _, err := net.SplitHostPort(address)
		if err != nil {
			return nil, domain.ErrNotAFetchAddress
		}
		if _, err := netip.ParseAddr(host); err != nil && !strings.HasSuffix(host, ".") {
			host += "."
		}
		return next(ctx, network, net.JoinHostPort(host, strconv.Itoa(int(r.port))))
	}
}

// held holds a connection to the address it is about to be made to, after
// any name was looked up, for every address a name has: whatever a name
// says, the server connects to an address of the internet's, on the one
// port, and nowhere else. An IPv4 address written inside an IPv6 one arrives
// here as the IPv4 address it is, and a link's own with its zone.
func (r reach) held(_ context.Context, network, address string, _ syscall.RawConn) error {
	if network != "tcp4" && network != "tcp6" {
		return domain.ErrFetchNotOnTheInternet
	}
	to, err := netip.ParseAddrPort(address)
	if err != nil || to.Port() != r.port || !r.public(to.Addr()) {
		return domain.ErrFetchNotOnTheInternet
	}
	return nil
}

// Fetch is one GET for a file approved for these hosts, or for the server
// at its one.
func (f *Fetcher) Fetch(ctx context.Context, approved []string, address string) (domain.Fetched, error) {
	return f.fetch(ctx, approved, address, "")
}

// FetchWithKey is one GET as Fetch's, the key said to the host in the
// Authorization header. The address is held to the approved hosts before
// anything is sent, and a redirect is the answer and is not followed: the
// key reaches the host it was meant for and no other. It is in no address
// and in no error.
func (f *Fetcher) FetchWithKey(ctx context.Context, approved []string, address, key string) (domain.Fetched, error) {
	return f.fetch(ctx, approved, address, key)
}

func (f *Fetcher) fetch(ctx context.Context, approved []string, address, key string) (domain.Fetched, error) {
	address, err := domain.ReadFetchAddress(address, approved)
	if err != nil {
		return domain.Fetched{}, err
	}
	ctx, cancel := context.WithTimeout(ctx, f.times.Whole)
	defer cancel()
	request, err := http.NewRequestWithContext(ctx, http.MethodGet, address, nil)
	if err != nil {
		return domain.Fetched{}, domain.ErrNotAFetchAddress
	}
	// What a host is told beyond the address: what asks, and what it would
	// like. Nothing of the file, the server's version, a device or the home.
	request.Header.Set("User-Agent", f.says)
	request.Header.Set("Accept", accept)
	if key != "" {
		request.Header.Set("Authorization", "Bearer "+key)
	}

	response, err := f.client.Do(request)
	if err != nil {
		return domain.Fetched{}, said(ctx, err)
	}
	defer response.Body.Close()
	for _, packing := range response.Header.Values("Content-Encoding") {
		if packing != "" && !strings.EqualFold(packing, "identity") {
			return domain.Fetched{}, domain.ErrFetchPacked
		}
	}
	if response.ContentLength > domain.FetchedMost {
		return domain.Fetched{}, domain.ErrFetchTooLarge
	}
	body, err := io.ReadAll(io.LimitReader(response.Body, domain.FetchedMost+1))
	if err != nil {
		// A body cut short is an error only here, after a status of 200: the
		// file is handed nothing of it.
		if ctx.Err() != nil {
			return domain.Fetched{}, domain.ErrFetchSlow
		}
		return domain.Fetched{}, domain.ErrFetchCutShort
	}
	if len(body) > domain.FetchedMost {
		return domain.Fetched{}, domain.ErrFetchTooLarge
	}
	return domain.Fetched{Status: response.StatusCode, Body: body}, nil
}

// said is what a fetch that had no answer comes to: one sentence of the
// domain's short list, and nothing of the error itself.
func said(ctx context.Context, err error) error {
	var name *net.DNSError
	var certificate *tls.CertificateVerificationError
	var clock net.Error
	switch {
	case errors.Is(err, domain.ErrFetchNotOnTheInternet):
		return domain.ErrFetchNotOnTheInternet
	case ctx.Err() != nil:
		return domain.ErrFetchSlow
	case errors.As(err, &certificate):
		return domain.ErrFetchNotTrusted
	case errors.As(err, &name) && name.IsNotFound:
		return domain.ErrFetchNoSuchHost
	case errors.As(err, &clock) && clock.Timeout():
		return domain.ErrFetchSlow
	}
	return domain.ErrFetchSilent
}
