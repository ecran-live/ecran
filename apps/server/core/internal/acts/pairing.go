package acts

import (
	"bytes"
	"crypto/sha256"
	json "encoding/json/v2"
	"errors"
	"sync"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/cpace"
	"ecran.live/server/internal/domain"
)

// Pairing is how a device becomes one of the server's.
//
// The device shows a code and asks, again and again. The server keeps
// nothing for a device that asks: until the owner types a code there is
// nothing to answer with. A code the owner typed stands for a moment and
// answers a few askers; the one whose code it is can prove so, and is
// handed the server's key and a credential. Nothing is ever picked from a
// list of devices asking.
type Pairing struct {
	owner   *Owner
	devices domain.DeviceRecords
	guests  *Guests
	kept    domain.KeyRecords
	keys    domain.ServerKeys
	clock   domain.Clock
	random  domain.Random

	// mu holds the typed code: an ask or a proof is looked at whole before
	// the next one.
	mu    sync.Mutex
	typed *typedCode
	// codes is how many codes were typed on the page of each link.
	codes map[[sha256.Size]byte]int
	// byWord are the apps a first start answered, by their session, and
	// first the one that proved it holds the word (first_device.go).
	byWord map[string]*answer
	first  *answer
}

// NewPairing puts the acts together.
func NewPairing(owner *Owner, devices domain.DeviceRecords, guests *Guests, kept domain.KeyRecords, keys domain.ServerKeys, clock domain.Clock, random domain.Random) *Pairing {
	return &Pairing{owner: owner, devices: devices, guests: guests, kept: kept, keys: keys, clock: clock, random: random, codes: map[[sha256.Size]byte]int{}, byWord: map[string]*answer{}}
}

// typedCode is a code the owner typed, or a guest on their link's page, and
// what came of it.
//
// One stands at a time: a device that asks does not say which code it
// shows, so with two the server would answer it with the wrong one.
type typedCode struct {
	code  string
	since time.Time
	// guest is the id of the guest whose device it pairs, or nothing.
	guest string
	// from is the network it was typed from.
	from string
	// link is the hash of the link's secret whose page it was typed on, or
	// nil where the owner typed it.
	link *[sha256.Size]byte
	// answers are the askers it answered, by their session. Their number
	// is the number of guesses at the code that were handed out.
	answers map[string]*answer
	// paired is the device it paired, once it has.
	paired *domain.Device
	// done is the answer that paired it, kept so that a device whose last
	// request was lost on the way is told the same again.
	done *answer
}

// answer is what one asker was told, and what is due from it.
type answer struct {
	// network is where the asker asked from; near, that it is the network
	// the code was typed from.
	network string
	near    bool
	asked   []byte
	message []byte
	session *cpace.Session
	// handed is what the device was handed, sealed, once it proved itself.
	handed []byte
}

func (t *typedCode) stands(now time.Time) bool {
	return t != nil && t.paired == nil && now.Sub(t.since) < domain.TypedCodeLife
}

// Type is the owner typing the code a device shows. It widens the server,
// so the password must have been given a moment ago. A code the owner types
// takes the place of the one before it, whoever typed that. The device is
// the guest's whose id is given, or the owner's where that is said
// (OwnersOwn), or where there are no guests whose it could be. from is
// where the code was typed.
func (p *Pairing) Type(token, typed, guest string, from domain.From) error {
	if err := p.owner.JustAsked(token); err != nil {
		return err
	}
	code, err := domain.ReadCode(typed)
	if err != nil {
		return err
	}
	switch {
	case guest == domain.OwnersOwn:
		guest = ""
	case guest == "" && p.guests.any():
		return domain.ErrNotSaidWhose
	}
	if _, err := p.guests.held(domain.Device{Guest: guest}); err != nil {
		if errors.Is(err, domain.ErrNotPaired) {
			return domain.ErrNoSuchGuest
		}
		return err
	}
	if len(p.devices.Devices()) >= domain.MaxDevices {
		return domain.ErrTooManyDevices
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	p.typed = &typedCode{code: code, since: p.clock.Now(), guest: guest, from: from.Network(), answers: map[string]*answer{}}
	return nil
}

// TypeInvited is somebody typing the code their device shows on the page of
// a link. The link is what lets them: it pairs one device, of the guest it
// was made for, and is used up by the device that is paired and not by a
// code, which may be mistyped. It takes no code's place but its own: the
// owner's, or another guest's, stands its minute out.
func (p *Pairing) TypeInvited(secret, typed string, from domain.From) error {
	guest, err := p.guests.Invited(secret)
	if err != nil {
		return err
	}
	code, err := domain.ReadCode(typed)
	if err != nil {
		return err
	}
	if len(p.devices.Devices()) >= domain.MaxDevices {
		return domain.ErrTooManyDevices
	}
	link, _ := domain.ReadInvitation(secret)
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	if p.typed.stands(now) && !p.typed.on(link) {
		return domain.ErrAnotherPairing
	}
	if p.codes[link] >= domain.InvitationCodes {
		delete(p.codes, link)
		return p.guests.worn(guest.ID, link)
	}
	p.codes[link]++
	p.typed = &typedCode{code: code, since: now, guest: guest.ID, from: from.Network(), link: &link, answers: map[string]*answer{}}
	return nil
}

// on says whether a code was typed on the page of a link.
func (t *typedCode) on(link [sha256.Size]byte) bool {
	return t != nil && t.link != nil && *t.link == link
}

// Ask is a device asking to be paired. While no code stands, or the code
// that stands has answered its few, the device waits and nothing is kept of
// it. Otherwise it is answered with the code that stands, once: asking the
// same again is told the same again.
//
// Who asks from the network the code was typed from may be given any answer
// that is left. Who asks from elsewhere shares a few, one to a network: an
// answer is a guess at the code, and whoever asks without end would
// otherwise have every one of them before the device that shows the code.
func (p *Pairing) Ask(session, message []byte, from domain.From) (answered bool, reply, proof []byte, err error) {
	if len(session) != cpace.SessionBytes || len(message) != cpace.MessageBytes {
		return false, nil, nil, domain.ErrNotAMessage
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if !p.typed.stands(p.clock.Now()) {
		return false, nil, nil, nil
	}
	if told, has := p.typed.answers[string(session)]; has {
		// A session that was answered and then spent on a proof, or that
		// comes back with another message, is not answered again.
		if told.session == nil || !bytes.Equal(told.asked, message) {
			return false, nil, nil, nil
		}
		return true, told.message, told.session.ServerProof(), nil
	}
	if len(p.typed.answers) >= domain.TypedCodeAnswers {
		return false, nil, nil, nil
	}
	network := from.Network()
	near := network != "" && network == p.typed.from
	if !near {
		elsewhere := 0
		for _, told := range p.typed.answers {
			if told.near {
				continue
			}
			if elsewhere++; told.network == network || elsewhere >= domain.TypedCodeAnswersElsewhere {
				return false, nil, nil, nil
			}
		}
	}
	scalar, err := p.random.Bytes(cpace.ScalarBytes)
	if err != nil {
		return false, nil, nil, err
	}
	reply, shared, err := cpace.Answer(p.typed.code, session, message, scalar)
	if err != nil {
		return false, nil, nil, domain.ErrNotAMessage
	}
	p.typed.answers[string(session)] = &answer{network: network, near: near, asked: bytes.Clone(message), message: reply, session: shared}
	return true, reply, shared.ServerProof(), nil
}

// Prove is a device showing that it holds the code the owner typed, and
// saying what it is called. A proof that is not the one due ends that
// pairing: the device shows another code. The right one makes the device a
// record and hands it, sealed, the server's key and its credential; the
// typed code is used up, and whoever else it answered is left with nothing.
func (p *Pairing) Prove(session, proof, sealed []byte) ([]byte, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	if p.typed == nil || now.Sub(p.typed.since) >= domain.TypedCodeLife {
		return nil, domain.ErrNoPairing
	}
	if p.typed.paired != nil {
		// The pairing is made. Only the device that made it is told so
		// again, and nothing is made twice.
		if told := p.typed.answers[string(session)]; told != nil && told == p.typed.done && cpace.SameProof(proof, told.session.DeviceProof()) {
			return told.handed, nil
		}
		return nil, domain.ErrNoPairing
	}
	told, has := p.typed.answers[string(session)]
	if !has || told.session == nil {
		return nil, domain.ErrNoPairing
	}
	// One answer, one proof: whatever comes of it, this session is spent.
	shared := told.session
	told.session = nil
	if !cpace.SameProof(proof, shared.DeviceProof()) {
		return nil, domain.ErrNoPairing
	}
	said, err := shared.OpenFromDevice(sealed)
	if err != nil {
		return nil, domain.ErrNoPairing
	}
	var introduction contract.Introduction
	if err := json.Unmarshal(said, &introduction); err != nil {
		return nil, domain.ErrNotAName
	}
	name, err := domain.ReadDeviceName(introduction.Name)
	if err != nil {
		return nil, err
	}
	platform, err := domain.ReadPlatform(introduction.Platform)
	if err != nil {
		return nil, err
	}
	public, err := p.serverKey(now)
	if err != nil {
		return nil, err
	}
	credential, id, kept, err := domain.NewCredential(p.random)
	if err != nil {
		return nil, err
	}
	device := domain.Device{ID: id, Secret: kept, Name: name, Platform: platform, Since: now}
	// A link is used up in the same step that keeps the device: looked at
	// here, and marked used later, it would pair two that come at once.
	if link := p.typed.link; link != nil {
		err = p.guests.records.AddInvited(device, *link, now)
		delete(p.codes, *link)
	} else {
		device.Guest = p.typed.guest
		err = p.devices.AddDevice(device)
	}
	if err != nil {
		return nil, err
	}
	handover, err := json.Marshal(contract.Handover{Server: contract.HandoverServer{Key: public}, Credential: credential})
	if err != nil {
		return nil, err
	}
	told.session, told.handed = shared, shared.SealByServer(handover)
	p.typed.paired, p.typed.done = &device, told
	p.typed.code = ""
	p.typed.answers = map[string]*answer{string(session): told}
	return told.handed, nil
}

// serverKey is the public half of the server's own key, which is made when
// the first device is paired.
func (p *Pairing) serverKey(now time.Time) ([]byte, error) {
	private, has := p.kept.ServerKey()
	if !has {
		made, err := p.keys.Make()
		if err != nil {
			return nil, err
		}
		if err := p.kept.KeepServerKey(made, now); err != nil {
			return nil, err
		}
		private = made
	}
	return p.keys.Public(private)
}

// PairingState is where a code the owner typed stands.
type PairingState int

const (
	// NoCode: no code was typed, or what came of the last one is long past.
	NoCode PairingState = iota
	// CodeStands: a code was typed and waits for the device that shows it.
	CodeStands
	// CodePaired: the code paired a device.
	CodePaired
	// CodeUnanswered: the code's moment passed and no device proved it.
	CodeUnanswered
)

// State is what the owner's page shows of the code the owner typed last, and
// the device it paired when it paired one. Of a code typed on a link's page
// it says nothing: the owner typed none.
func (p *Pairing) State() (PairingState, domain.Device) {
	return p.state(func(t *typedCode) bool { return t.link == nil })
}

// StateInvited is the same, for the page of a link and of the codes typed
// there alone.
func (p *Pairing) StateInvited(secret string) (PairingState, domain.Device) {
	link, ok := domain.ReadInvitation(secret)
	if !ok {
		return NoCode, domain.Device{}
	}
	return p.state(func(t *typedCode) bool { return t.on(link) })
}

func (p *Pairing) state(whose func(*typedCode) bool) (PairingState, domain.Device) {
	p.mu.Lock()
	defer p.mu.Unlock()
	now := p.clock.Now()
	switch {
	case p.typed == nil || !whose(p.typed) || now.Sub(p.typed.since) >= domain.PairingOutcomeLife:
		return NoCode, domain.Device{}
	case p.typed.paired != nil:
		return CodePaired, *p.typed.paired
	case p.typed.stands(now):
		return CodeStands, domain.Device{}
	}
	return CodeUnanswered, domain.Device{}
}
