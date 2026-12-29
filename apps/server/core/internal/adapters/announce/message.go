package announce

import (
	"encoding/binary"
	"errors"
)

// Multicast DNS is DNS's own messages (RFC 1035) with two bits of its own
// (RFC 6762). This file writes and reads them. What is read here was sent by
// anybody on the network: every length is held to the packet before it is
// used, and nothing is made by a count the packet gives.

// The types of records the server has, or is asked for.
const (
	typeA    = 1
	typePTR  = 12
	typeTXT  = 16
	typeSRV  = 33
	typeNSEC = 47
	typeANY  = 255
)

const (
	classIN  = 1
	classANY = 255
	// topBit, on a record's class, tells who hears it to forget what it knew
	// by that name; on a question's, that one machine's answer would do.
	topBit = 0x8000
)

const (
	headBytes     = 12
	labelMost     = 63
	nameMostBytes = 255
	isResponse    = 0x80 // in the third byte
	operation     = 0x78 // in the third byte: nothing but 0 is a question or an answer
)

var errNotAMessage = errors.New("that is no message of multicast DNS")

// name is a DNS name as it is on the wire, whole: each label after its
// length, and a 0 at the end. A label may hold any byte, a dot too.
type name string

func nameOf(labels ...string) name {
	var b []byte
	for _, label := range labels {
		b = append(b, byte(len(label)))
		b = append(b, label...)
	}
	return name(append(b, 0))
}

// is says whether two names are one: DNS tells no capital from a small
// letter. A label's length is below every letter, so it is never changed.
func (n name) is(other name) bool {
	if len(n) != len(other) {
		return false
	}
	for i := range len(n) {
		if small(n[i]) != small(other[i]) {
			return false
		}
	}
	return true
}

func small(b byte) byte {
	if 'A' <= b && b <= 'Z' {
		return b + 'a' - 'A'
	}
	return b
}

type question struct {
	name  name
	kind  uint16
	class uint16 // without the top bit
}

func (q question) asks(n name, kinds ...uint16) bool {
	if q.class != classIN && q.class != classANY || !q.name.is(n) {
		return false
	}
	if q.kind == typeANY {
		return true
	}
	for _, kind := range kinds {
		if q.kind == kind {
			return true
		}
	}
	return false
}

type record struct {
	name  name
	kind  uint16
	class uint16 // without the top bit
	ttl   uint32
	data  string // a name in it whole, never pointing elsewhere
}

type message struct {
	response  bool
	questions []question
	// answers are the records of the answer's section; proposed, those of
	// the authority's, where a question that tries a name puts what it would
	// say; beside, the additional ones.
	answers, proposed, beside []record
}

// readMessage reads a packet, or refuses it whole.
func readMessage(p []byte) (message, error) {
	if len(p) < headBytes || p[2]&operation != 0 {
		return message{}, errNotAMessage
	}
	m := message{response: p[2]&isResponse != 0}
	at := headBytes
	for range binary.BigEndian.Uint16(p[4:]) {
		n, end, err := readName(p, at)
		if err != nil || end+4 > len(p) {
			return message{}, errNotAMessage
		}
		m.questions = append(m.questions, question{
			name: n, kind: binary.BigEndian.Uint16(p[end:]), class: binary.BigEndian.Uint16(p[end+2:]) &^ topBit,
		})
		at = end + 4
	}
	for i, section := range []*[]record{&m.answers, &m.proposed, &m.beside} {
		for range binary.BigEndian.Uint16(p[6+2*i:]) {
			r, end, err := readRecord(p, at)
			if err != nil {
				return message{}, err
			}
			*section = append(*section, r)
			at = end
		}
	}
	return m, nil
}

// readName reads the name that begins at a place, and says where what
// follows it begins. A name may end by pointing at another, further up the
// packet and never at or after where it stands, so that no pointers go
// round.
func readName(p []byte, at int) (name, int, error) {
	var n []byte
	end, from := -1, at
	for {
		if at >= len(p) {
			return "", 0, errNotAMessage
		}
		length := int(p[at])
		switch {
		case length == 0:
			if end < 0 {
				end = at + 1
			}
			return name(append(n, 0)), end, nil
		case length <= labelMost:
			next := at + 1 + length
			if next > len(p) || len(n)+1+length+1 > nameMostBytes {
				return "", 0, errNotAMessage
			}
			n = append(n, p[at:next]...)
			at = next
		case length&0xC0 == 0xC0:
			if at+2 > len(p) {
				return "", 0, errNotAMessage
			}
			if end < 0 {
				end = at + 2
			}
			to := int(binary.BigEndian.Uint16(p[at:]) &^ 0xC000)
			if to >= from {
				return "", 0, errNotAMessage
			}
			at, from = to, to
		default:
			return "", 0, errNotAMessage
		}
	}
}

func readRecord(p []byte, at int) (record, int, error) {
	n, at, err := readName(p, at)
	if err != nil || at+10 > len(p) {
		return record{}, 0, errNotAMessage
	}
	r := record{
		name: n, kind: binary.BigEndian.Uint16(p[at:]), class: binary.BigEndian.Uint16(p[at+2:]) &^ topBit,
		ttl: binary.BigEndian.Uint32(p[at+4:]),
	}
	data := at + 10
	end := data + int(binary.BigEndian.Uint16(p[at+8:]))
	if end > len(p) {
		return record{}, 0, errNotAMessage
	}
	// A name inside a record may point elsewhere in the packet too: it is
	// written out whole, since two records are compared by their bytes.
	before := -1
	switch r.kind {
	case typePTR:
		before = 0
	case typeSRV:
		before = 6
	}
	if before < 0 {
		r.data = string(p[data:end])
		return r, end, nil
	}
	inside, after, err := readName(p, data+before)
	if err != nil || after != end { // past its end too, where it is too short for one
		return record{}, 0, errNotAMessage
	}
	r.data = string(p[data:data+before]) + string(inside)
	return r, end, nil
}

// write is the message as a packet. flush says of a record that it is the
// server's alone, and its top bit is set.
func (m message) write(flush func(record) bool) []byte {
	p := make([]byte, headBytes, 512)
	if m.response {
		p[2] = isResponse | 0x04 // and it speaks for itself
	}
	binary.BigEndian.PutUint16(p[4:], uint16(len(m.questions)))
	for _, q := range m.questions {
		p = append(p, q.name...)
		p = binary.BigEndian.AppendUint16(p, q.kind)
		p = binary.BigEndian.AppendUint16(p, q.class)
	}
	for i, section := range [][]record{m.answers, m.proposed, m.beside} {
		binary.BigEndian.PutUint16(p[6+2*i:], uint16(len(section)))
		for _, r := range section {
			class := r.class
			if flush(r) {
				class |= topBit
			}
			p = append(p, r.name...)
			p = binary.BigEndian.AppendUint16(p, r.kind)
			p = binary.BigEndian.AppendUint16(p, class)
			p = binary.BigEndian.AppendUint32(p, r.ttl)
			p = binary.BigEndian.AppendUint16(p, uint16(len(r.data)))
			p = append(p, r.data...)
		}
	}
	return p
}
