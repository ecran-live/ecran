package system

import "crypto/rand"

// Random is the system's source of bytes nobody can guess.
type Random struct{}

// Bytes gives n of them.
func (Random) Bytes(n int) ([]byte, error) {
	b := make([]byte, n)
	if _, err := rand.Read(b); err != nil {
		return nil, err
	}
	return b, nil
}
