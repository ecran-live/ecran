package domain

import (
	"net"
	"net/netip"
	"net/url"
	"strconv"
	"strings"
	"time"
)

// A service plugin is a program whoever runs the server runs beside it, on
// the same machine, which the server asks and which never asks the server.
// The operator names it to the server, with the key the two share; the owner
// turns it on, and is told then that it cannot be confined.

const (
	// MaxPlugins is how many plugins the operator may name.
	MaxPlugins = 16
	// pluginNameMax is the most characters a plugin's name has.
	pluginNameMax = 32
	// PluginKeyMinBytes is the least a key the server and a plugin share
	// has: 32 characters made at random are past guessing.
	PluginKeyMinBytes = 32
	// pluginKeyMaxBytes bounds what is read of a key.
	pluginKeyMaxBytes = 256
)

// Kind is a question the server asks a plugin, as an app asks it.
type Kind string

// The kinds a plugin may answer.
const (
	// KindVersions: what there is to play of a film or an episode.
	KindVersions Kind = "versions"
	// KindSkip: where an intro, a recap and the credits are, in a version.
	KindSkip Kind = "skip"
	// KindStarted: a version began to play. Told, and kept nowhere.
	KindStarted Kind = "started"
	// KindRows: lists of titles for an app's first screen.
	KindRows Kind = "rows"
)

// Kinds are every kind, in the order the page shows them.
var Kinds = []Kind{KindVersions, KindSkip, KindStarted, KindRows}

// ReadKind is a kind somebody named, and whether it is one.
func ReadKind(named string) (Kind, bool) {
	for _, kind := range Kinds {
		if string(kind) == named {
			return kind, true
		}
	}
	return "", false
}

// NamedPlugin is a plugin as the operator named it.
type NamedPlugin struct {
	// Name is what the operator calls it: a few small letters, digits and
	// dashes.
	Name string
	// Address is where it listens: http, a host and a port, nothing else.
	Address string
	// Key is what the server sends it, and what it knows the server by.
	Key string
}

// PluginOn is a plugin the owner turned on, and the kinds it is asked. The
// kinds are those it said it answers when it was turned on: one that it
// says later is not asked until the owner turns it on again.
type PluginOn struct {
	Name  string
	Kinds []Kind
	Since time.Time
}

// Asks says whether a plugin that is on is asked a kind.
func (p PluginOn) Asks(kind Kind) bool {
	for _, k := range p.Kinds {
		if k == kind {
			return true
		}
	}
	return false
}

// ReadPluginName is a plugin's name as the operator wrote it: a small letter,
// then small letters, digits and dashes, 2 to 32 of them. It is a file's
// name too, the plugin's key's.
func ReadPluginName(given string) (string, error) {
	if len(given) < 2 || len(given) > pluginNameMax || given[0] < 'a' || given[0] > 'z' {
		return "", ErrNotAPluginName
	}
	for _, r := range given {
		if (r < 'a' || r > 'z') && (r < '0' || r > '9') && r != '-' {
			return "", ErrNotAPluginName
		}
	}
	// The collection's name is its own: a plugin of that name would share
	// its row, its references and its count of plays.
	if given == CollectionName {
		return "", ErrCollectionsName
	}
	return given, nil
}

// ReadPluginAddress is where a plugin listens, as the operator wrote it:
// "http://", a host and a port, and nothing else. The host is an address or
// a name: a name is looked up each time the plugin is asked, and what it
// gives is held to PluginMayBeAt.
func ReadPluginAddress(given string) (string, error) {
	u, err := url.Parse(given)
	if err != nil || u.Scheme != "http" || u.User != nil || u.Opaque != "" ||
		(u.Path != "" && u.Path != "/") || u.RawQuery != "" || u.ForceQuery || u.Fragment != "" {
		return "", ErrNotAPluginAddress
	}
	host, port := u.Hostname(), u.Port()
	if number, err := strconv.Atoi(port); err != nil || number < 1 || number > 65535 || host == "" {
		return "", ErrNotAPluginAddress
	}
	if ip, err := netip.ParseAddr(host); err == nil {
		if !PluginMayBeAt(ip) || ip.Zone() != "" {
			return "", ErrNotAPluginAddress
		}
	} else if !isHostName(host) {
		return "", ErrNotAPluginAddress
	}
	return "http://" + net.JoinHostPort(strings.ToLower(host), port), nil
}

// isHostName says whether a host is a name a system looks up: labels of
// letters, digits and dashes, a dot between two.
func isHostName(host string) bool {
	if len(host) > 253 {
		return false
	}
	for label := range strings.SplitSeq(host, ".") {
		if label == "" || len(label) > 63 || label[0] == '-' || label[len(label)-1] == '-' {
			return false
		}
		for _, r := range label {
			if (r < 'a' || r > 'z') && (r < 'A' || r > 'Z') && (r < '0' || r > '9') && r != '-' {
				return false
			}
		}
	}
	return true
}

// ReadPluginKey is a key as it is kept in its file: one line of visible
// characters, 32 or more, without the line's end.
func ReadPluginKey(kept []byte) (string, error) {
	key := strings.TrimSuffix(strings.TrimSuffix(string(kept), "\n"), "\r")
	if len(key) < PluginKeyMinBytes || len(key) > pluginKeyMaxBytes {
		return "", ErrNotAPluginKey
	}
	for i := 0; i < len(key); i++ {
		if key[i] < 0x21 || key[i] > 0x7e {
			return "", ErrNotAPluginKey
		}
	}
	return key, nil
}

// PluginMayBeAt says whether the server asks a plugin at an address: on
// this machine, or on a network that is the home's own or a container's,
// and nowhere else. It is held to the address the server is about to
// connect to, after any name was looked up, every time: a name whose answer
// changes cannot take the server elsewhere.
//
// Not the internet; not a link's own addresses (169.254.169.254 is a
// cloud's metadata); not the shared range carriers and overlay networks use
// (100.64.0.0/10); not "any address" (0.0.0.0).
func PluginMayBeAt(ip netip.Addr) bool {
	ip = ip.Unmap()
	return ip.IsLoopback() || ip.IsPrivate()
}
