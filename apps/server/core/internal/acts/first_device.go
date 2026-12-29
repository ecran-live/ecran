package acts

import (
	"bytes"
	json "encoding/json/v2"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/cpace"
	"ecran.live/server/internal/domain"
)

// A first start from an app: how a server that nobody owns, on a machine
// with no screen, is reached by whoever read its word, with nothing of it
// in the clear on the way.
//
// The app is typed the word. The two prove to each other that they hold it,
// with the pairing's own proof over what the server kept of the word, and
// the app is paired as the server's first device: it is handed the server's
// key, and holds every later connection to it. It makes nobody the owner.
// The owner is made as ever, by the word and a password at the first
// start's own page, which the app then opens over a connection held to
// that key.

// AskFirst is an app asking with the word it was typed. It is answered from
// what the server kept of the word, and the answer is counted as a guess
// until its proof comes: the server cannot tell a right word from a wrong
// one before that. The same ask is told the same again, and is no new
// guess. Once an app proved the word, no other is answered: a first start
// pairs one device.
func (p *Pairing) AskFirst(session, message []byte) (reply, proof []byte, err error) {
	if len(session) != cpace.SessionBytes || len(message) != cpace.MessageBytes {
		return nil, nil, domain.ErrNotAMessage
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	// A server that started with its owner opened no first start; one that
	// was given its owner since closed its own, and holds nothing.
	if p.owner.first == nil {
		return nil, nil, domain.ErrFirstStartClosed
	}
	if told, has := p.byWord[string(session)]; has {
		// A session that was spent on a proof, or that comes back with
		// another message, is not answered again.
		if told.session == nil || !bytes.Equal(told.asked, message) {
			return nil, nil, domain.ErrNoPairing
		}
		return told.message, told.session.ServerProof(), nil
	}
	if p.first != nil {
		return nil, nil, domain.ErrNoPairing
	}
	held, err := p.owner.first.Held(p.clock.Now())
	if err != nil {
		return nil, nil, err
	}
	scalar, err := p.random.Bytes(cpace.ScalarBytes)
	if err != nil {
		return nil, nil, err
	}
	reply, shared, err := cpace.AnswerFirstStart(held, session, message, scalar)
	if err != nil {
		return nil, nil, domain.ErrNotAMessage
	}
	p.owner.first.Guessed()
	p.byWord[string(session)] = &answer{asked: bytes.Clone(message), message: reply, session: shared}
	return reply, shared.ServerProof(), nil
}

// ProveFirst is an app showing that it holds the word, and saying what it
// is called. One answer, one proof. The right one takes its guess back,
// makes the server's key, keeps the app as a device of the home's own and
// hands it, sealed, the key and its credential; whoever else was answered
// is left with nothing. Sent again as it was, it is told the same again.
func (p *Pairing) ProveFirst(session, proof, sealed []byte) ([]byte, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	told, has := p.byWord[string(session)]
	if p.first != nil {
		if has && told == p.first && cpace.SameProof(proof, told.session.DeviceProof()) {
			return told.handed, nil
		}
		return nil, domain.ErrNoPairing
	}
	if !has || told.session == nil {
		return nil, domain.ErrNoPairing
	}
	// One answer, one proof: whatever comes of it, this session is spent.
	shared := told.session
	told.session = nil
	if !cpace.SameProof(proof, shared.DeviceProof()) {
		return nil, domain.ErrNoPairing
	}
	// Refused once the first start is over: its minutes passed, or the
	// owner was made at the page since this app was answered.
	now := p.clock.Now()
	if err := p.owner.first.Proved(now); err != nil {
		return nil, err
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
	if len(p.devices.Devices()) >= domain.MaxDevices {
		return nil, domain.ErrTooManyDevices
	}
	public, err := p.serverKey(now)
	if err != nil {
		return nil, err
	}
	credential, id, kept, err := domain.NewCredential(p.random)
	if err != nil {
		return nil, err
	}
	if err := p.devices.AddDevice(domain.Device{ID: id, Secret: kept, Name: name, Platform: platform, Since: now}); err != nil {
		return nil, err
	}
	handover, err := json.Marshal(contract.Handover{Server: contract.HandoverServer{Key: public}, Credential: credential})
	if err != nil {
		return nil, err
	}
	told.session, told.handed = shared, shared.SealByServer(handover)
	p.first = told
	p.byWord = map[string]*answer{string(session): told}
	return told.handed, nil
}
