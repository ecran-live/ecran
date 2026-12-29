package cpace

import (
	"crypto/hkdf"
	"crypto/hmac"
	"crypto/sha512"
	"errors"

	"golang.org/x/crypto/chacha20poly1305"
)

// Session is what a side holds once it has the other's message: the key
// the two share if, and only if, they started from the same code.
//
// Neither side knows yet whether the other holds it. Each shows it with a
// proof, and a side that was shown a wrong one ends there.
type Session struct {
	sid      []byte
	key      [sha512.Size]byte
	asked    []byte
	answered []byte
}

func newSession(sid, k, ya, ada, yb, adb []byte) *Session {
	return &Session{
		sid:      append([]byte(nil), sid...),
		key:      intermediateKey(sid, k, ya, ada, yb, adb),
		asked:    lvCat(ya, ada),
		answered: lvCat(yb, adb),
	}
}

// proof is the draft's key confirmation (its section 10.4): a tag over the
// message a side sent, under a key made from the session's.
func (s *Session) proof(message []byte) []byte {
	macKey := sha512.Sum512(append(append([]byte("CPaceMac"), s.sid...), s.key[:]...))
	mac := hmac.New(sha512.New, macKey[:])
	mac.Write(message)
	return mac.Sum(nil)
}

// DeviceProof is what the device sends to show it holds the key.
func (s *Session) DeviceProof() []byte { return s.proof(s.asked) }

// ServerProof is what the server sends to show it holds the key.
func (s *Session) ServerProof() []byte { return s.proof(s.answered) }

// SameProof compares a proof that was sent with the one that was due, in
// the same time wherever they differ.
func SameProof(sent, due []byte) bool { return hmac.Equal(sent, due) }

// The two things said inside a session, each sealed under a key of its
// own. A key seals one message and no other, which is why the seal's
// counter can stand at nothing.
const (
	fromDevice = "ecran pairing 1: the device, sealed"
	fromServer = "ecran pairing 1: the server, sealed"
)

// ErrSealed: what was sent sealed was not sealed with this session's key.
var ErrSealed = errors.New("that was not sealed in this pairing")

func (s *Session) seal(direction string, plain []byte) []byte {
	return s.aead(direction).Seal(nil, make([]byte, chacha20poly1305.NonceSize), plain, nil)
}

func (s *Session) open(direction string, sealed []byte) ([]byte, error) {
	plain, err := s.aead(direction).Open(nil, make([]byte, chacha20poly1305.NonceSize), sealed, nil)
	if err != nil {
		return nil, ErrSealed
	}
	return plain, nil
}

func (s *Session) aead(direction string) interface {
	Seal(dst, nonce, plaintext, additionalData []byte) []byte
	Open(dst, nonce, ciphertext, additionalData []byte) ([]byte, error)
} {
	key, err := hkdf.Key(sha512.New, s.key[:], s.sid, direction, chacha20poly1305.KeySize)
	if err != nil {
		panic("cpace: " + err.Error())
	}
	aead, err := chacha20poly1305.New(key)
	if err != nil {
		panic("cpace: " + err.Error())
	}
	return aead
}

// SealByDevice seals what the device says of itself.
func (s *Session) SealByDevice(plain []byte) []byte { return s.seal(fromDevice, plain) }

// OpenFromDevice opens it, at the server.
func (s *Session) OpenFromDevice(sealed []byte) ([]byte, error) { return s.open(fromDevice, sealed) }

// SealByServer seals what the server hands the device.
func (s *Session) SealByServer(plain []byte) []byte { return s.seal(fromServer, plain) }

// OpenFromServer opens it, at the device.
func (s *Session) OpenFromServer(sealed []byte) ([]byte, error) { return s.open(fromServer, sealed) }
