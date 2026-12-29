package domain

import (
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

const (
	// MaxDevices is how many devices a server keeps.
	MaxDevices = 64
	// DeviceNameMaxCharacters is the most a device's name has.
	DeviceNameMaxCharacters = 64
	// deviceIDBytes is what a device is looked up by: 128 bits, not secret.
	deviceIDBytes = 16
	// deviceSecretBytes is what a device proves itself with: 256 bits.
	deviceSecretBytes = 32
	// credentialMaxInput bounds what is read of a credential somebody sent.
	credentialMaxInput = 128
)

// Device is one device that was paired: an app on a television, a phone, a
// computer. It lists and plays; it changes nothing of the server's.
type Device struct {
	// ID is what the device is looked up by. It is not secret.
	ID string
	// Secret is the hash of the device's secret, never the secret.
	Secret [sha256.Size]byte
	// Name is what the device called itself, for the owner to know it by.
	Name string
	// Platform is the word for what the device runs, or nothing.
	Platform string
	// Since is when it was paired.
	Since time.Time
	// Used is the day it was last used, or nothing: the day and no more.
	Used string
	// Guest is the id of the guest whose it is, or nothing: the owner's.
	Guest string
}

// NewCredential makes a device's credential: what the device is handed and
// sends with every request, the id it is looked up by, and what the server
// keeps of the secret.
func NewCredential(random Random) (credential, id string, kept [sha256.Size]byte, err error) {
	raw, err := random.Bytes(deviceIDBytes + deviceSecretBytes)
	if err != nil {
		return "", "", kept, err
	}
	id = base64.RawURLEncoding.EncodeToString(raw[:deviceIDBytes])
	secret := base64.RawURLEncoding.EncodeToString(raw[deviceIDBytes:])
	return id + "." + secret, id, sha256.Sum256([]byte(secret)), nil
}

// ReadCredential takes a credential apart: the id and the secret.
func ReadCredential(credential string) (id, secret string, ok bool) {
	if len(credential) > credentialMaxInput {
		return "", "", false
	}
	id, secret, ok = strings.Cut(credential, ".")
	if !ok || len(id) != base64.RawURLEncoding.EncodedLen(deviceIDBytes) ||
		len(secret) != base64.RawURLEncoding.EncodedLen(deviceSecretBytes) {
		return "", "", false
	}
	return id, secret, true
}

// Holds says whether a secret is this device's, in the same time whatever
// the secret is.
func (d Device) Holds(secret string) bool {
	given := sha256.Sum256([]byte(secret))
	return subtle.ConstantTimeCompare(given[:], d.Secret[:]) == 1
}

// Day is the day of a moment where the moment is, which is all that is
// kept of when a device was last used. The server's clock is the home's,
// so the day is the home's: a device used late in an evening was used that
// day, whatever the world's clock says of it.
func Day(moment time.Time) string {
	return moment.Format(time.DateOnly)
}

// ReadDeviceName is a name a device gave itself, as it is kept: one line of
// text with an end. It is shown to the owner, so nothing in it is taken
// that is not shown.
func ReadDeviceName(given string) (string, error) {
	name := strings.TrimSpace(given)
	if name == "" || !utf8.ValidString(name) || utf8.RuneCountInString(name) > DeviceNameMaxCharacters {
		return "", ErrNotAName
	}
	for _, r := range name {
		if !unicode.IsPrint(r) {
			return "", ErrNotAName
		}
	}
	return name, nil
}

// ReadPlatform is the word for what a device runs: a few small letters, or
// nothing.
func ReadPlatform(given string) (string, error) {
	if given == "" {
		return "", nil
	}
	if len(given) < 2 || len(given) > 16 {
		return "", ErrNotAName
	}
	for _, r := range given {
		if r < 'a' || r > 'z' {
			return "", ErrNotAName
		}
	}
	return given, nil
}
