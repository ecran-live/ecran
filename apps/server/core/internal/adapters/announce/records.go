package announce

import (
	"encoding/binary"
	"net/netip"
	"slices"
	"strings"
)

// What the server says of itself on a network, and all it says: that there
// is a service of Ecran's by a name, on which host and port it is, and the
// host's addresses on that network.

// How long what was said is believed (RFC 6762, section 10): what holds an
// address, two minutes; the rest, 75.
const (
	lifeOfAnAddress = 120
	lifeOfAName     = 75 * 60
)

// service is the kind of service announced: _ecran._tcp.local.
var service = nameOf("_ecran", "_tcp", "local")

// said is what the server says of itself under one name.
type said struct {
	instance name // "Ecran._ecran._tcp.local."
	host     name // a made-up one, new at every start
	port     uint16
}

// claim is what the server asks to have alone under its name: where it is,
// and the line of facts that a service must have and that here is empty.
// In the order a comparison takes them.
func (s said) claim() []record {
	where := binary.BigEndian.AppendUint16(nil, 0)       // priority
	where = binary.BigEndian.AppendUint16(where, 0)      // weight
	where = binary.BigEndian.AppendUint16(where, s.port) // port
	return []record{
		{name: s.instance, kind: typeTXT, class: classIN, ttl: lifeOfAName, data: "\x00"},
		{name: s.instance, kind: typeSRV, class: classIN, ttl: lifeOfAnAddress, data: string(where) + string(s.host)},
	}
}

// trying is the question that tries the name: does anybody have it? It
// carries what the server would say, for another that tries the same name at
// the same moment to compare with. It asks for an answer to the whole
// network, not to this machine alone, whose own responder would take it.
func (s said) trying() []byte {
	return message{
		questions: []question{{name: s.instance, kind: typeANY, class: classIN}},
		proposed:  s.claim(),
	}.write(func(record) bool { return false })
}

// whole is the one answer the server gives, to whatever is asked of it, and
// the announcement too: everything it says, with its addresses on that
// network. With life false it is the goodbye: the same, to be forgotten.
func (s said) whole(addresses []netip.Prefix, life bool) []byte {
	m := message{response: true, answers: []record{
		{name: service, kind: typePTR, class: classIN, ttl: lifeOfAName, data: string(s.instance)},
	}}
	m.answers = append(m.answers, s.claim()...)
	for _, address := range addresses {
		at := address.Addr().As4()
		m.answers = append(m.answers, record{name: s.host, kind: typeA, class: classIN, ttl: lifeOfAnAddress, data: string(at[:])})
	}
	// The names are the server's alone, and have no other records: whoever
	// asks for an IPv6 address need not wait for one.
	m.beside = []record{
		{name: s.instance, kind: typeNSEC, class: classIN, ttl: lifeOfAnAddress, data: string(s.instance) + only(typeTXT, typeSRV)},
		{name: s.host, kind: typeNSEC, class: classIN, ttl: lifeOfAnAddress, data: string(s.host) + only(typeA)},
	}
	if !life {
		for i := range m.answers {
			m.answers[i].ttl = 0
		}
		m.beside = nil
	}
	return m.write(func(r record) bool { return r.kind != typePTR })
}

// only writes which types a name has, for a record that says it has no other.
func only(kinds ...int) string {
	bits := make([]byte, slices.Max(kinds)/8+1)
	for _, kind := range kinds {
		bits[kind/8] |= 0x80 >> (kind % 8)
	}
	return string(append([]byte{0, byte(len(bits))}, bits...))
}

// asked says whether a question is one the server answers: for the service,
// its name or its host, where the asker does not say that it knows already.
func (s said) asked(m message) bool {
	return slices.ContainsFunc(m.questions, func(q question) bool {
		switch {
		case q.asks(service, typePTR):
			return !slices.ContainsFunc(m.answers, func(r record) bool {
				return r.kind == typePTR && r.name.is(service) && name(r.data).is(s.instance) && r.ttl >= lifeOfAName/2
			})
		case q.name.is(s.instance), q.name.is(s.host):
			// Of any type: where it has none, the answer says so.
			return q.class == classIN || q.class == classANY
		}
		return false
	})
}

// tried says whether a question tries the server's name for another: it
// carries what the other would say under it, and that is not what the
// server says itself. first says that the other's comes first: of two that
// try one name at one moment, the greater has it.
func (s said) tried(m message) (other, first bool) {
	if !slices.ContainsFunc(m.questions, func(q question) bool { return q.name.is(s.instance) }) {
		return false, false
	}
	var theirs []record
	for _, r := range m.proposed {
		if r.name.is(s.instance) {
			theirs = append(theirs, r)
		}
	}
	slices.SortFunc(theirs, compare)
	order := slices.CompareFunc(theirs, s.claim(), compare)
	return len(theirs) > 0 && order != 0, order > 0
}

// compare is the order of two records of one name (RFC 6762, section 8.2).
func compare(a, b record) int {
	if a.class != b.class {
		return int(a.class) - int(b.class)
	}
	if a.kind != b.kind {
		return int(a.kind) - int(b.kind)
	}
	return strings.Compare(a.data, b.data)
}

// taken says whether an answer shows that another has the server's name.
// What the server said itself comes back to it, from its own machine and,
// where a cable and Wi-Fi are one network, by its other address: it knows
// itself by its host, which nobody else has. While it tries a name, any
// record of that name is another's; once it has it, one that differs. A
// goodbye takes nothing.
func (s said) taken(m message, trying bool) bool {
	claim := s.claim()
	other := false
	for _, section := range [][]record{m.answers, m.proposed, m.beside} {
		for _, r := range section {
			if !r.name.is(s.instance) {
				continue
			}
			if r.kind == typeSRV && same(r, claim[1]) {
				return false
			}
			if r.ttl == 0 {
				continue
			}
			if trying || r.kind == typeSRV || r.kind == typeTXT && !same(r, claim[0]) {
				other = true
			}
		}
	}
	return other
}

func same(a, b record) bool { return compare(a, b) == 0 }
