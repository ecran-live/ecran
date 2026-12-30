package domain

import "net/netip"

// From is where a request came from, as far as the server can tell: the
// address its connection was made from, or the one the operator's own proxy
// says it passed on.
//
// It is what tells the home from everywhere else. Nothing is opened by it:
// it narrows what is answered, and keeps one caller from taking what is
// there for several.
type From struct {
	// Address is the caller's address. It is not valid where there was none
	// to read.
	Address netip.Addr
	// Home says that the address is this machine's or one of the home's
	// network.
	Home bool
	// Here says that the caller is on this machine itself: its connection
	// came from the loopback, which no other machine's does. What such a
	// caller is sent, and sends, crosses no network.
	Here bool
}

// CameFrom is a caller at an address: at home when the address is this
// machine's, a private one or a link's own, and nowhere else. Not the range
// carriers and overlay networks share (100.64.0.0/10): who is there is not
// in the home.
//
// It is on this machine itself when the address is the loopback's.
func CameFrom(address netip.Addr) From {
	address = address.Unmap()
	return From{Address: address, Home: address.IsLoopback() || address.IsPrivate() || address.IsLinkLocalUnicast(), Here: address.IsLoopback()}
}

// PassedOn is a caller the operator's proxy passed on, at the address the
// proxy wrote for it: at home as any caller at that address is.
//
// It is on this machine itself only where the proxy is too: a loopback the
// proxy wrote is the proxy's own machine's, and from a proxy on another
// machine the request then crossed a network to come here.
func PassedOn(caller, proxy netip.Addr) From {
	from := CameFrom(caller)
	from.Here = from.Here && proxy.Unmap().IsLoopback()
	return from
}

// PassedOnBy is a caller of whom a proxy said nothing that can be read:
// known by the proxy's own address, and never taken for the home's.
func PassedOnBy(proxy netip.Addr) From {
	return From{Address: proxy.Unmap()}
}

// Network is what callers are counted by where each may have only so much:
// the home as one, an IPv4 address by itself, an IPv6 address by the 64 bits
// its network was given, since whoever has one of those has all of them.
func (f From) Network() string {
	switch {
	case f.Home:
		return "home"
	case !f.Address.IsValid():
		return ""
	case f.Address.Is4():
		return f.Address.String()
	}
	network, _ := f.Address.Prefix(64)
	return network.String()
}

// String is the address as a plugin is told it, or nothing.
func (f From) String() string {
	if !f.Address.IsValid() {
		return ""
	}
	return f.Address.String()
}
