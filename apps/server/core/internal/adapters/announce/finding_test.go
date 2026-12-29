package announce

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"os"
	"testing"
	"testing/synctest"
	"time"

	"ecran.live/server/internal/domain"
)

// announced is a server announced on a machine until the test ends, with
// the announcer itself to ask and to rename.
func announced(t *testing.T, given string, on Networks) (*Announcer, *lines) {
	t.Helper()
	log := &lines{}
	a, err := New(given, 32726, on, chanceOf(1), log.add)
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	ended := make(chan struct{})
	go func() { a.Run(ctx); close(ended) }()
	t.Cleanup(func() { cancel(); <-ended })
	return a, log
}

// deaf is a machine whose network takes nothing of the server's until it is
// let: a system that asks its person first.
type deaf struct {
	*machine
	why error
}

func (d *deaf) Open(n Network) (Connection, error) {
	c, err := d.machine.Open(n)
	c.(*plug).fails(d.why)
	return c, err
}

// let has the network take what the server sends from now on.
func (d *deaf) let() {
	d.mu.Lock()
	defer d.mu.Unlock()
	for _, p := range d.opened {
		p.fails(nil)
	}
}

// The owner's page says how the server stands now. At its start a system
// may not let it send, and let it a while later: it is then announced
// without being started again, and says so.
func TestAServerLetOntoTheNetworkLaterIsAnnouncedThen(t *testing.T) {
	if refusal == nil {
		t.Skip("no refusal of this system's is known")
	}
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		// As Go hands it on: the system's word, under what was being done.
		m := &deaf{machine: home(w), why: &net.OpError{Op: "write", Net: "udp4", Err: os.NewSyscallError("sendto", refusal)}}
		a, log := announced(t, "Ecran", m)
		time.Sleep(time.Minute)
		finding := a.Finding()
		if finding.Found() || !finding.Refused() || finding.Name != "" || len(finding.Networks) != 1 {
			t.Fatalf("while it is not let: %+v", finding)
		}
		if on := finding.Networks[0]; on.Network != "cable" || on.Announced || on.Why != domain.NotFoundRefused || len(on.Addresses) != 1 || on.Addresses[0] != netip.MustParseAddr(here) {
			t.Fatalf("%+v", on)
		}
		if log.with("not announced on cable") != 1 || len(log.of) != 1 {
			t.Fatalf("the log: %q", log.of)
		}
		let := time.Now()
		m.let()
		time.Sleep(15 * time.Second)
		if by := w.by(here, let); len(by) != 5 || !by[4].says("Ecran") {
			t.Fatalf("once it was let: %d packets", len(by))
		}
		if finding = a.Finding(); !finding.Found() || finding.Refused() || finding.Name != "Ecran" || !finding.Networks[0].Announced || finding.Networks[0].Why != "" {
			t.Fatalf("once it was let: %+v", finding)
		}
		if log.with("can send on cable now") != 1 || log.with(`as "Ecran"`) != 1 || len(log.of) != 3 {
			t.Fatalf("the log: %q", log.of)
		}
		// Taken back and given again, and the log is told nothing more: what
		// is so now is the page's to say.
		m.mu.Lock()
		m.opened[0].fails(m.why)
		m.mu.Unlock()
		w.plug("192.168.1.60:5353").Send(ask(service, typePTR))
		time.Sleep(5 * time.Second)
		if finding = a.Finding(); finding.Found() || !finding.Refused() {
			t.Fatalf("taken back: %+v", finding)
		}
		m.let()
		time.Sleep(15 * time.Second)
		if finding = a.Finding(); !finding.Found() {
			t.Fatalf("given again: %+v", finding)
		}
		if len(log.of) != 3 {
			t.Fatalf("the log: %q", log.of)
		}
	})
}

// Any other failure is said as one, and a network that could not be opened
// is one of the machine's all the same.
func TestWhatElseKeepsTheServerFromANetworkIsSaidAsAFailure(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		m := &deaf{machine: home(&wire{}), why: errors.New("the cable was cut")}
		a, _ := announced(t, "Ecran", m)
		time.Sleep(time.Minute)
		if finding := a.Finding(); finding.Found() || finding.Refused() || finding.Networks[0].Why != domain.NotFoundFailed {
			t.Fatalf("%+v", finding)
		}
	})
	synctest.Test(t, func(t *testing.T) {
		m := home(&wire{})
		m.refuses = errors.New("the port is taken")
		a, _ := announced(t, "Ecran", m)
		time.Sleep(time.Minute)
		finding := a.Finding()
		if finding.Found() || len(finding.Networks) != 1 || finding.Networks[0].Network != "cable" || finding.Networks[0].Why != domain.NotFoundFailed {
			t.Fatalf("%+v", finding)
		}
		m.mu.Lock()
		m.refuses = nil
		m.mu.Unlock()
		time.Sleep(15 * time.Second)
		if finding = a.Finding(); !finding.Found() || len(finding.Networks) != 1 {
			t.Fatalf("once it opened: %+v", finding)
		}
	})
}

func TestWhatIsSoWhileANameIsTriedAndOnceItIsHad(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		a, _ := announced(t, "Ecran", home(&wire{}))
		time.Sleep(400 * time.Millisecond)
		if finding := a.Finding(); finding.Found() || finding.Name != "" || finding.Networks[0].Why != domain.NotFoundTrying || finding.Port != 32726 {
			t.Fatalf("while its name is tried: %+v", finding)
		}
		time.Sleep(5 * time.Second)
		if finding := a.Finding(); !finding.Found() || finding.Name != "Ecran" || finding.NamesTaken {
			t.Fatalf("%+v", finding)
		}
		// What is handed out is the asker's own.
		a.Finding().Networks[0].Announced = false
		if !a.Finding().Found() {
			t.Fatal("what was handed out is what is held")
		}
	})
	// Another server has the name: the one it ends with is said.
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		announced(t, "Ecran", home(w))
		time.Sleep(5 * time.Second)
		second := &machine{on: []Network{{Name: "cable", Index: 1, Addresses: addresses("192.168.1.11/24")}}, wires: map[string]*wire{"cable": w}}
		log := &lines{}
		b, _ := New("Ecran", 32726, second, chanceOf(2), log.add)
		ctx, cancel := context.WithCancel(context.Background())
		defer cancel()
		go b.Run(ctx)
		time.Sleep(10 * time.Second)
		if finding := b.Finding(); !finding.Found() || finding.Name != "Ecran (2)" {
			t.Fatalf("%+v", finding)
		}
	})
}

// A name its owner gives while the server runs: the old one is said goodbye
// to, so that it leaves an app's list at once, and the new one is tried as
// a first name is.
func TestANameGivenWhileItRunsIsToldAtOnce(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		a, log := announced(t, "Ecran", home(w))
		time.Sleep(5 * time.Second)
		renamed := time.Now()
		a.Call("Not this one")
		a.Call("Ecran upstairs")
		time.Sleep(100 * time.Microsecond)
		if finding := a.Finding(); finding.Found() || finding.Name != "" {
			t.Fatalf("while the new name is tried: %+v", finding)
		}
		time.Sleep(5 * time.Second)
		by := w.by(here, renamed)
		if len(by) != 6 {
			t.Fatalf("%d packets", len(by))
		}
		goodbye := by[0].m
		if !goodbye.response || len(goodbye.answers) != 4 || goodbye.answers[0].ttl != 0 || goodbye.answers[0].data != string(ours("Ecran").instance) {
			t.Fatalf("no goodbye to the old name: %+v", goodbye)
		}
		for i, s := range by[1:] {
			if i < 3 && !s.tries("Ecran upstairs") || i >= 3 && !s.says("Ecran upstairs") {
				t.Errorf("packet %d: %+v", i+1, s.m)
			}
		}
		if finding := a.Finding(); !finding.Found() || finding.Name != "Ecran upstairs" {
			t.Fatalf("%+v", finding)
		}
		if log.with(`as "Ecran upstairs"`) != 1 || len(log.of) != 2 {
			t.Fatalf("the log: %q", log.of)
		}
		// The name it has, given again, is nothing said.
		again := time.Now()
		a.Call("Ecran upstairs")
		time.Sleep(5 * time.Second)
		if by := w.by(here, again); len(by) != 0 {
			t.Fatalf("%d packets for the name it has", len(by))
		}
	})
}

func TestEveryNameTakenIsSaid(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		w := &wire{}
		a, _ := announced(t, "Ecran", home(w))
		taker := w.plug("192.168.1.50:5353")
		stop := time.After(30 * time.Second)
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
		if finding := a.Finding(); finding.Found() || !finding.NamesTaken {
			t.Fatalf("%+v", finding)
		}
		taker.Close()
		time.Sleep(2 * time.Minute)
		if finding := a.Finding(); !finding.Found() || finding.NamesTaken {
			t.Fatalf("once a name was free: %+v", finding)
		}
	})
}

func TestAServerThatIsNotAnnouncedSaysWhy(t *testing.T) {
	off := Unannounced{Machine: Machine{Listens: netip.IPv4Unspecified()}, Port: 32726, Off: true}.Finding()
	if !off.Off || off.Alone || off.Found() || off.Port != 32726 {
		t.Fatalf("%+v", off)
	}
	for _, on := range off.Networks {
		if on.Announced || len(on.Addresses) == 0 {
			t.Fatalf("%+v", on)
		}
	}
	alone := Unannounced{Machine: Machine{Listens: netip.MustParseAddr("127.0.0.1")}, Port: 32726}.Finding()
	if alone.Off || !alone.Alone || alone.Found() || len(alone.Networks) != 0 {
		t.Fatalf("%+v", alone)
	}
	// Switched off on its own machine: it is said to be on its own, and no
	// address of the home's is said.
	if both := (Unannounced{Machine: Machine{Listens: netip.MustParseAddr("127.0.0.1")}, Off: true}).Finding(); !both.Alone || !both.Off || len(both.Networks) != 0 {
		t.Fatalf("%+v", both)
	}
}
