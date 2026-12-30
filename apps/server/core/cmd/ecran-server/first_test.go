package main

import (
	"errors"
	"io"
	"net"
	"net/http"
	"net/netip"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/announce"
)

// A server without an owner says where a browser opens it, and names only
// where its word is taken from: this machine and the home's network.
func TestAFirstStartNamesWhereItIsOpened(t *testing.T) {
	home := func() ([]announce.Network, error) {
		return []announce.Network{
			{Name: "one", Addresses: []netip.Prefix{netip.MustParsePrefix("192.168.1.20/24")}},
			{Name: "two", Addresses: []netip.Prefix{netip.MustParsePrefix("10.0.0.7/8"), netip.MustParsePrefix("10.0.0.8/8")}},
		}, nil
	}
	many := func() ([]announce.Network, error) {
		var one announce.Network
		for i := range 8 {
			one.Addresses = append(one.Addresses, netip.PrefixFrom(netip.AddrFrom4([4]byte{10, 0, 0, byte(i + 1)}), 8))
		}
		return []announce.Network{one}, nil
	}
	none := func() ([]announce.Network, error) { return nil, errors.New("the machine's networks cannot be read") }
	unasked := func() ([]announce.Network, error) {
		t.Error("the machine's networks were looked at where no address of theirs is named")
		return nil, nil
	}
	for _, c := range []struct {
		name     string
		listens  string
		networks func() ([]announce.Network, error)
		// plain: the pages are answered in plain HTTP to another machine.
		plain bool
		here  string
		at    []string
	}{
		// A browser on another machine is shown the ways in, and not the
		// page that takes the word: no address of the home's is named.
		{"every address", "[::]:32726", unasked, false, "http://localhost:32726/", nil},
		{"every address of IPv4", "0.0.0.0:8080", unasked, false, "http://localhost:8080/", nil},
		{"this machine alone", "127.0.0.1:32726", unasked, false, "", []string{"http://127.0.0.1:32726/"}},
		{"this machine alone, over IPv6", "[::1]:32726", unasked, false, "", []string{"http://[::1]:32726/"}},
		{"one address of the home", "192.168.1.20:32726", unasked, false, "", nil},
		// Where whoever runs the server said the pages are answered in plain
		// HTTP at home, the home's addresses are named as they were.
		{"every address, in plain HTTP at home", "[::]:32726", home, true, "http://localhost:32726/",
			[]string{"http://192.168.1.20:32726/", "http://10.0.0.7:32726/", "http://10.0.0.8:32726/"}},
		{"every address of IPv4, in plain HTTP at home", "0.0.0.0:8080", home, true, "http://localhost:8080/",
			[]string{"http://192.168.1.20:8080/", "http://10.0.0.7:8080/", "http://10.0.0.8:8080/"}},
		{"networks that cannot be read", "[::]:32726", none, true, "http://localhost:32726/", nil},
		{"a machine of many addresses", "[::]:32726", many, true, "http://localhost:32726/",
			[]string{"http://10.0.0.1:32726/", "http://10.0.0.2:32726/", "http://10.0.0.3:32726/", "http://10.0.0.4:32726/"}},
		{"this machine alone, in plain HTTP at home", "127.0.0.1:32726", unasked, true, "", []string{"http://127.0.0.1:32726/"}},
		{"one address of the home, in plain HTTP at home", "192.168.1.20:32726", unasked, true, "", []string{"http://192.168.1.20:32726/"}},
		// The word is not taken from these: a browser sent there is refused.
		{"an address of the internet", "203.0.113.5:32726", unasked, true, "", nil},
		{"an address carriers and overlay networks share", "100.64.0.5:32726", unasked, true, "", nil},
	} {
		here, at := openedAt(net.TCPAddrFromAddrPort(netip.MustParseAddrPort(c.listens)), c.networks, c.plain)
		if here != c.here || !slices.Equal(at, c.at) {
			t.Errorf("%s: here %q, at %q", c.name, here, at)
		}
	}

	const word = "ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ23-4567"
	for _, c := range []struct {
		here   string
		at     []string
		says   []string
		saysNo string
	}{
		{"http://localhost:32726/", []string{"http://192.168.1.20:32726/", "http://10.0.0.7:32726/"},
			[]string{"On this machine, open it at http://localhost:32726/\n",
				"From another machine of your home, at http://192.168.1.20:32726/ or http://10.0.0.7:32726/\n"}, "Open it at"},
		{"http://localhost:32726/", nil, []string{"On this machine, open it at http://localhost:32726/\n"}, "another machine"},
		{"", []string{"http://127.0.0.1:32726/"}, []string{"Open it at http://127.0.0.1:32726/\n"}, "machine"},
		{"", nil, nil, "http"},
	} {
		written := firstWords(word, 10*time.Minute, c.here, c.at)
		for _, says := range append(c.says, "\n    "+word+"\n", "taken for 10 minutes") {
			if !strings.Contains(written, says) {
				t.Errorf("here %q, at %q: %q is not in:\n%s", c.here, c.at, says, written)
			}
		}
		// The word stands alone on the one line that is set in.
		if strings.Contains(written, c.saysNo) || strings.Count(written, "\n    ") != 1 || strings.Count(written, word) != 1 {
			t.Errorf("here %q, at %q:\n%s", c.here, c.at, written)
		}
	}
}

// Where the server says to open it, it answers, with the page that asks for
// the word.
func TestTheFirstStartsAddressAnswers(t *testing.T) {
	address, out := started(t, t.TempDir())
	_, after, found := strings.Cut(out.String(), "Open it at ")
	if !found {
		t.Fatalf("what the server wrote: %s", out.String())
	}
	said, _, _ := strings.Cut(after, "\n")
	if said != "http://"+address+"/" {
		t.Fatalf("it says %q and listens on %s", said, address)
	}
	answer, err := http.Get(said)
	if err != nil {
		t.Fatal(err)
	}
	defer answer.Body.Close()
	if page, _ := io.ReadAll(answer.Body); !strings.Contains(string(page), "Make this server yours") {
		t.Fatalf("the page: %.200s", page)
	}
}
