// Package announce tells the home's network that the server is there, so
// that an app finds it without its address being typed: by multicast DNS
// (RFC 6762) and DNS-SD (RFC 6763), which Apple calls Bonjour.
//
// Everything it sends goes to the one address the whole network hears,
// which no router passes on. A network's connection has no way to send to
// anything else, so no question, forged or not, can have the server send to
// somebody. It reads what anybody on the network sends, held to its length
// (message.go), and answers only what came from its own subnet.
package announce

import (
	"context"
	"encoding/base32"
	"encoding/binary"
	"errors"
	"fmt"
	"net/netip"
	"slices"
	"strings"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// The times of RFC 6762, sections 6, 8.1 to 8.3.
const (
	tries        = 3
	betweenTries = 250 * time.Millisecond
	// times is how often a name just won is told, a second apart.
	times        = 2
	betweenTimes = time.Second
	// anAnswerAfter: an answer waits a moment, of a length nobody knows, so
	// that several servers asked at once do not all speak at once.
	answerLeast, answerSpread = 20 * time.Millisecond, 100 * time.Millisecond
	// aSecond is the least between two times the server speaks on a network,
	// whatever it is asked; where another tries its name, which waits for no
	// longer, it is a quarter of that.
	aSecond      = time.Second
	whenDefended = 250 * time.Millisecond
	// standsBack is how long the server waits when another tries the same
	// name at the same moment and comes first.
	standsBack = time.Second
	// standsBackMost is how often it does so for one name: what always comes
	// first and never has the name is no server.
	standsBackMost = 3
)

const (
	// namesMost is how many names in a row may be found taken; then whoever
	// takes them means to, and the server waits before it tries again.
	namesMost = 15
	tooMany   = time.Minute
	// lookEvery is how often the machine's networks are looked at: one may
	// come, go or change its address while the server runs.
	lookEvery = 10 * time.Second
)

// Network is one of the machine's networks, with the machine's addresses on
// it and how far each one's subnet goes.
type Network struct {
	Name      string
	Index     int
	Addresses []netip.Prefix
}

func (n Network) equal(other Network) bool {
	return n.Name == other.Name && n.Index == other.Index && slices.Equal(n.Addresses, other.Addresses)
}

// near says whether an address is on the network's own subnet.
func (n Network) near(address netip.Addr) bool {
	return slices.ContainsFunc(n.Addresses, func(p netip.Prefix) bool { return p.Contains(address.Unmap()) })
}

// Networks are the machine's, and what opens one.
type Networks interface {
	Now() ([]Network, error)
	Open(Network) (Connection, error)
}

// Connection is the server's place on one network. What is sent goes to the
// whole of it: there is no other way to send.
type Connection interface {
	Send(packet []byte) error
	Read(into []byte) (int, netip.AddrPort, error)
	Close() error
}

// Announcer announces one server.
type Announcer struct {
	base     string // the name it is given
	host     name
	port     uint16
	networks Networks
	random   domain.Random
	log      func(string, ...any)

	said   said
	places []*place
	heard  chan heard
	ended  chan ended

	taken     int       // names found taken, in a row
	allTaken  bool      // every name tried was taken, and it waits
	stoodBack int       // how often, for the name it tries
	won       time.Time // when the name it has was won
	told      string    // the name the log was last told
	complains map[string]bool
	unopened  []domain.FoundOn // the networks that could not be opened, at the last look

	// calls is the name the server was given since: the last one, where
	// there were several.
	calls chan string

	// mu holds what the owner's page is told, which is asked from elsewhere
	// than where the server is announced.
	mu      sync.Mutex
	finding domain.Finding
}

// place is the server on one network: how far it is with its name there.
type place struct {
	network Network
	conn    Connection
	closed  chan struct{}

	tried, announced int       // of tries, of times
	next             time.Time // when it tries or announces again
	answer           time.Time // when it answers; zero when nothing is asked
	spoke            time.Time // when it last said what it says
	why              error     // why nothing it sends goes out; nil while it does
}

type heard struct {
	place   *place
	message message
}

type ended struct {
	place *place
	err   error
}

// New announces a server by its name, at the port it listens on.
func New(given string, port uint16, networks Networks, random domain.Random, log func(string, ...any)) (*Announcer, error) {
	made, err := random.Bytes(10)
	if err != nil {
		return nil, err
	}
	host := "ecran-" + strings.ToLower(base32.StdEncoding.EncodeToString(made))
	a := &Announcer{
		base: given, host: nameOf(host, "local"), port: port, networks: networks, random: random, log: log,
		heard: make(chan heard), ended: make(chan ended), complains: map[string]bool{}, calls: make(chan string, 1),
	}
	a.call(given)
	a.note()
	return a, nil
}

// Call gives the server another name from now on: goodbye is said to the
// old one, and the new one is tried as a first name is. Of several given
// before the first is taken up, the last one counts.
func (a *Announcer) Call(given string) {
	for {
		select {
		case a.calls <- given:
			return
		default:
		}
		select {
		case <-a.calls:
		default:
		}
	}
}

// Finding is how the server stands on the machine's networks, as it was
// when the announcer last did anything.
func (a *Announcer) Finding() domain.Finding {
	a.mu.Lock()
	defer a.mu.Unlock()
	finding := a.finding
	finding.Networks = slices.Clone(finding.Networks)
	return finding
}

// note writes down how the server stands, for whoever asks.
func (a *Announcer) note() {
	finding := domain.Finding{Port: a.port, NamesTaken: a.allTaken, Networks: slices.Clone(a.unopened)}
	if !a.won.IsZero() {
		finding.Name = a.calledNow()
	}
	for _, p := range a.places {
		on := domain.FoundOn{Network: p.network.Name, Addresses: addressesOf(p.network), Announced: p.announced > 0 && p.why == nil}
		switch {
		case on.Announced:
		case p.why != nil:
			on.Why = whyNot(p.why)
		default:
			on.Why = domain.NotFoundTrying
		}
		finding.Networks = append(finding.Networks, on)
	}
	slices.SortStableFunc(finding.Networks, func(x, y domain.FoundOn) int { return strings.Compare(x.Network, y.Network) })
	a.mu.Lock()
	a.finding = finding
	a.mu.Unlock()
}

func addressesOf(n Network) []netip.Addr {
	at := make([]netip.Addr, 0, len(n.Addresses))
	for _, prefix := range n.Addresses {
		at = append(at, prefix.Addr())
	}
	return at
}

// whyNot is why a network takes nothing of the server's: the system it runs
// on does not let it send there, or anything else.
func whyNot(err error) domain.NotFoundWhy {
	if refusal != nil && errors.Is(err, refusal) {
		return domain.NotFoundRefused
	}
	return domain.NotFoundFailed
}

// calledNow is the name the server tries or has.
func (a *Announcer) calledNow() string {
	return string(a.said.instance[1 : 1+a.said.instance[0]])
}

// Run announces the server until it is told to end, and then says goodbye.
// Nothing that goes wrong here ends the server: it is a line in its log.
func (a *Announcer) Run(ctx context.Context) {
	defer a.leave()
	var look time.Time
	for {
		now := time.Now()
		if !now.Before(look) {
			a.look(now)
			look = now.Add(lookEvery)
		}
		next := look
		for _, p := range slices.Clone(a.places) {
			if at := a.act(p, time.Now()); at.Before(next) {
				next = at
			}
		}
		a.note()
		timer := time.NewTimer(time.Until(next))
		select {
		case <-ctx.Done():
			timer.Stop()
			return
		case given := <-a.calls:
			a.rename(given, time.Now())
		case h := <-a.heard:
			a.hear(h.place, h.message, time.Now())
		case e := <-a.ended:
			if slices.Contains(a.places, e.place) { // not one let go already
				a.complain(e.place.network, e.err)
				a.drop(e.place)
			}
		case <-timer.C:
		}
		timer.Stop()
	}
}

// look follows the machine's networks: one that is new is tried, one that
// went or changed is let go.
func (a *Announcer) look(now time.Time) {
	networks, err := a.networks.Now()
	if err != nil {
		a.once("", "the machine's networks cannot be read, so the server is not announced: %v", err)
		return
	}
	for _, p := range slices.Clone(a.places) {
		if !slices.ContainsFunc(networks, p.network.equal) {
			a.drop(p)
		}
	}
	a.unopened = nil
	for _, network := range networks {
		if slices.ContainsFunc(a.places, func(p *place) bool { return p.network.equal(network) }) {
			continue
		}
		conn, err := a.networks.Open(network)
		if err != nil {
			a.complain(network, err)
			a.unopened = append(a.unopened, domain.FoundOn{Network: network.Name, Addresses: addressesOf(network), Why: whyNot(err)})
			continue
		}
		p := &place{network: network, conn: conn, closed: make(chan struct{})}
		p.next = now.Add(a.upTo(betweenTries))
		a.places = append(a.places, p)
		go a.read(p)
	}
}

// act does what is due on a network, and says when something next is.
func (a *Announcer) act(p *place, now time.Time) time.Time {
	if !p.next.IsZero() && !now.Before(p.next) {
		switch {
		case p.tried < tries:
			if a.send(p, a.said.trying(), now) {
				p.tried++
				p.next = now.Add(betweenTries)
			}
		case now.Before(p.spoke.Add(aSecond)):
			p.next = p.spoke.Add(aSecond)
		default:
			if a.speak(p, now) {
				a.has(now)
				if p.announced++; p.announced < times {
					p.next = now.Add(betweenTimes)
				} else {
					p.next = time.Time{}
				}
			}
		}
	}
	if !p.answer.IsZero() && !now.Before(p.answer) {
		a.speak(p, now)
	}
	next := now.Add(lookEvery)
	for _, at := range []time.Time{p.next, p.answer} {
		if !at.IsZero() && at.Before(next) {
			next = at
		}
	}
	return next
}

// hear takes one message from a network.
func (a *Announcer) hear(p *place, m message, now time.Time) {
	if !slices.Contains(a.places, p) {
		return
	}
	// Until the first try is sent, what is heard may be an old answer still
	// on its way.
	trying, stands := p.tried > 0 && p.announced == 0, p.announced > 0
	switch {
	case m.response && trying && a.said.taken(m, true):
		a.another(now)
	case m.response && stands && a.said.taken(m, false):
		// Two have one name: both try again, and one of them finds it taken.
		p.tried, p.announced, p.answer = 0, 0, time.Time{}
		p.next = now
	case m.response:
	case trying:
		if other, first := a.said.tried(m); other && first {
			// A server that comes first has the name a second from now, and
			// says so when it is tried again.
			if a.stoodBack++; a.stoodBack > standsBackMost {
				a.another(now)
				return
			}
			p.tried = 0
			p.next = now.Add(standsBack)
		}
	case stands:
		if other, _ := a.said.tried(m); other {
			a.answerBy(p, later(now, p.spoke.Add(whenDefended)))
		} else if a.said.asked(m) {
			a.answerBy(p, later(now.Add(answerLeast+a.upTo(answerSpread)), p.spoke.Add(aSecond)))
		}
	}
}

// answerBy has the server answer at a moment, or before it if it was about
// to: one answer serves every question that waits.
func (a *Announcer) answerBy(p *place, at time.Time) {
	if p.answer.IsZero() || at.Before(p.answer) {
		p.answer = at
	}
}

func later(a, b time.Time) time.Time {
	if a.Before(b) {
		return b
	}
	return a
}

// another gives the server the next name, "Ecran (2)", and has it tried on
// every network. No goodbye is said to the old one: it is another server's.
func (a *Announcer) another(now time.Time) {
	if !a.won.IsZero() && now.Sub(a.won) >= tooMany {
		a.taken = 0
	}
	a.won, a.stoodBack = time.Time{}, 0
	a.taken++
	wait := time.Duration(0)
	if a.taken >= namesMost {
		a.once("names", "every name the server tries on the network is taken, up to %q: it is not announced, and tries again every minute", a.numbered(a.taken))
		a.taken, wait, a.allTaken = 0, tooMany, true
	}
	a.call(a.numbered(a.taken + 1))
	for _, p := range a.places {
		p.tried, p.announced, p.answer = 0, 0, time.Time{}
		p.next = now.Add(wait + a.upTo(betweenTries))
	}
}

func (a *Announcer) numbered(n int) string {
	if n < 2 {
		return a.base
	}
	return fmt.Sprintf("%s (%d)", a.base, n)
}

// call is the name the server tries from here on.
func (a *Announcer) call(given string) {
	a.said = said{instance: name(append([]byte{byte(len(given))}, given...)) + service, host: a.host, port: a.port}
}

// rename gives the server another name: goodbye is said to the old one
// where it was announced, and the new one is tried on every network.
func (a *Announcer) rename(given string, now time.Time) {
	if given == a.base {
		return
	}
	for _, p := range a.places {
		if p.announced > 0 && p.why == nil {
			p.conn.Send(a.said.whole(p.network.Addresses, false))
		}
	}
	a.base, a.taken, a.allTaken, a.stoodBack, a.won = given, 0, false, 0, time.Time{}
	a.call(given)
	for _, p := range a.places {
		p.tried, p.announced, p.answer = 0, 0, time.Time{}
		p.next = now.Add(a.upTo(betweenTries))
	}
}

// has notes that the name is the server's, and tells the log once.
func (a *Announcer) has(now time.Time) {
	if !a.won.IsZero() {
		return
	}
	a.won, a.stoodBack, a.allTaken = now, 0, false
	if given := a.calledNow(); given != a.told {
		a.told = given
		a.log("the server is announced on the home's network as %q", given)
	}
}

func (a *Announcer) speak(p *place, now time.Time) bool {
	p.spoke, p.answer = now, time.Time{}
	return a.send(p, a.said.whole(p.network.Addresses, true), now)
}

// send sends to a network. Where the network takes nothing, the server
// begins there again in a while, as on a network that is new: a system may
// let it send only once its person said so, long after the start.
func (a *Announcer) send(p *place, packet []byte, now time.Time) bool {
	err := p.conn.Send(packet)
	if err != nil {
		a.complain(p.network, err)
		p.why = err
		p.tried, p.announced, p.answer = 0, 0, time.Time{}
		p.next = now.Add(lookEvery)
		return false
	}
	if p.why != nil {
		p.why = nil
		a.once("back on "+p.network.Name, "the server can send on %s now, and is announced there", p.network.Name)
	}
	return true
}

// read takes what comes from one network, until it is closed. What is not
// from its own subnet, or not from a responder's port, is passed over: a
// question from any other port asks for an answer to itself alone, which
// the server never gives.
func (a *Announcer) read(p *place) {
	packet := make([]byte, packetMost)
	for {
		n, from, err := p.conn.Read(packet)
		if err != nil {
			select {
			case a.ended <- ended{p, err}:
			case <-p.closed:
			}
			return
		}
		if from.Port() != port || !p.network.near(from.Addr()) {
			continue
		}
		m, err := readMessage(packet[:n])
		if err != nil {
			continue
		}
		select {
		case a.heard <- heard{p, m}:
		case <-p.closed:
			return
		}
	}
}

// drop lets a network go.
func (a *Announcer) drop(p *place) {
	if at := slices.Index(a.places, p); at >= 0 {
		a.places = slices.Delete(a.places, at, at+1)
		close(p.closed)
		p.conn.Close()
	}
}

// leave says goodbye where the server was announced, so that it leaves an
// app's list at once, and closes everything.
func (a *Announcer) leave() {
	for _, p := range slices.Clone(a.places) {
		if p.announced > 0 && p.why == nil {
			p.conn.Send(a.said.whole(p.network.Addresses, false))
		}
		a.drop(p)
	}
	a.note()
}

// complain writes what went wrong on a network into the log, once a network:
// what is so now is the owner's page's to say, and the log does not fill.
func (a *Announcer) complain(n Network, err error) {
	a.once("on "+n.Name, "the server is not announced on %s: %v", n.Name, err)
}

func (a *Announcer) once(about, format string, args ...any) {
	if !a.complains[about] {
		a.complains[about] = true
		a.log(format, args...)
	}
}

// upTo is a wait nobody can guess, below the most given.
func (a *Announcer) upTo(most time.Duration) time.Duration {
	b, err := a.random.Bytes(2)
	if err != nil {
		return most
	}
	return most * time.Duration(binary.BigEndian.Uint16(b)) / (1 << 16)
}
