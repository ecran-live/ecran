package domain_test

import (
	"net/netip"
	"testing"

	"ecran.live/server/internal/domain"
)

// What is at home is this machine, a private address and a link's own. Not
// the range carriers and overlay networks share, where who asks is not in
// the home; and not what a proxy passed on without saying from where.
func TestWhereTheHomeEnds(t *testing.T) {
	for address, want := range map[string]struct {
		home    bool
		network string
	}{
		"127.0.0.1":           {true, "home"},
		"::1":                 {true, "home"},
		"10.1.2.3":            {true, "home"},
		"172.16.0.1":          {true, "home"},
		"172.31.255.254":      {true, "home"},
		"192.168.0.20":        {true, "home"},
		"::ffff:192.168.0.20": {true, "home"},
		"fd12:3456::1":        {true, "home"},
		"169.254.1.1":         {true, "home"},
		"fe80::1":             {true, "home"},
		"100.64.0.5":          {false, "100.64.0.5"},
		"172.32.0.1":          {false, "172.32.0.1"},
		"192.0.2.10":          {false, "192.0.2.10"},
		"::ffff:203.0.113.7":  {false, "203.0.113.7"},
		"0.0.0.0":             {false, "0.0.0.0"},
		"2001:db8:1:2::10":    {false, "2001:db8:1:2::/64"},
		"2001:db8:1:2:ff::1":  {false, "2001:db8:1:2::/64"},
		"2001:db8:1:3::10":    {false, "2001:db8:1:3::/64"},
	} {
		from := domain.CameFrom(netip.MustParseAddr(address))
		if from.Home != want.home || from.Network() != want.network {
			t.Errorf("%s: at home %v, counted as %q", address, from.Home, from.Network())
		}
	}
	passed := domain.PassedOnBy(netip.MustParseAddr("127.0.0.1"))
	if passed.Home || passed.Network() != "127.0.0.1" || passed.String() != "127.0.0.1" {
		t.Errorf("what a proxy passed on: %+v, counted as %q", passed, passed.Network())
	}
	if nowhere := (domain.From{}); nowhere.Home || nowhere.Here || nowhere.Network() != "" || nowhere.String() != "" {
		t.Errorf("no address: %+v", nowhere)
	}
}

// On this machine itself is the loopback and nothing else: no other
// machine's connection comes from it. What a proxy passed on is there only
// where the proxy is too.
func TestThisMachineIsTheLoopbackAlone(t *testing.T) {
	at := netip.MustParseAddr
	for address, here := range map[string]bool{
		"127.0.0.1": true, "127.8.9.10": true, "::1": true, "::ffff:127.0.0.1": true,
		"192.168.0.20": false, "10.0.0.1": false, "169.254.1.1": false, "fe80::1": false, "fd12:3456::1": false,
		"100.64.0.5": false, "203.0.113.7": false, "0.0.0.0": false, "::": false, "::ffff:192.168.0.20": false,
	} {
		if from := domain.CameFrom(at(address)); from.Here != here || here && !from.Home {
			t.Errorf("%s: on this machine %v, at home %v", address, from.Here, from.Home)
		}
	}
	for _, c := range []struct {
		caller, proxy string
		here, home    bool
	}{
		{"127.0.0.1", "127.0.0.1", true, true}, {"::1", "::ffff:127.0.0.1", true, true}, {"127.0.0.1", "::1", true, true},
		// A proxy on another machine says its own loopback: at home, as it
		// was, and not here.
		{"127.0.0.1", "10.0.0.80", false, true}, {"::1", "192.168.0.2", false, true}, {"127.0.0.1", "203.0.113.7", false, true},
		{"192.168.0.20", "127.0.0.1", false, true}, {"203.0.113.7", "127.0.0.1", false, false},
	} {
		if from := domain.PassedOn(at(c.caller), at(c.proxy)); from.Here != c.here || from.Home != c.home || from.String() != at(c.caller).Unmap().String() {
			t.Errorf("%s, passed on by %s: %+v", c.caller, c.proxy, from)
		}
	}
	if passed := domain.PassedOnBy(at("127.0.0.1")); passed.Here {
		t.Error("a caller of whom a proxy said nothing is on this machine")
	}
}
