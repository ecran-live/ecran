package domain

import "net/netip"

// How the server stands with being found on the home's network, for its
// owner's page to say: whether an app sees it in its list, and where it
// does not, why, and the address to type meanwhile. It is what is so at the
// moment it is asked, not what was so when the server started: a system may
// let the server onto a network a while after its start.

// NotFoundWhy is why the server is not announced on a network.
type NotFoundWhy string

const (
	// NotFoundTrying: its name is being tried there, or tried again.
	NotFoundTrying NotFoundWhy = "trying"
	// NotFoundRefused: the system the server runs on does not let it send
	// to the network: a leave its person has not given, or took back.
	NotFoundRefused NotFoundWhy = "refused"
	// NotFoundFailed: something else went wrong there; the log says what.
	NotFoundFailed NotFoundWhy = "failed"
)

// FoundOn is one of the machine's networks of a home's, and how the server
// stands on it.
type FoundOn struct {
	// Network is the network's name on the machine: "en0".
	Network string
	// Addresses are the machine's on it, which a device reaches the server
	// at.
	Addresses []netip.Addr
	// Announced: what the server says of itself last went out there.
	Announced bool
	// Why is why not, where it is not.
	Why NotFoundWhy
}

// Finding is how the server stands with being found.
type Finding struct {
	// Off: whoever started the server switched announcing off.
	Off bool
	// Alone: the server listens where no other machine reaches it, or
	// nowhere a home's network is, so there is nothing to announce.
	Alone bool
	// Name is the name it is announced under, once it has one: the name it
	// was given, or that with a number where another server has it.
	Name string
	// NamesTaken: every name it tried was taken, and it waits to try again.
	NamesTaken bool
	// Port is the port a device reaches it at.
	Port uint16
	// Networks are the machine's networks of a home's, as they are now.
	Networks []FoundOn
}

// Found says whether an app on the home's network sees the server in its
// list now: it is announced on a network at least.
func (f Finding) Found() bool {
	if f.Off || f.Alone {
		return false
	}
	for _, on := range f.Networks {
		if on.Announced {
			return true
		}
	}
	return false
}

// Hindered says whether something keeps the server from being found that
// does not pass by itself in a moment: not a name that is being tried, as
// it is for a second or two after every start and every new name.
func (f Finding) Hindered() bool {
	if f.Off || f.Alone || f.Found() {
		return false
	}
	if f.NamesTaken || len(f.Networks) == 0 {
		return true
	}
	for _, on := range f.Networks {
		if on.Why == NotFoundTrying {
			return false
		}
	}
	return true
}

// Refused says whether the system keeps the server from a network.
func (f Finding) Refused() bool {
	for _, on := range f.Networks {
		if !on.Announced && on.Why == NotFoundRefused {
			return true
		}
	}
	return false
}

// Announcing is how the server is told to the home's network, as its acts
// see it.
type Announcing interface {
	// Finding is how it stands now.
	Finding() Finding
	// Call gives the server another name there, from now on: the old one is
	// said goodbye to, and the new one is tried as a first name is.
	Call(name string)
}
