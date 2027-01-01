// Package doubles holds stand-ins for the ports, for the tests.
package doubles

import (
	"crypto/rand"
	"crypto/subtle"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/adapters/serverkey"
	"ecran.live/server/internal/cpace"
	"ecran.live/server/internal/domain"
)

// Clock is a clock the test moves.
type Clock struct {
	mu  sync.Mutex
	now time.Time
}

// NewClock is a clock at a fixed moment.
func NewClock() *Clock {
	return &Clock{now: time.Date(2030, 1, 1, 12, 0, 0, 0, time.UTC)}
}

// Now is the clock's time.
func (c *Clock) Now() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.now
}

// Advance moves the clock on.
func (c *Clock) Advance(d time.Duration) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.now = c.now.Add(d)
}

// Hasher keeps a password as it is: fast, and for tests alone. It counts
// how many passwords it was asked to verify.
type Hasher struct {
	mu       sync.Mutex
	verified int
}

// Hash is the password with a mark before it.
func (*Hasher) Hash(password string) (string, error) {
	return "plain$" + password, nil
}

// Verify compares.
func (h *Hasher) Verify(password, kept string) (bool, error) {
	h.mu.Lock()
	h.verified++
	h.mu.Unlock()
	return subtle.ConstantTimeCompare([]byte("plain$"+password), []byte(kept)) == 1, nil
}

// Verified is how many passwords were looked at.
func (h *Hasher) Verified() int {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.verified
}

// Records keeps the records in memory.
type Records struct {
	mu      sync.Mutex
	owner   *domain.Owner
	key     []byte
	devices []domain.Device
	plugins []domain.PluginOn
	secret  []byte
	matches []domain.Match
	guests  []domain.Guest
	files   []domain.FilePlugin
	folders []domain.NamedFolder
	name    string
	// updates is what the owner chose of the updates, and stable and beta
	// the lists that were held.
	updates      domain.UpdateChoice
	stable, beta domain.HeldRelease
	// tried is the version that was installed by the server's own word, and
	// NoTry what keeping one fails with, where a test says so.
	tried domain.InstallTry
	NoTry error
	// profiles are the people who watch, the home's and those under a guest.
	profiles []domain.Profile
	// standings are where each profile's films and episodes stand, and
	// broken those of them that cannot be read, until they are set aside.
	standings map[domain.StandingsOf]domain.Standings
	broken    map[domain.StandingsOf]bool
	// histories are each profile's plays, brokenHistories those of them
	// that cannot be read, until they are set aside, and historyWrites how
	// many times one was kept.
	histories       map[domain.StandingsOf]domain.History
	brokenHistories map[domain.StandingsOf]bool
	historyWrites   int
	lists           map[domain.StandingsOf]domain.MyList
	choices         map[domain.StandingsOf]domain.Choices
	// brokenLists and brokenChoices are those a test made unreadable.
	brokenLists, brokenChoices map[domain.StandingsOf]bool
}

// Devices are the paired devices.
func (r *Records) Devices() []domain.Device {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.devices)
}

// Device is the one with an id.
func (r *Records) Device(id string) (domain.Device, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	for _, device := range r.devices {
		if device.ID == id {
			return device, true
		}
	}
	return domain.Device{}, false
}

// AddDevice keeps one more.
func (r *Records) AddDevice(device domain.Device) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if device.Guest != "" && r.guestAt(device.Guest) < 0 {
		return domain.ErrNoSuchGuest
	}
	return r.addDevice(device)
}

func (r *Records) addDevice(device domain.Device) error {
	if slices.ContainsFunc(r.devices, func(d domain.Device) bool { return d.ID == device.ID }) {
		return domain.ErrDeviceExists
	}
	if len(r.devices) >= domain.MaxDevices {
		return domain.ErrTooManyDevices
	}
	r.devices = append(r.devices, device)
	return nil
}

// RemoveDevice takes one out.
func (r *Records) RemoveDevice(id string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.devices, func(d domain.Device) bool { return d.ID == id })
	if at < 0 {
		return domain.ErrNoSuchDevice
	}
	r.devices = slices.Delete(r.devices, at, at+1)
	return nil
}

// DeviceUsed notes the day a device was last used.
func (r *Records) DeviceUsed(id, day string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	for i := range r.devices {
		if r.devices[i].ID == id {
			r.devices[i].Used = day
			return nil
		}
	}
	return domain.ErrNoSuchDevice
}

// ServerKey is the server's private key.
func (r *Records) ServerKey() ([]byte, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.key, r.key != nil
}

// KeepServerKey keeps the first one.
func (r *Records) KeepServerKey(private []byte, _ time.Time) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.key != nil {
		return domain.ErrServerKeyExists
	}
	r.key = private
	return nil
}

// Owner is the owner's record.
func (r *Records) Owner() (domain.Owner, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.owner == nil {
		return domain.Owner{}, false
	}
	return *r.owner, true
}

// MakeOwner keeps the first owner.
func (r *Records) MakeOwner(owner domain.Owner) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.owner != nil {
		return domain.ErrOwnerExists
	}
	r.owner = &owner
	return nil
}

// ChangeOwner replaces the owner's record.
func (r *Records) ChangeOwner(owner domain.Owner) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.owner == nil {
		return domain.ErrNoOwner
	}
	r.owner = &owner
	return nil
}

// Device is a device's side of a pairing, as an app has it: the code it
// shows, the session it made, and the random its message was made from.
type Device struct {
	Code    string
	Session []byte
	scalar  []byte
	// Asked is its message.
	Asked []byte
	// Shared is the session with the server, once the server answered.
	Shared *cpace.Session
}

// NewDevice is a device that shows a code and is ready to ask.
func NewDevice(code string) *Device {
	d := &Device{Code: code, Session: make([]byte, cpace.SessionBytes), scalar: make([]byte, cpace.ScalarBytes)}
	rand.Read(d.Session)
	rand.Read(d.scalar)
	asked, err := cpace.Ask(code, d.Session, d.scalar)
	if err != nil {
		panic(err)
	}
	d.Asked = asked
	return d
}

// NewDeviceWithWord is an app that was typed a first start's word and is
// ready to ask with it.
func NewDeviceWithWord(word string) *Device {
	d := &Device{Session: make([]byte, cpace.SessionBytes), scalar: make([]byte, cpace.ScalarBytes)}
	rand.Read(d.Session)
	rand.Read(d.scalar)
	asked, err := cpace.AskFirstStart(domain.HeldOfWord(word), d.Session, d.scalar)
	if err != nil {
		panic(err)
	}
	d.Asked = asked
	return d
}

// Hear takes the server's answer, and says whether the server's proof is
// the one due: whether the server holds the code this device shows.
func (d *Device) Hear(message, proof []byte) bool {
	shared, err := cpace.Hear(d.Session, d.scalar, d.Asked, message)
	if err != nil {
		return false
	}
	d.Shared = shared
	return cpace.SameProof(proof, shared.ServerProof())
}

// Keys makes real keys, but one only: a P-256 key is made in a moment, and
// the tests of the acts want to see which key was handed over.
type Keys struct {
	serverkey.Maker
	mu   sync.Mutex
	made int
}

// Make counts, and makes.
func (k *Keys) Make() ([]byte, error) {
	k.mu.Lock()
	k.made++
	k.mu.Unlock()
	return k.Maker.Make()
}

// Made is how many keys were made.
func (k *Keys) Made() int {
	k.mu.Lock()
	defer k.mu.Unlock()
	return k.made
}

// NewDeviceHeard is a device that was answered by a server of its own
// imagining: it holds a session no real server shares.
func NewDeviceHeard(code string) *Device {
	d := NewDevice(code)
	scalar := make([]byte, cpace.ScalarBytes)
	rand.Read(scalar)
	message, _, err := cpace.Answer(code, d.Session, d.Asked, scalar)
	if err != nil {
		panic(err)
	}
	d.Hear(message, nil)
	return d
}
