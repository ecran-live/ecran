package fetch

import (
	"context"
	"crypto/x509"
	"errors"
	"net"
	"net/netip"

	"ecran.live/server/internal/domain"
)

// Reaching is a fetcher of a test's own: its host stands on the test's
// loopback, on a port of its own, behind a name server and an authority that
// the test made up. Where public is nil, what is the internet's is the
// domain's own list, as the server's fetcher has it.
func Reaching(times Times, public func(netip.Addr) bool, port uint16, resolver *net.Resolver, roots *x509.CertPool) *Fetcher {
	if public == nil {
		public = domain.OnTheInternet
	}
	return made(times, reach{public: public, port: port, resolver: resolver, roots: roots}, domain.FetchUserAgent)
}

// ReachingForTheServer is the same, as the fetcher for what the server asks
// by itself is made.
func ReachingForTheServer(times Times, public func(netip.Addr) bool, port uint16, resolver *net.Resolver, roots *x509.CertPool) *Fetcher {
	if public == nil {
		public = domain.OnTheInternet
	}
	return forTheServer(times, reach{public: public, port: port, resolver: resolver, roots: roots})
}

// theServers is the reach of the server's own fetcher.
var theServers = reach{public: domain.OnTheInternet, port: domain.FetchPort}

// Held is the hold of a connection about to be made, as the server's own
// fetcher has it.
func Held(network, address string) error {
	return theServers.held(context.Background(), network, address, nil)
}

// Dialled is what the server's own fetcher hands on to be looked up and
// connected to, for an address it was handed.
func Dialled(address string) (string, error) {
	var handed string
	_, err := theServers.dial(func(_ context.Context, _, address string) (net.Conn, error) {
		handed = address
		return nil, errNotInThisTest
	})(context.Background(), "tcp", address)
	if !errors.Is(err, errNotInThisTest) {
		return "", err
	}
	return handed, nil
}

var errNotInThisTest = errors.New("not in this test")
