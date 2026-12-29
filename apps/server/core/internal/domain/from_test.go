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
	if nowhere := (domain.From{}); nowhere.Home || nowhere.Network() != "" || nowhere.String() != "" {
		t.Errorf("no address: %+v", nowhere)
	}
}
