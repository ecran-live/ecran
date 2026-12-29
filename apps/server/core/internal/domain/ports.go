package domain

import "time"

// Records is where the server keeps what must outlive it.
//
// Whether the server has an owner is read from here and from nowhere else:
// a second note of it, kept apart, can disagree with the record.
type Records interface {
	// Owner is the owner's record, and whether there is one.
	Owner() (Owner, bool)
	// MakeOwner keeps the first owner. It answers ErrOwnerExists when there
	// is one already: of two that try at once, one is refused.
	MakeOwner(Owner) error
	// ChangeOwner replaces the owner's record. It answers ErrNoOwner when
	// there is none.
	ChangeOwner(Owner) error
}

// DeviceRecords is where the paired devices are kept.
type DeviceRecords interface {
	// Devices are all of them, the first paired first.
	Devices() []Device
	// Device is the one with an id, and whether there is one.
	Device(id string) (Device, bool)
	// AddDevice keeps one more. It answers ErrTooManyDevices at MaxDevices
	// and ErrDeviceExists for an id that is kept already, and
	// ErrNoSuchGuest for a device of a guest there is none of.
	AddDevice(Device) error
	// RemoveDevice takes one out. It answers ErrNoSuchDevice when there is
	// none with that id.
	RemoveDevice(id string) error
	// DeviceUsed notes the day a device was last used.
	DeviceUsed(id, day string) error
}

// KeyRecords is where the server's own key is kept.
type KeyRecords interface {
	// ServerKey is the server's private key as ServerKeys made it, and
	// whether there is one.
	ServerKey() ([]byte, bool)
	// KeepServerKey keeps the first one. It answers ErrServerKeyExists
	// when there is one already.
	KeepServerKey(private []byte, since time.Time) error
}

// ServerKeys makes the key a server is known by to the devices paired with
// it, and reads the public half out of the private one.
type ServerKeys interface {
	// Make is a new private key, as it is kept.
	Make() ([]byte, error)
	// Public is the public half, as a device is handed it.
	Public(private []byte) ([]byte, error)
}

// Hasher turns a password into what is kept of it.
type Hasher interface {
	// Hash is what is kept: it carries its own parameters.
	Hash(password string) (string, error)
	// Verify says whether a password is the one that was hashed.
	Verify(password, hash string) (bool, error)
}

// Clock is the time.
type Clock interface {
	Now() time.Time
}

// Random gives bytes nobody can guess.
type Random interface {
	Bytes(n int) ([]byte, error)
}
