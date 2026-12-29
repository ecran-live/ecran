package fetch_test

import (
	"context"
	"encoding/binary"
	"net"
	"net/netip"
	"slices"
	"strings"
	"sync"
	"testing"
)

// zone is a name server of a test's own, on the loopback: no test looks a
// name up anywhere else. It answers what it was told for a name, an answer a
// time it is asked and the last one from then on, and says of every other
// name that there is none.
type zone struct {
	mu      sync.Mutex
	records map[string][][]netip.Addr
	turns   map[string]int
	asked   []string
	address string
}

func addresses(list ...string) []netip.Addr {
	var out []netip.Addr
	for _, a := range list {
		out = append(out, netip.MustParseAddr(a))
	}
	return out
}

func newZone(t *testing.T) *zone {
	t.Helper()
	conn, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { conn.Close() })
	z := &zone{records: map[string][][]netip.Addr{}, turns: map[string]int{}, address: conn.LocalAddr().String()}
	go z.serve(conn)
	return z
}

// leads says where a name leads: each list is one answer, in turn.
func (z *zone) leads(name string, answers ...[]netip.Addr) {
	z.mu.Lock()
	defer z.mu.Unlock()
	z.records[name+"."] = answers
}

// resolver looks names up in the zone and nowhere else.
func (z *zone) resolver() *net.Resolver {
	return &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, _, _ string) (net.Conn, error) {
		var d net.Dialer
		return d.DialContext(ctx, "udp", z.address)
	}}
}

// wasAsked is what the zone was asked, each name and kind once, in order.
func (z *zone) wasAsked() []string {
	z.mu.Lock()
	defer z.mu.Unlock()
	asked := slices.Clone(z.asked)
	slices.Sort(asked)
	return slices.Compact(asked)
}

func (z *zone) answer(name string, kind uint16) ([]netip.Addr, bool) {
	z.mu.Lock()
	defer z.mu.Unlock()
	label := map[uint16]string{1: "A", 28: "AAAA"}[kind]
	z.asked = append(z.asked, name+" "+label)
	answers, known := z.records[name]
	if !known || len(answers) == 0 {
		return nil, known
	}
	turn := min(z.turns[name+label], len(answers)-1)
	z.turns[name+label]++
	var out []netip.Addr
	for _, a := range answers[turn] {
		if kind == 1 && a.Is4() || kind == 28 && a.Is6() {
			out = append(out, a)
		}
	}
	return out, true
}

func (z *zone) serve(conn net.PacketConn) {
	buf := make([]byte, 1500)
	for {
		n, from, err := conn.ReadFrom(buf)
		if err != nil {
			return
		}
		q := buf[:n:n]
		if n < 12 {
			continue
		}
		at := 12
		var labels []string
		for at < n && q[at] != 0 {
			l := int(q[at])
			at++
			if at+l > n {
				break
			}
			labels = append(labels, string(q[at:at+l]))
			at += l
		}
		at++
		if at+4 > n {
			continue
		}
		kind := binary.BigEndian.Uint16(q[at:])
		at += 4
		found, known := z.answer(strings.ToLower(strings.Join(labels, "."))+".", kind)
		// The question's id, "an answer, and all of it", one question.
		out := []byte{q[0], q[1], 0x81, 0x80, 0, 1}
		if !known {
			out[3] |= 3 // no such name
		}
		out = binary.BigEndian.AppendUint16(out, uint16(len(found)))
		out = append(out, 0, 0, 0, 0)
		out = append(out, q[12:at]...)
		for _, a := range found {
			out = append(out, 0xC0, 0x0C)
			out = binary.BigEndian.AppendUint16(out, kind)
			out = append(out, 0, 1, 0, 0, 0, 0)
			if kind == 1 {
				b := a.As4()
				out = append(append(out, 0, 4), b[:]...)
			} else {
				b := a.As16()
				out = append(append(out, 0, 16), b[:]...)
			}
		}
		_, _ = conn.WriteTo(out, from)
	}
}
