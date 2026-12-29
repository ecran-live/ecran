package announce

import (
	"bytes"
	"encoding/binary"
	"slices"
	"strings"
	"testing"
)

// packet is a message's head, with how many of each section it says it has,
// and what follows it.
func packet(flags uint16, questions, answers, proposed, beside uint16, rest ...string) []byte {
	p := make([]byte, 2, 64)
	for _, n := range []uint16{flags, questions, answers, proposed, beside} {
		p = binary.BigEndian.AppendUint16(p, n)
	}
	return slices.Clip(append(p, strings.Join(rest, "")...))
}

const (
	asksForTheService = "\x06_ecran\x04_tcp\x05local\x00\x00\x0c\x00\x01"
	// The service, as a name that another points at begins at byte 12.
	toTheService = "\xc0\x0c"
)

// The questions and answers of other responders, byte by byte as RFC 1035
// writes them, not as this package does.
func TestAMessageIsReadAsItIsWritten(t *testing.T) {
	m, err := readMessage(packet(0, 1, 1, 0, 0, asksForTheService,
		toTheService, "\x00\x0c\x00\x01\x00\x00\x11\x94\x00\x08", "\x05Ecran", toTheService))
	if err != nil || m.response || len(m.questions) != 1 || len(m.answers) != 1 {
		t.Fatalf("%+v, %v", m, err)
	}
	if q := m.questions[0]; !q.name.is(service) || q.kind != typePTR || q.class != classIN {
		t.Fatalf("the question: %+v", q)
	}
	if r := m.answers[0]; !r.name.is(service) || r.ttl != 4500 || name(r.data) != nameOf("Ecran", "_ecran", "_tcp", "local") {
		t.Fatalf("the answer: %+v", r)
	}

	// A host's name inside a service's record, pointing elsewhere too; the
	// top bit of a class is no part of it.
	m, err = readMessage(packet(0x8400, 0, 2, 0, 0,
		"\x01h\x05local\x00", "\x00\x01\x80\x01\x00\x00\x00\x78\x00\x04\xc0\x00\x02\x0a",
		"\x01s\xc0\x0e", "\x00\x21\x80\x01\x00\x00\x00\x78\x00\x08\x00\x00\x00\x00\x7f\xd6", toTheService))
	if err != nil || !m.response || len(m.answers) != 2 {
		t.Fatalf("%+v, %v", m, err)
	}
	if r := m.answers[1]; r.class != classIN || r.name != nameOf("s", "local") || r.data != "\x00\x00\x00\x00\x7f\xd6\x01h\x05local\x00" {
		t.Fatalf("the service's record: %+v", r)
	}
}

func TestAMessageThatIsNotOneIsRefused(t *testing.T) {
	long := strings.Repeat("\x3f"+strings.Repeat("a", 63), 3)
	for what, p := range map[string][]byte{
		"nothing":                      {},
		"half a head":                  packet(0, 1, 0, 0, 0)[:11],
		"questions that are not there": packet(0, 65535, 0, 0, 0, asksForTheService),
		"answers that are not there":   packet(0x8400, 0, 65535, 65535, 65535),
		"a name that points at itself": packet(0, 1, 0, 0, 0, "\xc0\x0c\x00\x0c\x00\x01"),
		"two names that go round":      packet(0, 2, 0, 0, 0, "\xc0\x12\x00\x0c\x00\x01", "\xc0\x0c\x00\x0c\x00\x01"),
		"a name that points forward":   packet(0, 1, 0, 0, 0, "\xc0\x12\x00\x0c\x00\x01", "\x01a\x00"),
		"a label and its own loop":     packet(0, 1, 0, 0, 0, "\x01a\xc0\x0c\x00\x0c\x00\x01"),
		"half a pointer":               packet(0, 1, 0, 0, 0, "\x01a\xc0"),
		"a label of no known kind":     packet(0, 1, 0, 0, 0, "\x41"+strings.Repeat("a", 80)+"\x00\x00\x0c\x00\x01"),
		"a name without its end":       packet(0, 1, 0, 0, 0, "\x05local"),
		"a name longer than any":       packet(0, 1, 0, 0, 0, long+"\x3f"+strings.Repeat("a", 63)+"\x00\x00\x0c\x00\x01"),
		"one longer than any by a pointer": packet(0, 2, 0, 0, 0, long+"\x00\x00\x0c\x00\x01",
			"\x3f"+strings.Repeat("a", 63)+"\xc0\x0c\x00\x0c\x00\x01"),
		"a record longer than the packet": packet(0x8400, 0, 1, 0, 0, "\x01a\x00\x00\x10\x00\x01\x00\x00\x00\x00\xff\xff\x00"),
		"a service's record cut short":    packet(0x8400, 0, 1, 0, 0, "\x01a\x00\x00\x21\x00\x01\x00\x00\x00\x00\x00\x04\x00\x00\x00\x00"),
		"a name past its record's end":    packet(0x8400, 0, 1, 0, 0, "\x01a\x00\x00\x0c\x00\x01\x00\x00\x00\x00\x00\x01\x01a\x00"),
		"another operation":               packet(0x2800, 0, 0, 0, 0),
	} {
		if m, err := readMessage(p); err == nil {
			t.Errorf("%s was read: %+v", what, m)
		}
	}
	// Whatever the server writes, cut anywhere, is refused and nothing worse;
	// with nothing behind the cut, so that reading past it cannot be missed.
	s := ours("Ecran")
	for _, whole := range [][]byte{s.trying(), s.whole(addresses("192.168.1.10/24"), true), ask(service, typePTR)} {
		for n := range whole {
			if _, err := readMessage(slices.Clone(whole[:n:n])); err == nil {
				t.Fatalf("cut at %d of %d, it was read", n, len(whole))
			}
		}
	}
}

// A name costs a packet two bytes once another has it whole: what is made of
// the largest packet stays near its own size.
func TestWhatAPacketSaysItHoldsMakesNothing(t *testing.T) {
	p := packet(0x8400, 65535, 65535, 65535, 65535, asksForTheService)
	if made := testing.AllocsPerRun(100, func() { readMessage(p) }); made > 10 {
		t.Fatalf("%v allocations for a packet of one question", made)
	}
}

func FuzzAMessage(f *testing.F) {
	s := ours("Ecran")
	f.Add(s.trying())
	f.Add(s.whole(addresses("192.168.1.10/24", "10.0.0.2/8"), true))
	f.Add(packet(0, 1, 0, 0, 0, asksForTheService))
	f.Add(packet(0, 2, 0, 0, 0, "\xc0\x12\x00\x0c\x00\x01", "\xc0\x0c\x00\x0c\x00\x01"))
	f.Fuzz(func(t *testing.T, p []byte) {
		m, err := readMessage(p)
		if err != nil {
			return
		}
		s.asked(m)
		s.tried(m)
		s.taken(m, true)
		s.taken(m, false)
		// What was read is written, and read again the same.
		again := m.write(func(record) bool { return false })
		n, err := readMessage(again)
		if err != nil || !bytes.Equal(n.write(func(record) bool { return false }), again) {
			t.Fatalf("%v: %x", err, again)
		}
	})
}
