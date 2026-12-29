// Package argon keeps a password as Argon2id's hash of it.
package argon

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"fmt"
	"strings"

	"golang.org/x/crypto/argon2"
)

// The parameters a new hash is made with: OWASP's for Argon2id. A hash
// carries its own, so these can be raised and the hashes kept before still
// verify.
const (
	memoryKiB = 19 * 1024
	passes    = 2
	threads   = 1
	saltBytes = 16
	keyBytes  = 32
)

// What is taken from a kept hash at the most. A record that asks for more
// is refused before any memory is given to it.
const (
	maxMemoryKiB = 1024 * 1024
	maxPasses    = 16
	maxThreads   = 16
	maxKeyBytes  = 128
)

// ErrMalformed is a kept hash that is not one of these.
var ErrMalformed = errors.New("argon: not an Argon2id hash")

// Hasher hashes one password at a time, so that many sign-ins at once take
// the memory of one.
type Hasher struct {
	one chan struct{}
}

// New is a Hasher.
func New() *Hasher {
	return &Hasher{one: make(chan struct{}, 1)}
}

// Hash is what is kept of a password, in the PHC string format:
// $argon2id$v=19$m=…,t=…,p=…$salt$hash.
func (h *Hasher) Hash(password string) (string, error) {
	salt := make([]byte, saltBytes)
	if _, err := rand.Read(salt); err != nil {
		return "", err
	}
	key := h.key(password, salt, passes, memoryKiB, threads, keyBytes)
	return fmt.Sprintf("$argon2id$v=%d$m=%d,t=%d,p=%d$%s$%s", argon2.Version, memoryKiB, passes, threads,
		base64.RawStdEncoding.EncodeToString(salt), base64.RawStdEncoding.EncodeToString(key)), nil
}

// Verify says whether a password is the one a kept hash was made from.
func (h *Hasher) Verify(password, kept string) (bool, error) {
	parts := strings.Split(kept, "$")
	if len(parts) != 6 || parts[0] != "" || parts[1] != "argon2id" {
		return false, ErrMalformed
	}
	var version int
	if _, err := fmt.Sscanf(parts[2], "v=%d", &version); err != nil || version != argon2.Version {
		return false, ErrMalformed
	}
	var memory, time uint32
	var par uint8
	if _, err := fmt.Sscanf(parts[3], "m=%d,t=%d,p=%d", &memory, &time, &par); err != nil {
		return false, ErrMalformed
	}
	salt, err := base64.RawStdEncoding.DecodeString(parts[4])
	if err != nil {
		return false, ErrMalformed
	}
	want, err := base64.RawStdEncoding.DecodeString(parts[5])
	if err != nil {
		return false, ErrMalformed
	}
	if memory == 0 || memory > maxMemoryKiB || time == 0 || time > maxPasses || par == 0 || par > maxThreads ||
		len(salt) < 8 || len(want) < 16 || len(want) > maxKeyBytes {
		return false, ErrMalformed
	}
	got := h.key(password, salt, time, memory, par, uint32(len(want)))
	return subtle.ConstantTimeCompare(got, want) == 1, nil
}

func (h *Hasher) key(password string, salt []byte, time, memory uint32, par uint8, size uint32) []byte {
	h.one <- struct{}{}
	defer func() { <-h.one }()
	return argon2.IDKey([]byte(password), salt, time, memory, par, size)
}
