package contract

import (
	"encoding/base64"
	"errors"
)

// Bytes is how the contract writes bytes: base64 with the alphabet that is
// safe in an address, and no padding.
type Bytes []byte

var encoding = base64.RawURLEncoding.Strict()

// errBytes: not bytes as the contract writes them.
var errBytes = errors.New("not base64url without padding")

// MarshalText writes the bytes.
func (b Bytes) MarshalText() ([]byte, error) {
	return encoding.AppendEncode(nil, b), nil
}

// UnmarshalText reads them, and refuses anything written another way.
func (b *Bytes) UnmarshalText(text []byte) error {
	decoded, err := encoding.AppendDecode(nil, text)
	if err != nil {
		return errBytes
	}
	*b = decoded
	return nil
}
