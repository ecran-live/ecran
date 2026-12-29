package domain

import (
	"context"
	"net/netip"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"
)

// What a file plugin wants fetched is asked of the internet on the word of
// a file somebody else wrote. (The one thing the server asks by itself,
// whether a newer version of it is out, goes the same way: release.go.) So the
// word is held twice: the address as it is written, before anything is
// looked up, and every address a connection is about to be made to, after.

const (
	// FileHostsMost is the most hosts a file is approved for.
	FileHostsMost = 4
	// FetchWait is the most one fetch takes, from the name looked up to the
	// last byte read. It runs inside the time a file has for its ask.
	FetchWait = 20 * time.Second
	// FetchPort is the one port a fetch is made to.
	FetchPort = 443
	// FetchUserAgent is what a fetch says it is: that it is made for a file
	// plugin of an Ecran server, and where to read what that is. Never the
	// server's version, and nothing of the file or the home.
	FetchUserAgent = "Ecran-plugin/1 (https://ecran.live)"
)

// Internet is how the server asks the internet: for a file plugin, and for
// itself at the one host it asks whether a newer version is out.
type Internet interface {
	// Fetch fetches an address for a file that is approved for these hosts:
	// one GET over HTTPS to one of them, by its exact name, at an address
	// that OnTheInternet takes. It answers the host's status and its bytes,
	// at most FetchedMost of them, or one of the ErrFetch… sentences, whose
	// words are told to the file: none carries anything of the host's.
	Fetch(ctx context.Context, approved []string, address string) (Fetched, error)
}

// ReadFetchHost is a host a file may be approved for, as its name is
// written: a name of the internet's in ASCII, of two labels or more, the
// last one beginning with a letter, and no dot after it. It is given back in
// small letters.
//
// An address written as numbers is no name, in any of the ways a system
// reads one ("127.0.0.1", "2130706433", "0x7f000001", "127.1"): each ends in
// a label that begins with a digit, or has no dot at all. A name that is not
// ASCII is written as the internet carries it ("xn--…").
func ReadFetchHost(given string) (string, bool) {
	if !isHostName(given) || !strings.Contains(given, ".") {
		return "", false
	}
	last := given[strings.LastIndexByte(given, '.')+1:]
	if first := last[0] | 0x20; first < 'a' || first > 'z' {
		return "", false
	}
	return strings.ToLower(given), true
}

// ReadFetchAddress is an address a file asked for, held to what a file may
// ask: "https://", one of the hosts the file was approved for by its exact
// name, no user, no port but FetchPort, a path, and a query in visible
// ASCII. It is given back as it is fetched: what stands after a "#" is
// sent to nobody.
//
// Nothing is looked up here, and an approved name says nothing of where it
// leads: that is held at the connection (OnTheInternet).
func ReadFetchAddress(given string, approved []string) (string, error) {
	if len(given) > FetchAddressMost {
		return "", ErrNotAFetchAddress
	}
	u, err := url.Parse(given)
	if err != nil || u.Scheme != "https" || u.Opaque != "" || u.User != nil {
		return "", ErrNotAFetchAddress
	}
	if port := u.Port(); port != "" && port != strconv.Itoa(FetchPort) {
		return "", ErrNotAFetchAddress
	}
	// A name is compared as ASCII and only then made small: a letter from
	// elsewhere that turns into an ASCII one is not that name.
	host := u.Hostname()
	if !isHostName(host) {
		return "", ErrNotAFetchAddress
	}
	host = strings.ToLower(host)
	if !slices.Contains(approved, host) {
		return "", ErrFetchHostNotApproved
	}
	for _, b := range []byte(u.RawQuery) {
		if b <= ' ' || b >= 0x7f {
			return "", ErrNotAFetchAddress
		}
	}
	address := "https://" + host + u.EscapedPath()
	if u.Path == "" {
		address += "/"
	}
	if u.RawQuery != "" {
		address += "?" + u.RawQuery
	}
	return address, nil
}

// What is not the internet's, of IPv4: every block that IANA's registry of
// special-purpose addresses says is not reachable from everywhere, whole,
// and the addresses of multicast, which it does not list.
//
// 192.0.0.0/24 is refused whole, though two addresses in it are said to be
// reachable (each answers a protocol of its own, and no web server is
// there). The registry's three blocks that are reachable and stay taken are
// 192.31.196.0/24, 192.52.193.0/24 and 192.175.48.0/24.
var notTheInternets4 = []netip.Prefix{
	netip.MustParsePrefix("0.0.0.0/8"),       // "this network"
	netip.MustParsePrefix("10.0.0.0/8"),      // a private network
	netip.MustParsePrefix("100.64.0.0/10"),   // shared by a carrier, or an overlay network
	netip.MustParsePrefix("127.0.0.0/8"),     // this machine
	netip.MustParsePrefix("169.254.0.0/16"),  // a link's own; a cloud's metadata
	netip.MustParsePrefix("172.16.0.0/12"),   // a private network
	netip.MustParsePrefix("192.0.0.0/24"),    // protocols' own assignments
	netip.MustParsePrefix("192.0.2.0/24"),    // documentation
	netip.MustParsePrefix("192.88.99.0/24"),  // 6to4's relays, no longer
	netip.MustParsePrefix("192.168.0.0/16"),  // a private network
	netip.MustParsePrefix("198.18.0.0/15"),   // benchmarking
	netip.MustParsePrefix("198.51.100.0/24"), // documentation
	netip.MustParsePrefix("203.0.113.0/24"),  // documentation
	netip.MustParsePrefix("224.0.0.0/4"),     // multicast
	netip.MustParsePrefix("240.0.0.0/4"),     // reserved; the broadcast address
}

// Of IPv6 the internet's addresses are in one block, and what is outside it
// is refused without a list: this machine, a link's own, a private network,
// multicast, an IPv4 address written inside an IPv6 one, and the prefixes
// that stand for IPv4 addresses behind a translator.
var theInternets6 = netip.MustParsePrefix("2000::/3")

// What is not the internet's inside that block: every block of IANA's
// registry there, whole, whatever it says of the block's parts.
var notTheInternets6 = []netip.Prefix{
	netip.MustParsePrefix("2001::/23"),         // protocols' own assignments; Teredo
	netip.MustParsePrefix("2001:db8::/32"),     // documentation
	netip.MustParsePrefix("2002::/16"),         // 6to4: an IPv4 address inside
	netip.MustParsePrefix("2620:4f:8000::/48"), // a service of the name system's own
	netip.MustParsePrefix("3fff::/20"),         // documentation
}

// OnTheInternet says whether an address is one of the internet's that
// everybody reaches, which is where the server fetches from for a file and
// nowhere else. It is held to the address a connection is about to be made
// to, after any name was looked up, every time: a name whose answer changes
// cannot take the server elsewhere.
//
// The list is the server's own, written from IANA's two registries of
// special-purpose addresses, and not what Go calls private or a link's own:
// those leave out the range carriers share, "this network", the blocks for
// documentation and benchmarking, what is reserved, and the prefixes that
// carry an IPv4 address inside an IPv6 one.
//
// An address with a zone is a link's own, and no block holds one: it is
// refused with everything outside the internet's block, as no address at all
// is. An IPv4 address written inside an IPv6 one is refused as it stands: a
// connection to one is made to the IPv4 address, and it is that one which is
// asked about here.
func OnTheInternet(ip netip.Addr) bool {
	if ip.Is4() {
		return !within(notTheInternets4, ip)
	}
	return theInternets6.Contains(ip) && !within(notTheInternets6, ip)
}

func within(blocks []netip.Prefix, ip netip.Addr) bool {
	for _, block := range blocks {
		if block.Contains(ip) {
			return true
		}
	}
	return false
}
