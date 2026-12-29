package announce

import (
	"net"
	"net/netip"
	"slices"

	"ecran.live/server/internal/domain"
)

// port is multicast DNS's own. The system's responder has it too, and the
// two share it: what is sent to the whole network reaches both.
const port = 5353

// packetMost is the largest packet multicast DNS has (RFC 6762, section 17).
const packetMost = 9000

// group is the address every responder on a network hears. Routers do not
// pass on what is sent to it.
var group = net.UDPAddr{IP: net.IPv4(224, 0, 0, 251), Port: port}

// Machine is the machine's own networks, as far as the server listens on
// them.
type Machine struct {
	// Listens is the address the server listens on: one that is no address
	// in particular stands for all of them.
	Listens netip.Addr
}

// Reaches says whether the server listens where another machine could reach
// it: on this machine alone, there is nothing to announce.
func (m Machine) Reaches() bool {
	at := m.Listens.Unmap()
	return at.IsUnspecified() || at.Is4() && at.IsPrivate()
}

// Now is the networks the server is announced on, as they are at this
// moment.
func (m Machine) Now() ([]Network, error) {
	interfaces, err := net.Interfaces()
	if err != nil {
		return nil, err
	}
	var networks []Network
	for _, i := range interfaces {
		addresses, err := i.Addrs()
		if err != nil {
			continue // it went while it was looked at
		}
		if at := m.on(i.Flags, addresses); len(at) > 0 {
			networks = append(networks, Network{Name: i.Name, Index: i.Index, Addresses: at})
		}
	}
	return networks, nil
}

// on is the addresses the server is announced at on one interface: the
// private IPv4 ones that it listens on, of an interface that is up, carries
// multicast, and is neither the machine's loopback nor a line to one other
// machine, as a VPN's is. A server on the open internet has no such address
// and announces nothing.
func (m Machine) on(flags net.Flags, addresses []net.Addr) []netip.Prefix {
	const needs, not = net.FlagUp | net.FlagMulticast, net.FlagLoopback | net.FlagPointToPoint
	if flags&needs != needs || flags&not != 0 {
		return nil
	}
	var at []netip.Prefix
	for _, address := range addresses {
		ipNet, ok := address.(*net.IPNet)
		if !ok {
			continue
		}
		ip, ok := netip.AddrFromSlice(ipNet.IP)
		ones, bits := ipNet.Mask.Size()
		if ip = ip.Unmap(); !ok || !ip.Is4() || bits != 32 || !ip.IsPrivate() {
			continue
		}
		if listens := m.Listens.Unmap(); !listens.IsUnspecified() && listens != ip {
			continue
		}
		at = append(at, netip.PrefixFrom(ip, ones))
	}
	slices.SortFunc(at, netip.Prefix.Compare)
	return at[:min(len(at), addressesMost)]
}

// addressesMost bounds what one answer carries.
const addressesMost = 8

// Open takes the server's place on a network.
func (Machine) Open(n Network) (Connection, error) {
	i, err := net.InterfaceByIndex(n.Index)
	if err != nil {
		return nil, err
	}
	conn, err := net.ListenMulticastUDP("udp4", i, &group)
	if err != nil {
		return nil, err
	}
	raw, err := conn.SyscallConn()
	if err == nil {
		controlErr := raw.Control(func(fd uintptr) { err = heardHere(fd) })
		if err == nil {
			err = controlErr
		}
	}
	if err != nil {
		conn.Close()
		return nil, err
	}
	return connection{conn}, nil
}

// Unannounced is a server that is not announced: its announcing switched
// off, or listening where no other machine reaches it. It tells its owner's
// page so, and where it is switched off, at which addresses of the home's
// network it is reached all the same.
type Unannounced struct {
	Machine Machine
	Port    uint16
	// Off: whoever started the server switched announcing off.
	Off bool
}

// Finding is how the server stands: not announced, and why.
func (u Unannounced) Finding() domain.Finding {
	// On its own machine alone, it is that whether or not it is switched
	// off: no address of it is one to give an app.
	finding := domain.Finding{Off: u.Off, Alone: !u.Machine.Reaches(), Port: u.Port}
	if !u.Off || finding.Alone {
		return finding
	}
	networks, _ := u.Machine.Now()
	for _, network := range networks {
		finding.Networks = append(finding.Networks, domain.FoundOn{Network: network.Name, Addresses: addressesOf(network)})
	}
	return finding
}

// Call is nothing here: a name is told to nobody.
func (Unannounced) Call(string) {}

type connection struct{ conn *net.UDPConn }

func (c connection) Send(packet []byte) error {
	_, err := c.conn.WriteToUDP(packet, &group)
	return err
}

func (c connection) Read(into []byte) (int, netip.AddrPort, error) {
	return c.conn.ReadFromUDPAddrPort(into)
}

func (c connection) Close() error { return c.conn.Close() }
