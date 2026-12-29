package announce

import (
	"context"
	"errors"
	"fmt"
	"math/rand/v2"
	"net"
	"net/netip"
	"slices"
	"strings"
	"sync"
	"testing"
	"testing/synctest"
	"time"
)

// The tests run on a network of their own making, in a bubble of time of
// their own: nothing reaches the network of the machine they run on.

// chance is random bytes a test can have again.
type chance struct{ from *rand.ChaCha8 }

func chanceOf(seed byte) chance { return chance{rand.NewChaCha8([32]byte{seed})} }

func (c chance) Bytes(n int) ([]byte, error) {
	b := make([]byte, n)
	c.from.Read(b)
	return b, nil
}

func ours(given string) said {
	return said{instance: nameOf(given)[:1+len(given)] + service, host: nameOf("ecran-ours", "local"), port: 32726}
}

func addresses(of ...string) []netip.Prefix {
	var at []netip.Prefix
	for _, p := range of {
		at = append(at, netip.MustParsePrefix(p))
	}
	return at
}

// wire is a network: what one sends, all hear, the sender too.
type wire struct {
	mu    sync.Mutex
	conns []*plug
	sent  []sent
}

type sent struct {
	at     time.Time
	from   netip.AddrPort
	m      message
	packet []byte
}

// plug is one place on it.
type plug struct {
	wire *wire
	from netip.AddrPort
	hear chan sent
	gone chan struct{}
	once sync.Once
	fail error
}

func (w *wire) plug(address string) *plug {
	p := &plug{wire: w, from: netip.MustParseAddrPort(address), hear: make(chan sent, 4096), gone: make(chan struct{})}
	w.mu.Lock()
	defer w.mu.Unlock()
	w.conns = append(w.conns, p)
	return p
}

func (p *plug) Send(packet []byte) error {
	p.wire.mu.Lock()
	defer p.wire.mu.Unlock()
	if p.fail != nil {
		return p.fail
	}
	m, err := readMessage(packet)
	if err != nil {
		return err
	}
	s := sent{time.Now(), p.from, m, slices.Clone(packet)}
	p.wire.sent = append(p.wire.sent, s)
	for _, other := range p.wire.conns {
		select {
		case other.hear <- s:
		default:
		}
	}
	return nil
}

// fails has the place take nothing from now on, or, with nil, take again.
func (p *plug) fails(why error) {
	p.wire.mu.Lock()
	defer p.wire.mu.Unlock()
	p.fail = why
}

var errPulled = errors.New("the cable was pulled")

func (p *plug) Read(into []byte) (int, netip.AddrPort, error) {
	select {
	case s := <-p.hear:
		return copy(into, s.packet), s.from, nil
	case <-p.gone:
		return 0, netip.AddrPort{}, errPulled
	}
}

func (p *plug) Close() error {
	p.once.Do(func() { close(p.gone) })
	p.wire.mu.Lock()
	defer p.wire.mu.Unlock()
	p.wire.conns = slices.DeleteFunc(p.wire.conns, func(other *plug) bool { return other == p })
	return nil
}

// by is what was sent from an address since a moment.
func (w *wire) by(address string, since time.Time) []sent {
	w.mu.Lock()
	defer w.mu.Unlock()
	var by []sent
	for _, s := range w.sent {
		if s.from.Addr().String() == address && !s.at.Before(since) {
			by = append(by, s)
		}
	}
	return by
}

// machine is a machine's networks, which a test changes.
type machine struct {
	mu      sync.Mutex
	on      []Network
	wires   map[string]*wire
	refuses error
	opened  []*plug
}

func (m *machine) Now() ([]Network, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	return slices.Clone(m.on), nil
}

func (m *machine) Open(n Network) (Connection, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.refuses != nil {
		return nil, m.refuses
	}
	p := m.wires[n.Name].plug(n.Addresses[0].Addr().String() + ":5353")
	m.opened = append(m.opened, p)
	return p, nil
}

func (m *machine) set(on ...Network) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.on = on
}

type lines struct {
	mu sync.Mutex
	of []string
}

func (l *lines) add(format string, args ...any) {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.of = append(l.of, fmt.Sprintf(format, args...))
}

func (l *lines) with(text string) int {
	l.mu.Lock()
	defer l.mu.Unlock()
	n := 0
	for _, line := range l.of {
		if strings.Contains(line, text) {
			n++
		}
	}
	return n
}

// runs is a server announced on a machine until it is stopped.
func runs(t *testing.T, given string, seed byte, on *machine) (stop func(), log *lines) {
	t.Helper()
	log = &lines{}
	a, err := New(given, 32726, on, chanceOf(seed), log.add)
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	ended := make(chan struct{})
	go func() { a.Run(ctx); close(ended) }()
	stop = func() { cancel(); <-ended }
	t.Cleanup(stop)
	return stop, log
}

// home is a machine on one network, at 192.168.1.10.
func home(w *wire) *machine {
	return &machine{on: []Network{{Name: "cable", Index: 1, Addresses: addresses("192.168.1.10/24")}}, wires: map[string]*wire{"cable": w}}
}

const here = "192.168.1.10"

func (s sent) says(given string) bool {
	return s.m.response && slices.ContainsFunc(s.m.answers, func(r record) bool {
		return r.kind == typePTR && r.ttl > 0 && name(r.data).is(ours(given).instance)
	})
}

func (s sent) tries(given string) bool {
	return !s.m.response && len(s.m.proposed) > 0 && s.m.questions[0].name.is(ours(given).instance)
}

func ask(n name, kind uint16, knows ...record) []byte {
	return message{questions: []question{{n, kind, classIN}}, answers: knows}.write(func(record) bool { return false })
}

// RFC 6762, section 8: a name is tried three times before it is said, then
// said twice, and then the server is quiet.
func TestANameIsTriedThreeTimesAndSaidTwice(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		_, log := runs(t, "Ecran", 1, home(w))
		time.Sleep(time.Hour)
		all := w.by(here, start)
		if len(all) != 5 {
			t.Fatalf("%d packets in an hour", len(all))
		}
		if wait := all[0].at.Sub(start); wait <= 0 || wait >= 250*time.Millisecond {
			t.Errorf("the first try after %v", wait)
		}
		for i, after := range []time.Duration{250 * time.Millisecond, 250 * time.Millisecond, 250 * time.Millisecond, time.Second} {
			if got := all[i+1].at.Sub(all[i].at); got != after {
				t.Errorf("packet %d came %v after the one before", i+1, got)
			}
		}
		for i, s := range all {
			if i < 3 && !s.tries("Ecran") || i >= 3 && !s.says("Ecran") {
				t.Errorf("packet %d: %+v", i, s.m)
			}
		}
		if log.with(`as "Ecran"`) != 1 || len(log.of) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// What the whole network is told, and no more: each record there is.
func TestWhatTheNetworkIsTold(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		runs(t, "Ecran upstairs", 1, home(w))
		time.Sleep(2 * time.Second)
		all := w.by(here, start)
		m := all[len(all)-1].m
		instance := nameOf("Ecran upstairs", "_ecran", "_tcp", "local")
		if len(m.questions) != 0 || len(m.answers) != 4 || len(m.proposed) != 0 || len(m.beside) != 2 {
			t.Fatalf("%+v", m)
		}
		where := m.answers[2]
		host := name(where.data[6:])
		if len(host) != 1+6+16+1+5+1 || !strings.HasPrefix(string(host[1:]), "ecran-") {
			t.Fatalf("the host is %q", host)
		}
		for i, want := range []record{
			{service, typePTR, classIN, 4500, string(instance)},
			{instance, typeTXT, classIN, 4500, "\x00"},
			{instance, typeSRV, classIN, 120, "\x00\x00\x00\x00\x7f\xd6" + string(host)},
			{host, typeA, classIN, 120, "\xc0\xa8\x01\x0a"},
		} {
			if m.answers[i] != want {
				t.Errorf("record %d: %+v, not %+v", i, m.answers[i], want)
			}
		}
		// Neither name has any other record.
		if r := m.beside[0]; r.name != instance || r.kind != typeNSEC || r.data != string(instance)+"\x00\x05\x00\x00\x80\x00\x40" {
			t.Errorf("what the name has: %+v", r)
		}
		if r := m.beside[1]; r.name != host || r.kind != typeNSEC || r.data != string(host)+"\x00\x01\x40" {
			t.Errorf("what the host has: %+v", r)
		}
	})
}

// The host's name is made up at each start, so that it tells one start from
// another and nothing of the machine.
func TestTheHostIsNewAtEachStart(t *testing.T) {
	a, _ := New("Ecran", 1, nil, chanceOf(1), nil)
	b, _ := New("Ecran", 1, nil, chanceOf(2), nil)
	if a.said.host == b.said.host {
		t.Fatalf("%q twice", a.said.host)
	}
}

func TestANameThatIsTakenIsLeft(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		runs(t, "Ecran", 1, home(w))
		time.Sleep(5 * time.Second)
		second := home(w)
		second.set(Network{Name: "cable", Index: 1, Addresses: addresses("192.168.1.11/24")})
		_, log := runs(t, "ecran", 2, second) // a capital makes no other name
		time.Sleep(5 * time.Second)
		for _, s := range w.by("192.168.1.11", start) {
			if s.says("Ecran") {
				t.Fatal("it was said though it was taken")
			}
		}
		if log.with(`as "ecran (2)"`) != 1 {
			t.Errorf("the log: %q", log.of)
		}
		// The first is found still, by its own name.
		asker, asked := w.plug("192.168.1.50:5353"), time.Now()
		asker.Send(ask(service, typePTR))
		time.Sleep(time.Second)
		if by := w.by(here, asked); len(by) != 1 || !by[0].says("Ecran") {
			t.Errorf("the first says %+v", by)
		}
	})
}

// Two servers that start at one moment, over and over: each ends with a name
// of its own.
func TestTwoThatStartAtOnceEndWithTwoNames(t *testing.T) {
	for seed := range byte(40) {
		synctest.Test(t, func(t *testing.T) {
			w := &wire{}
			second := home(w)
			second.set(Network{Name: "cable", Index: 1, Addresses: addresses("192.168.1.11/24")})
			_, one := runs(t, "Ecran", 2*seed, home(w))
			_, two := runs(t, "Ecran", 2*seed+1, second)
			time.Sleep(10 * time.Second)
			first, next := one.with(`as "Ecran"`)+two.with(`as "Ecran"`), one.with(`as "Ecran (2)"`)+two.with(`as "Ecran (2)"`)
			if first != 1 || next != 1 {
				t.Errorf("seed %d: %q and %q", seed, one.of, two.of)
			}
		})
	}
}

// claimed is a question that tries a name for another server: one whose
// claim comes after the server's, or before.
func claimed(given string, after bool) said {
	s := ours(given)
	s.port = 1
	if after {
		s.port = 65535
	}
	return s
}

func TestOfTwoThatTryOneNameTheGreaterHasIt(t *testing.T) {
	for _, after := range []bool{true, false} {
		synctest.Test(t, func(t *testing.T) {
			w, start := &wire{}, time.Now()
			runs(t, "Ecran", 1, home(w))
			other := w.plug("192.168.1.50:5353")
			time.Sleep(400 * time.Millisecond) // it has tried once or twice
			other.Send(claimed("Ecran", after).trying())
			tried := time.Now()
			time.Sleep(900 * time.Millisecond)
			quiet := len(w.by(here, tried)) == 0
			if quiet != after {
				t.Errorf("the other's comes after: %v; the server stood back: %v", after, quiet)
			}
			time.Sleep(3 * time.Second)
			// The other never had it: it is the server's in the end.
			all := w.by(here, start)
			if !all[len(all)-1].says("Ecran") {
				t.Errorf("at the end: %+v", all[len(all)-1].m)
			}
		})
	}
}

// What always tries the name, always comes first and never has it, is no
// server: the next name is tried.
func TestOneThatAlwaysComesFirstDoesNotHoldTheServer(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		_, log := runs(t, "Ecran", 1, home(w))
		other := w.plug("192.168.1.50:5353")
		for range 100 {
			other.Send(claimed("Ecran", true).trying())
			time.Sleep(100 * time.Millisecond)
		}
		if log.with(`as "Ecran (2)"`) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// Two networks that become one each had a server of one name: they try it
// again, and one of them has it.
func TestTwoThatMeetLaterEndWithTwoNames(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, elsewhere := &wire{}, &wire{}
		second := home(elsewhere)
		second.set(Network{Name: "cable", Index: 1, Addresses: addresses("192.168.1.11/24")})
		_, one := runs(t, "Ecran", 1, home(w))
		_, two := runs(t, "Ecran", 2, second)
		time.Sleep(5 * time.Second)
		if one.with(`as "Ecran"`)+two.with(`as "Ecran"`) != 2 {
			t.Fatalf("%q, %q", one.of, two.of)
		}
		// The second's plug goes into the first's network, and an app asks.
		moved := second.opened[0]
		elsewhere.mu.Lock()
		elsewhere.conns = nil
		elsewhere.mu.Unlock()
		w.mu.Lock()
		moved.wire, w.conns = w, append(w.conns, moved)
		w.mu.Unlock()
		w.plug("192.168.1.50:5353").Send(ask(service, typePTR))
		time.Sleep(10 * time.Second)
		if one.with(`as "Ecran (2)"`)+two.with(`as "Ecran (2)"`) != 1 {
			t.Errorf("%q, %q", one.of, two.of)
		}
	})
}

// stands is a server that has its name, and an asker beside it.
func stands(t *testing.T) (*wire, *plug, said, func()) {
	t.Helper()
	w, start := &wire{}, time.Now()
	stop, _ := runs(t, "Ecran", 1, home(w))
	time.Sleep(5 * time.Second)
	all := w.by(here, start)
	last := all[len(all)-1].m
	return w, w.plug("192.168.1.50:5353"), said{instance: ours("Ecran").instance, host: name(last.answers[2].data[6:]), port: 32726}, stop
}

func TestWhatIsAnswered(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, asker, s, _ := stands(t)
		knows := record{service, typePTR, classIN, 4500, string(s.instance)}
		fades := knows
		fades.ttl = 2000
		others := knows
		others.data = string(nameOf("Another", "_ecran", "_tcp", "local"))
		for what, q := range map[string]struct {
			packet   []byte
			answered bool
		}{
			"the service":                        {ask(service, typePTR), true},
			"the service, in capitals":           {ask(nameOf("_ECRAN", "_TCP", "LOCAL"), typePTR), true},
			"anything of the service":            {ask(service, typeANY), true},
			"where the server is":                {ask(s.instance, typeSRV), true},
			"its facts":                          {ask(s.instance, typeTXT), true},
			"its address":                        {ask(s.host, typeA), true},
			"an IPv6 address, which it has not":  {ask(s.host, 28), true},
			"the service, knowing it nearly out": {ask(service, typePTR, fades), true},
			"the service, knowing another":       {ask(service, typePTR, others), true},
			"the service, knowing it":            {ask(service, typePTR, knows), false},
			"where the service is":               {ask(service, typeSRV), false},
			"another service":                    {ask(nameOf("_http", "_tcp", "local"), typePTR), false},
			"every service there is":             {ask(nameOf("_services", "_dns-sd", "_udp", "local"), typePTR), false},
			"another server":                     {ask(nameOf("Another", "_ecran", "_tcp", "local"), typeSRV), false},
			"another class":                      {message{questions: []question{{service, typePTR, 3}}}.write(func(record) bool { return false }), false},
			"a question that is an answer":       {message{response: true, questions: []question{{service, typePTR, classIN}}}.write(func(record) bool { return false }), false},
		} {
			asked := time.Now()
			asker.Send(q.packet)
			time.Sleep(3 * time.Second)
			by := w.by(here, asked)
			if answered := len(by) == 1 && by[0].says("Ecran"); answered != q.answered || len(by) > 1 {
				t.Errorf("%s: %d answers", what, len(by))
			} else if answered {
				if wait := by[0].at.Sub(asked); wait < 20*time.Millisecond || wait > 120*time.Millisecond {
					t.Errorf("%s: answered after %v", what, wait)
				}
			}
		}
	})
}

// A question from elsewhere than the server's own subnet, or from a port
// that would have an answer sent to it alone, gets nothing at all.
func TestOnlyItsOwnSubnetIsAnswered(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, _, _, _ := stands(t)
		for _, from := range []string{"203.0.113.9:5353", "192.168.2.50:5353", "127.0.0.1:5353", "192.168.1.50:40000", "192.168.1.50:53"} {
			asked := time.Now()
			w.plug(from).Send(ask(service, typePTR))
			time.Sleep(3 * time.Second)
			if by := w.by(here, asked); len(by) != 0 {
				t.Errorf("a question from %s was answered", from)
			}
		}
		// Nor does anybody there take its name from it.
		for _, from := range []string{"203.0.113.9:5353", "192.168.1.50:40000"} {
			asked := time.Now()
			w.plug(from).Send(claimed("Ecran", true).whole(addresses("192.168.1.50/24"), true))
			time.Sleep(3 * time.Second)
			if by := w.by(here, asked); len(by) != 0 {
				t.Errorf("a claim from %s was heard", from)
			}
		}
	})
}

// However often it is asked, the server speaks once a second.
func TestItSpeaksOnceASecond(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, asker, _, _ := stands(t)
		asked := time.Now()
		for range 10000 {
			asker.Send(ask(service, typePTR))
			time.Sleep(time.Millisecond)
		}
		time.Sleep(3 * time.Second)
		by := w.by(here, asked)
		if len(by) < 9 || len(by) > 12 {
			t.Errorf("%d answers to ten seconds of questions", len(by))
		}
		for i := range by[1:] {
			if apart := by[i+1].at.Sub(by[i].at); apart < time.Second {
				t.Errorf("two answers %v apart", apart)
			}
		}
	})
}

// Another that tries the server's name has a quarter of a second to hear
// that it is taken, and the server says so at once; still no more than four
// times a second.
func TestANameIsDefended(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, asker, _, _ := stands(t)
		asked := time.Now()
		asker.Send(claimed("Ecran", true).trying())
		time.Sleep(10 * time.Millisecond)
		if by := w.by(here, asked); len(by) != 1 || !by[0].says("Ecran") {
			t.Fatalf("after 10 ms: %d answers", len(by))
		}
		asker.Send(claimed("Ecran", true).trying())
		time.Sleep(250 * time.Millisecond)
		if by := w.by(here, asked); len(by) != 2 || by[1].at.Sub(by[0].at) < 250*time.Millisecond {
			t.Fatalf("the next try: %d answers", len(by))
		}
		asked = time.Now()
		for range 2000 {
			asker.Send(claimed("Ecran", true).trying())
			time.Sleep(time.Millisecond)
		}
		if by := w.by(here, asked); len(by) > 9 {
			t.Errorf("%d answers in two seconds", len(by))
		}
	})
}

// A server that ends leaves an app's list at once, and one that never had
// its name says nothing.
func TestItSaysGoodbye(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, _, s, stop := stands(t)
		ending := time.Now()
		stop()
		by := w.by(here, ending)
		if len(by) != 1 || len(by[0].m.answers) != 4 {
			t.Fatalf("%+v", by)
		}
		for _, r := range by[0].m.answers {
			if r.ttl != 0 {
				t.Errorf("kept: %+v", r)
			}
		}
		if by[0].m.answers[0].data != string(s.instance) {
			t.Errorf("goodbye to %q", by[0].m.answers[0].data)
		}
		w.mu.Lock()
		defer w.mu.Unlock()
		if len(w.conns) != 1 {
			t.Errorf("%d places on the network, the asker's and what else", len(w.conns))
		}
	})
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		stop, _ := runs(t, "Ecran", 1, home(w))
		time.Sleep(600 * time.Millisecond)
		stop()
		for _, s := range w.by(here, start) {
			if s.m.response {
				t.Error("a goodbye to a name it did not have")
			}
		}
	})
}

// A name lost to another is not said goodbye to: the goodbye would take the
// other out of the lists.
func TestANameLostIsTheOthers(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, other, _, _ := stands(t)
		lost := time.Now()
		theirs := claimed("Ecran", true)
		for range 8 { // it says the name is its own, and goes on saying so
			other.Send(theirs.whole(addresses("192.168.1.50/24"), true))
			time.Sleep(200 * time.Millisecond)
		}
		time.Sleep(3 * time.Second)
		by := w.by(here, lost)
		for _, s := range by {
			if s.m.response && !s.says("Ecran (2)") {
				t.Errorf("said of the name it lost: %+v", s.m)
			}
		}
		if !by[len(by)-1].says("Ecran (2)") {
			t.Errorf("at the end: %+v", by[len(by)-1].m)
		}
	})
}

// A goodbye takes no name: a server that starts again hears its own.
func TestAGoodbyeTakesNothing(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		_, log := runs(t, "Ecran", 1, home(w))
		time.Sleep(400 * time.Millisecond)
		w.plug("192.168.1.50:5353").Send(claimed("Ecran", true).whole(addresses("192.168.1.50/24"), false))
		time.Sleep(3 * time.Second)
		if log.with(`as "Ecran"`) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// A cable and Wi-Fi that are one network: what the server sends by one
// comes back by the other, with its other address. It knows itself.
func TestACableAndWiFiOfOneNetwork(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		both := &machine{wires: map[string]*wire{"cable": w, "wifi": w}, on: []Network{
			{Name: "cable", Index: 1, Addresses: addresses("192.168.1.10/24")},
			{Name: "wifi", Index: 2, Addresses: addresses("192.168.1.20/24")},
		}}
		_, log := runs(t, "Ecran", 1, both)
		time.Sleep(time.Hour)
		for _, at := range []string{here, "192.168.1.20"} {
			by := w.by(at, start)
			last := by[len(by)-1]
			if !last.says("Ecran") || len(by) > 10 {
				t.Errorf("%s: %d packets, the last %+v", at, len(by), last.m)
			}
			// On each, the address that is good there, and no other.
			if a := last.m.answers[3]; len(last.m.answers) != 4 || netip.AddrFrom4([4]byte([]byte(a.data))).String() != at {
				t.Errorf("%s says it is at %x", at, a.data)
			}
		}
		if len(log.of) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// Somebody who says that every name is theirs: a line in the log, once, a
// try a minute, and the server's name back when they stop.
func TestOneWhoTakesEveryName(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		_, log := runs(t, "Ecran", 1, home(w))
		taker := w.plug("192.168.1.50:5353")
		stop := time.After(10 * time.Minute)
		for taking := true; taking; {
			select {
			case s := <-taker.hear:
				if len(s.m.proposed) > 0 {
					taker.Send(message{response: true, answers: []record{{s.m.questions[0].name, typeTXT, classIN, 120, "\x00"}}}.write(func(record) bool { return true }))
				}
			case <-stop:
				taking = false
			}
		}
		if by := w.by(here, start); len(by) > 10*namesMost+namesMost {
			t.Errorf("%d packets in ten minutes", len(by))
		}
		if log.with("every name") != 1 || len(log.of) != 1 {
			t.Errorf("the log: %q", log.of)
		}
		taker.Close()
		time.Sleep(2 * time.Minute)
		if log.with("as \"Ecran") != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// A network that comes, changes its address and goes while the server runs.
func TestTheMachinesNetworksAreFollowed(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		m := home(w)
		at := m.on[0]
		m.set()
		_, log := runs(t, "Ecran", 1, m)
		time.Sleep(time.Minute)
		if by := w.by(here, start); len(by) != 0 {
			t.Fatal("it was on no network, and sent")
		}
		m.set(at)
		time.Sleep(15 * time.Second)
		if by := w.by(here, start); len(by) != 5 || !by[4].says("Ecran") {
			t.Errorf("a network that came: %d packets", len(by))
		}
		at.Addresses = addresses("192.168.1.77/24")
		m.set(at)
		time.Sleep(15 * time.Second)
		if by := w.by("192.168.1.77", start); len(by) != 5 || !by[4].says("Ecran") || by[4].m.answers[3].data != "\xc0\xa8\x01\x4d" {
			t.Errorf("another address: %d packets", len(by))
		}
		m.set()
		time.Sleep(15 * time.Second)
		asked := time.Now()
		w.plug("192.168.1.50:5353").Send(ask(service, typePTR))
		time.Sleep(time.Second)
		if by := w.by("192.168.1.77", asked); len(by) != 0 {
			t.Error("it answered on a network that went")
		}
		if len(log.of) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

// What goes wrong on a network is said once, and tried again.
func TestAFailureIsALineAndIsTriedAgain(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w, start := &wire{}, time.Now()
		m := home(w)
		m.refuses = errors.New("the port is taken")
		_, log := runs(t, "Ecran", 1, m)
		time.Sleep(time.Hour)
		if log.with("the port is taken") != 1 || len(log.of) != 1 {
			t.Fatalf("the log: %q", log.of)
		}
		m.mu.Lock()
		m.refuses = nil
		m.mu.Unlock()
		time.Sleep(15 * time.Second)
		if by := w.by(here, start); len(by) != 5 {
			t.Fatalf("once it could: %d packets", len(by))
		}
		// The connection breaks under it.
		again := time.Now()
		m.opened[0].Close()
		time.Sleep(15 * time.Second)
		if by := w.by(here, again); len(by) != 5 || !by[4].says("Ecran") {
			t.Errorf("after it broke: %d packets", len(by))
		}
	})
	// A network that takes nothing: the server does not say it is announced.
	synctest.Test(t, func(t *testing.T) {
		m := &failing{home(&wire{})}
		log := &lines{}
		a, _ := New("Ecran", 1, m, chanceOf(1), log.add)
		ctx, cancel := context.WithTimeout(context.Background(), time.Minute)
		defer cancel()
		a.Run(ctx)
		if log.with("not announced") != 1 || len(log.of) != 1 {
			t.Errorf("the log: %q", log.of)
		}
	})
}

type failing struct{ *machine }

func (f *failing) Open(n Network) (Connection, error) {
	c, err := f.machine.Open(n)
	c.(*plug).fails(errors.New("no route to the network"))
	return c, err
}

func TestWhichNetworksAreAnnouncedOn(t *testing.T) {
	ip := func(of string) net.Addr {
		at, subnet, err := net.ParseCIDR(of)
		if err != nil {
			t.Fatal(err)
		}
		return &net.IPNet{IP: at, Mask: subnet.Mask}
	}
	const usual = net.FlagUp | net.FlagBroadcast | net.FlagMulticast | net.FlagRunning
	every := netip.IPv6Unspecified()
	for what, c := range map[string]struct {
		listens netip.Addr
		flags   net.Flags
		at      []net.Addr
		want    []netip.Prefix
	}{
		"the home's":                {every, usual, []net.Addr{ip("fe80::1/64"), ip("192.168.1.10/24")}, addresses("192.168.1.10/24")},
		"two subnets of it":         {every, usual, []net.Addr{ip("192.168.1.10/24"), ip("10.0.0.2/8")}, addresses("10.0.0.2/8", "192.168.1.10/24")},
		"the open internet":         {every, usual, []net.Addr{ip("203.0.113.9/24")}, nil},
		"a carrier's or an overlay": {every, usual, []net.Addr{ip("100.64.0.9/10")}, nil},
		"no address given":          {every, usual, []net.Addr{ip("169.254.9.9/16")}, nil},
		"IPv6 alone":                {every, usual, []net.Addr{ip("fd00::1/64")}, nil},
		"one that is down":          {every, net.FlagMulticast, []net.Addr{ip("192.168.1.10/24")}, nil},
		"one without multicast":     {every, net.FlagUp, []net.Addr{ip("192.168.1.10/24")}, nil},
		"the machine itself":        {every, usual | net.FlagLoopback, []net.Addr{ip("10.0.0.1/8")}, nil},
		"a VPN's":                   {every, usual | net.FlagPointToPoint, []net.Addr{ip("10.8.0.2/24")}, nil},
		"the one it listens on":     {netip.MustParseAddr("10.0.0.2"), usual, []net.Addr{ip("192.168.1.10/24"), ip("10.0.0.2/8")}, addresses("10.0.0.2/8")},
		"one it does not listen on": {netip.MustParseAddr("10.0.0.2"), usual, []net.Addr{ip("192.168.1.10/24")}, nil},
	} {
		if got := (Machine{Listens: c.listens}).on(c.flags, c.at); !slices.Equal(got, c.want) {
			t.Errorf("%s: %v, not %v", what, got, c.want)
		}
	}
	for at, reaches := range map[string]bool{
		"::": true, "0.0.0.0": true, "192.168.1.10": true, "::ffff:192.168.1.10": true,
		"127.0.0.1": false, "::1": false, "203.0.113.9": false, "fd00::1": false,
	} {
		if got := (Machine{Listens: netip.MustParseAddr(at)}).Reaches(); got != reaches {
			t.Errorf("listening on %s, it reaches the home: %v", at, got)
		}
	}
}

// The real sockets, on the machine's loopback alone: two at once on the
// system's own port, and each hears what the other sends and what it sends
// itself.
func TestTwoShareThePortAndHearEachOther(t *testing.T) {
	interfaces, err := net.Interfaces()
	if err != nil {
		t.Fatal(err)
	}
	at := slices.IndexFunc(interfaces, func(i net.Interface) bool { return i.Flags&net.FlagLoopback != 0 && i.Flags&net.FlagUp != 0 })
	if at < 0 {
		t.Skip("no loopback here")
	}
	loopback := Network{Name: interfaces[at].Name, Index: interfaces[at].Index}
	one, err := Machine{}.Open(loopback)
	if err != nil {
		t.Fatal(err)
	}
	defer one.Close()
	two, err := Machine{}.Open(loopback)
	if err != nil {
		t.Fatalf("a second on the port: %v", err)
	}
	defer two.Close()
	said := fmt.Sprintf("a test of Ecran's, no message: %d", rand.Uint64())
	if err := one.Send([]byte(said)); err != nil {
		t.Skipf("this system's loopback carries no multicast: %v", err)
	}
	for who, c := range map[string]Connection{"the other": two, "itself": one} {
		c.(connection).conn.SetReadDeadline(time.Now().Add(5 * time.Second))
		for into := make([]byte, packetMost); ; {
			n, from, err := c.Read(into)
			if err != nil {
				t.Fatalf("%s did not hear it: %v", who, err)
			}
			if string(into[:n]) == said {
				if from.Port() != 5353 {
					t.Errorf("sent from port %d", from.Port())
				}
				break
			}
		}
	}
}
