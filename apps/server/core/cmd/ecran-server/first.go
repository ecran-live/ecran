package main

import (
	"fmt"
	"net"
	"net/netip"
	"strings"
	"time"

	"ecran.live/server/internal/adapters/announce"
	"ecran.live/server/internal/domain"
)

// firstWords is what a server without an owner writes when it starts: the
// word, the two ways it is typed (into an app, which proves it and sends
// none of it, and at the server's page in a browser), where a browser opens
// the server, and for how long the word is taken. A browser on another
// machine is named an address only where the server's pages are answered
// there in plain HTTP, which its operator alone says.
//
// The line before the word ends as it always did: what starts the server on
// a Mac and on Windows knows the word by it.
func firstWords(word string, life time.Duration, here string, at []string) string {
	var where strings.Builder
	switch {
	case here != "":
		fmt.Fprintf(&where, "On this machine, open it at %s\n", here)
		if len(at) > 0 {
			fmt.Fprintf(&where, "From another machine of your home, at %s\n", strings.Join(at, " or "))
		}
	case len(at) > 0:
		fmt.Fprintf(&where, "Open it at %s\n", strings.Join(at, " or "))
	}
	if where.Len() > 0 {
		where.WriteString("\n")
	}
	return fmt.Sprintf("\nThis server has no owner yet. To make it yours, open Ecran on a Mac, an iPhone or an iPad, or open the server in a browser, and type this word:\n\n    %s\n\n"+
		"%sThe word is taken for %d minutes. After that, start the server again for a new one.\n\n",
		word, where.String(), int(life.Minutes()))
}

// openedAt is where a browser opens the server for its first start. Where
// the server listens on every address: `localhost` here, on its own machine,
// and, only where its pages are answered in plain HTTP to another machine
// (plain), each address of the home's network it listens on. Where it
// listens on one address: that one.
//
// Only an address the word is taken from, at a page that is shown there, is
// named. One that is not of the home is none: a browser that opens it is
// refused before the word is read. Nor is one of the home's that is not this
// machine's own, unless plain: a browser on another machine is shown the
// ways in there, and not the page that takes the word.
func openedAt(listens net.Addr, networks func() ([]announce.Network, error), plain bool) (here string, at []string) {
	listening, err := netip.ParseAddrPort(listens.String())
	if err != nil {
		return "", nil
	}
	address, port := listening.Addr().Unmap(), listening.Port()
	url := func(a netip.Addr) string { return "http://" + netip.AddrPortFrom(a, port).String() + "/" }
	if !address.IsUnspecified() {
		if from := domain.CameFrom(address); !from.Home || !from.Here && !plain {
			return "", nil
		}
		return "", []string{url(address)}
	}
	here = fmt.Sprintf("http://localhost:%d/", port)
	if !plain {
		return here, nil
	}
	found, err := networks()
	if err != nil {
		return here, nil
	}
	for _, network := range found {
		for _, prefix := range network.Addresses {
			if len(at) == addressesSaid {
				return here, at
			}
			at = append(at, url(prefix.Addr()))
		}
	}
	return here, at
}

// addressesSaid bounds the home's addresses the first start names: a machine
// with many networks is not a page of them.
const addressesSaid = 4
