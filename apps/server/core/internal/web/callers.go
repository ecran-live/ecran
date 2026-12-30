package web

import (
	"errors"
	"fmt"
	"net/http"
	"net/netip"
	"strings"

	"ecran.live/server/internal/domain"
)

// Callers is what the operator said of where requests come from: where the
// proxy in front of the server connects from, from where, beside the
// home's network, the owner's pages are answered, and whether they are
// answered there in plain HTTP.
//
// Without a proxy named, a caller is who its connection says it is, and no
// header says otherwise.
type Callers struct {
	proxies []netip.Prefix
	owner   []netip.Prefix
	// plain says that the owner's pages are answered in plain HTTP to
	// another machine too, wherever they are answered at all.
	plain bool
}

// everywhere is the word that opens the owner's pages to any address.
const everywhere = "anywhere"

// plainAtHome is the one word ECRAN_PLAIN_PAGES takes.
const plainAtHome = "home"

// ParseCallers reads the two lists, ECRAN_PROXY's and ECRAN_OWNER_FROM's, a
// comma between two entries: an address or a network, as in 127.0.0.1 or
// 172.18.0.0/16; and ECRAN_PLAIN_PAGES's one word, or nothing.
func ParseCallers(proxy, ownerFrom, plainPages string) (Callers, error) {
	var callers Callers
	var err error
	switch strings.TrimSpace(plainPages) {
	case "":
	case plainAtHome:
		callers.plain = true
	default:
		return Callers{}, fmt.Errorf("ECRAN_PLAIN_PAGES: %q is not %s, the one word it takes", plainPages, plainAtHome)
	}
	if callers.proxies, err = parseNetworks(proxy); err != nil {
		return Callers{}, fmt.Errorf("ECRAN_PROXY: %v", err)
	}
	for _, network := range callers.proxies {
		// Every address a proxy would make every caller one: each could
		// then say where it came from.
		if network.Bits() == 0 {
			return Callers{}, errors.New("ECRAN_PROXY: name where the proxy connects from, as in 127.0.0.1, and not every address")
		}
	}
	if strings.TrimSpace(ownerFrom) == everywhere {
		callers.owner = []netip.Prefix{netip.MustParsePrefix("0.0.0.0/0"), netip.MustParsePrefix("::/0")}
		return callers, nil
	}
	if callers.owner, err = parseNetworks(ownerFrom); err != nil {
		return Callers{}, fmt.Errorf("ECRAN_OWNER_FROM: %v, or the word %s", err, everywhere)
	}
	return callers, nil
}

func parseNetworks(list string) ([]netip.Prefix, error) {
	var networks []netip.Prefix
	for entry := range strings.SplitSeq(list, ",") {
		entry = strings.TrimSpace(entry)
		if entry == "" {
			continue
		}
		if address, err := netip.ParseAddr(entry); err == nil {
			address = address.Unmap()
			networks = append(networks, netip.PrefixFrom(address, address.BitLen()))
			continue
		}
		network, err := netip.ParsePrefix(entry)
		if err != nil {
			return nil, fmt.Errorf("%q is not an address or a network: write 127.0.0.1 or 172.18.0.0/16", entry)
		}
		networks = append(networks, network.Masked())
	}
	return networks, nil
}

// HaveProxy says whether a proxy was named.
func (c Callers) HaveProxy() bool { return len(c.proxies) > 0 }

func within(networks []netip.Prefix, address netip.Addr) bool {
	for _, network := range networks {
		if network.Contains(address) {
			return true
		}
	}
	return false
}

// errPassedOnUnnamed is a request that says a proxy passed it on, from an
// address that is no proxy's of this server's.
var errPassedOnUnnamed = errors.New("passed on by a proxy the server was not told of")

// passedOn are the headers a proxy marks what it passes on with.
var passedOn = []string{"X-Forwarded-For", "Forwarded", "Via", "X-Forwarded-Proto", "X-Forwarded-Host", "X-Real-IP"}

// of says where a request came from, and whether the operator's proxy passed
// it on.
//
// From the proxy, it is the last address of X-Forwarded-For: the one the
// proxy itself wrote, of whoever connected to it. What stands before it,
// anybody may have sent. From anywhere else it is the connection's own
// address; and a request from there that says it was passed on is refused,
// since a proxy the server was not told of would make every caller one of
// the home's.
func (c Callers) of(r *http.Request) (from domain.From, passed bool, err error) {
	at, err := netip.ParseAddrPort(r.RemoteAddr)
	if err != nil {
		return domain.From{}, false, nil
	}
	address := at.Addr().Unmap()
	if !within(c.proxies, address) {
		for _, header := range passedOn {
			if len(r.Header.Values(header)) > 0 {
				return domain.From{}, false, errPassedOnUnnamed
			}
		}
		return domain.CameFrom(address), false, nil
	}
	caller, said := lastOf(r.Header.Values("X-Forwarded-For"))
	if !said {
		return domain.PassedOnBy(address), true, nil
	}
	return domain.PassedOn(caller, address), true, nil
}

// lastOf is the last address of a header's lines, each a list with commas:
// what the proxy that sent them wrote itself. Not said where there is none,
// or where it is no address.
func lastOf(lines []string) (netip.Addr, bool) {
	if len(lines) == 0 {
		return netip.Addr{}, false
	}
	last := lines[len(lines)-1]
	if comma := strings.LastIndexByte(last, ','); comma >= 0 {
		last = last[comma+1:]
	}
	caller, err := netip.ParseAddr(strings.TrimSpace(last))
	return caller, err == nil
}

// PlainPages says whether the owner's pages are answered in plain HTTP to
// another machine: the operator's word for it, ECRAN_PLAIN_PAGES.
func (c Callers) PlainPages() bool { return c.plain }

// ownerMay says whether the owner's pages are answered to a caller: at home,
// or from where the operator said beside it.
func (c Callers) ownerMay(from domain.From) bool {
	return from.Home || from.Address.IsValid() && within(c.owner, from.Address)
}
