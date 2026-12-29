package domain_test

import (
	"errors"
	"net/netip"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// The list, held to IANA's two registries of special-purpose addresses as
// they stand: every block of them, at its first address and its last, and
// the address before and after where that one is the internet's.
func TestWhatIsNotTheInternetsIsRefused(t *testing.T) {
	for _, refused := range []string{
		// "This network", and the address that stands for any.
		"0.0.0.0", "0.1.2.3", "0.255.255.255",
		// Private networks.
		"10.0.0.0", "10.1.2.3", "10.255.255.255", "172.16.0.0", "172.31.255.255", "192.168.0.0", "192.168.1.1", "192.168.255.255",
		// Shared by a carrier, and by overlay networks.
		"100.64.0.0", "100.64.0.1", "100.127.255.255",
		// This machine.
		"127.0.0.0", "127.0.0.1", "127.255.255.255",
		// A link's own: a cloud's metadata is here.
		"169.254.0.0", "169.254.169.254", "169.254.255.255",
		// Protocols' own assignments, whole: the dummy address, the two
		// that find a translator, and the two that are said to be reachable.
		"192.0.0.0", "192.0.0.8", "192.0.0.9", "192.0.0.10", "192.0.0.170", "192.0.0.171", "192.0.0.255",
		// Documentation.
		"192.0.2.0", "192.0.2.10", "192.0.2.255", "198.51.100.0", "198.51.100.7", "198.51.100.255", "203.0.113.0", "203.0.113.9", "203.0.113.255",
		// 6to4's relays, no longer; one address in it has another use.
		"192.88.99.0", "192.88.99.2", "192.88.99.255",
		// Benchmarking.
		"198.18.0.0", "198.19.255.255",
		// Multicast.
		"224.0.0.0", "224.0.0.251", "239.255.255.250", "239.255.255.255",
		// Reserved, and the broadcast address.
		"240.0.0.0", "240.0.0.1", "255.255.255.254", "255.255.255.255",

		// IPv6 outside the internet's one block: any, this machine, an IPv4
		// address written inside (two ways), a translator's prefixes, the
		// block that is discarded and its dummy prefix, a router's own, a
		// private network, a link's own, a site's own of old, multicast.
		"::", "::1", "::ffff:127.0.0.1", "::ffff:93.184.216.34", "::127.0.0.1", "::93.184.216.34",
		"64:ff9b::7f00:1", "64:ff9b::5db8:d822", "64:ff9b:1::1", "100::1", "100:0:0:1::1",
		"1fff:ffff:ffff:ffff:ffff:ffff:ffff:ffff", "4000::", "5f00::1", "fc00::1", "fd00:ec2::254", "fdff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
		"fe80::1", "febf:ffff:ffff:ffff:ffff:ffff:ffff:ffff", "fec0::1", "ff02::fb", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
		// Inside that block: protocols' own assignments whole (Teredo, the
		// anycast addresses, benchmarking, a relay's, a service of the name
		// system's, identifiers that are no addresses), documentation
		// twice, 6to4, the name system's other service.
		"2001::", "2001::1", "2001:0:5db8:d822::1", "2001:1::1", "2001:1::2", "2001:1::3", "2001:2::1", "2001:3::1", "2001:4:112::1",
		"2001:10::1", "2001:20::1", "2001:30::1", "2001:1ff:ffff:ffff:ffff:ffff:ffff:ffff",
		"2001:db8::", "2001:db8::1", "2001:db8:ffff:ffff:ffff:ffff:ffff:ffff",
		"2002::", "2002:7f00:1::", "2002:5db8:d822::1", "2002:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
		"2620:4f:8000::", "2620:4f:8000::1", "2620:4f:8000:ffff:ffff:ffff:ffff:ffff",
		"3fff::", "3fff::1", "3fff:fff:ffff:ffff:ffff:ffff:ffff:ffff",
		// An address with a zone is a link's own, wherever it says it is.
		"fe80::1%eth0", "2606:4700:4700::1111%eth0",
	} {
		if domain.OnTheInternet(netip.MustParseAddr(refused)) {
			t.Errorf("%s is taken for an address of the internet's", refused)
		}
	}
	for _, taken := range []string{
		// Around each block that is refused.
		"1.0.0.0", "9.255.255.255", "11.0.0.0", "100.63.255.255", "100.128.0.0", "126.255.255.255", "128.0.0.0",
		"169.253.255.255", "169.255.0.0", "172.15.255.255", "172.32.0.0", "191.255.255.255", "192.0.1.0", "192.0.1.255", "192.0.3.0",
		"192.88.98.255", "192.88.100.0", "192.167.255.255", "192.169.0.0", "198.17.255.255", "198.20.0.0",
		"198.51.99.255", "198.51.101.0", "203.0.112.255", "203.0.114.0", "223.255.255.255",
		// The registry's three blocks that it says everybody reaches.
		"192.31.196.1", "192.52.193.1", "192.175.48.1",
		// Hosts as there are.
		"8.8.8.8", "93.184.216.34", "185.15.59.224",
		"2000::", "2000::1", "2001:200::", "2001:db7:ffff:ffff:ffff:ffff:ffff:ffff", "2001:db9::", "2001:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
		"2003::", "2606:2800:220:1:248:1893:25c8:1946", "2620:4f:7fff:ffff:ffff:ffff:ffff:ffff", "2620:4f:8001::",
		"2a00:1450:4001:81b::200e", "2a02:ec80:300:ed1a::1", "3ffe:ffff:ffff:ffff:ffff:ffff:ffff:ffff", "3fff:1000::",
		"3fff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
	} {
		if !domain.OnTheInternet(netip.MustParseAddr(taken)) {
			t.Errorf("%s is refused, and is an address of the internet's", taken)
		}
	}
	if domain.OnTheInternet(netip.Addr{}) {
		t.Error("no address at all is taken for one of the internet's")
	}
}

func TestAHostAFileMayBeApprovedForIsAName(t *testing.T) {
	for given, want := range map[string]string{
		"lists.example.org":                  "lists.example.org",
		"Lists.Example.ORG":                  "lists.example.org",
		"example.org":                        "example.org",
		"a-b.c-d.example":                    "a-b.c-d.example",
		"query.wikidata.org":                 "query.wikidata.org",
		"xn--bcher-kva.example":              "xn--bcher-kva.example",
		"1.2.3.example":                      "1.2.3.example",
		"lists.example.xn--p1ai":             "lists.example.xn--p1ai",
		strings.Repeat("a", 63) + ".example": strings.Repeat("a", 63) + ".example",
	} {
		if got, ok := domain.ReadFetchHost(given); !ok || got != want {
			t.Errorf("%q is read as %q, %v", given, got, ok)
		}
	}
	for _, bad := range []string{
		"", ".", "localhost", "example", "lists.example.org.", ".example.org", "lists..example.org",
		// An address, in each way a system reads one.
		"127.0.0.1", "2130706433", "0x7f000001", "017700000001", "0177.0.0.1", "127.1", "0", "1.2.3.4", "lists.example.0x7f",
		"::1", "[::1]", "::ffff:127.0.0.1", "fe80::1%eth0",
		// A name and something more.
		"lists.example.org:443", "lists.example.org/", "https://lists.example.org", "user@lists.example.org", "lists.example.org?",
		"lists.example.org ", " lists.example.org", "lists.exam ple.org", "lists.example.org\n", "lists.example.org\x00",
		"*.example.org", "lists_a.example.org", "-lists.example.org", "lists-.example.org",
		// A name that is not ASCII, and a letter from elsewhere that turns
		// into an ASCII one.
		"b\u00fccher.example", "\u212aino.example.org", "lists.example.\u043e\u0440\u0433",
		strings.Repeat("a", 64) + ".example", strings.Repeat("a.", 127) + "example",
	} {
		if got, ok := domain.ReadFetchHost(bad); ok {
			t.Errorf("%q is taken for a host a file may be approved for, as %q", bad, got)
		}
	}
}

func TestAnAddressAFileAsksForIsHeldAsItIsWritten(t *testing.T) {
	approved := []string{"lists.example.org", "kino.example.org"}
	for given, want := range map[string]string{
		"https://lists.example.org":                              "https://lists.example.org/",
		"https://lists.example.org/":                             "https://lists.example.org/",
		"https://lists.example.org/films?year=2031&kind=a":       "https://lists.example.org/films?year=2031&kind=a",
		"HTTPS://Lists.Example.ORG/Films":                        "https://lists.example.org/Films",
		"https://lists.example.org:443/films":                    "https://lists.example.org/films",
		"https://lists.example.org/a%20b/%2e%2e/c":               "https://lists.example.org/a%20b/%2e%2e/c",
		"https://lists.example.org/a b/c":                        "https://lists.example.org/a%20b/c",
		"https://lists.example.org:/films":                       "https://lists.example.org/films",
		"https://lists.example.org/films?q=a%20b#the-third":      "https://lists.example.org/films?q=a%20b",
		"https://lists.example.org?year=2031":                    "https://lists.example.org/?year=2031",
		"https://kino.example.org/sparql?query=SELECT%20%3Ffilm": "https://kino.example.org/sparql?query=SELECT%20%3Ffilm",
	} {
		if got, err := domain.ReadFetchAddress(given, approved); err != nil || got != want {
			t.Errorf("%q is read as %q, %v, and should be %q", given, got, err, want)
		}
	}
	for given, want := range map[string]error{
		// Another host: its exact name alone.
		"https://example.org/":                     domain.ErrFetchHostNotApproved,
		"https://www.lists.example.org/":           domain.ErrFetchHostNotApproved,
		"https://lists.example.org.evil.example/":  domain.ErrFetchHostNotApproved,
		"https://evil.example/lists.example.org":   domain.ErrFetchHostNotApproved,
		"https://evil.example/?lists.example.org":  domain.ErrFetchHostNotApproved,
		"https://evil.example#@lists.example.org/": domain.ErrFetchHostNotApproved,
		"https://localhost/":                       domain.ErrFetchHostNotApproved,
		"https://127.0.0.1/":                       domain.ErrFetchHostNotApproved,
		"https://2130706433/":                      domain.ErrFetchHostNotApproved,
		// A name with a dot after it is another way to write it, not it.
		"https://lists.example.org./": domain.ErrNotAFetchAddress,
		// Not https.
		"http://lists.example.org/": domain.ErrNotAFetchAddress,
		"ftp://lists.example.org/":  domain.ErrNotAFetchAddress,
		"file:///etc/hosts":         domain.ErrNotAFetchAddress,
		"//lists.example.org/":      domain.ErrNotAFetchAddress,
		"lists.example.org/films":   domain.ErrNotAFetchAddress,
		"/films":                    domain.ErrNotAFetchAddress,
		"":                          domain.ErrNotAFetchAddress,
		"https:lists.example.org":   domain.ErrNotAFetchAddress,
		"https:///films":            domain.ErrNotAFetchAddress,
		// A user, which Go would send as a header.
		"https://user:word@lists.example.org/":         domain.ErrNotAFetchAddress,
		"https://lists.example.org@lists.example.org/": domain.ErrNotAFetchAddress,
		"https://@lists.example.org/":                  domain.ErrNotAFetchAddress,
		// Another port.
		"https://lists.example.org:8443/": domain.ErrNotAFetchAddress,
		"https://lists.example.org:80/":   domain.ErrNotAFetchAddress,
		"https://lists.example.org:0443/": domain.ErrNotAFetchAddress,
		// A host that is no name.
		"https://[::1]/":                           domain.ErrNotAFetchAddress,
		"https://[::ffff:127.0.0.1]/":              domain.ErrNotAFetchAddress,
		"https://[fe80::1%25eth0]/":                domain.ErrNotAFetchAddress,
		"https://b\u00fccher.example/":             domain.ErrNotAFetchAddress,
		"https://\u212aino.example.org/":           domain.ErrNotAFetchAddress,
		`https://evil.example\@lists.example.org/`: domain.ErrNotAFetchAddress,
		"https://lists.exam ple.org/":              domain.ErrNotAFetchAddress,
		// What would be a line of its own in what is sent.
		"https://lists.example.org/films\r\nHost: evil.example": domain.ErrNotAFetchAddress,
		"https://lists.example.org/films?a=b c":                 domain.ErrNotAFetchAddress,
		"https://lists.example.org/films?a=\u00e9":              domain.ErrNotAFetchAddress,
		"https://lists.example.org/films?a=\x7f":                domain.ErrNotAFetchAddress,
		"https://lists.example.org/%zz":                         domain.ErrNotAFetchAddress,
		// Longer than an address may be.
		"https://lists.example.org/" + strings.Repeat("a", domain.FetchAddressMost): domain.ErrNotAFetchAddress,
	} {
		if got, err := domain.ReadFetchAddress(given, approved); !errors.Is(err, want) || got != "" {
			t.Errorf("%q is read as %q, %v, and should be refused: %v", given, got, err, want)
		}
	}
	// A file approved for nothing fetches nothing.
	if _, err := domain.ReadFetchAddress("https://lists.example.org/", nil); !errors.Is(err, domain.ErrFetchHostNotApproved) {
		t.Errorf("a file approved for no host was answered %v", err)
	}
}

// What a fetch says as it fails is told to a file, and may be shown and
// logged: no sentence of the list has a place in it for anything of anybody
// else's.
func TestAFetchsSentencesAreTheServersOwn(t *testing.T) {
	for _, sentence := range []error{
		domain.ErrNotAFetchAddress, domain.ErrFetchHostNotApproved, domain.ErrFetchNotOnTheInternet, domain.ErrFetchNoSuchHost,
		domain.ErrFetchNotTrusted, domain.ErrFetchSilent, domain.ErrFetchSlow, domain.ErrFetchPacked, domain.ErrFetchTooLarge, domain.ErrFetchCutShort,
	} {
		text := sentence.Error()
		if errors.Unwrap(sentence) != nil || strings.ContainsAny(text, "%\n\r") || len(text) > 200 {
			t.Errorf("%q is no sentence of the server's own", text)
		}
	}
}
