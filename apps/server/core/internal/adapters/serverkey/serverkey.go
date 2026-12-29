// Package serverkey makes the key a server is known by to the devices
// paired with it: ECDSA on the curve P-256.
//
// It is that kind of key because every system's own TLS takes it as a
// certificate's key, and takes few others: whatever later connections are
// held to, a device keeps the key it was handed when it was paired.
package serverkey

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"errors"
)

// Maker makes and reads the server's key.
type Maker struct{}

// ErrNotAKey: what is kept as the server's key is not one of this kind.
var ErrNotAKey = errors.New("that is not a key of the server's")

// Make is a new private key, as it is kept: PKCS #8.
func (Maker) Make() ([]byte, error) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		return nil, err
	}
	return x509.MarshalPKCS8PrivateKey(key)
}

// Public is the public half, as a device is handed it: the
// SubjectPublicKeyInfo a certificate carries, which says its own kind.
func (Maker) Public(private []byte) ([]byte, error) {
	parsed, err := x509.ParsePKCS8PrivateKey(private)
	if err != nil {
		return nil, ErrNotAKey
	}
	key, is := parsed.(*ecdsa.PrivateKey)
	if !is || key.Curve != elliptic.P256() {
		return nil, ErrNotAKey
	}
	return x509.MarshalPKIXPublicKey(&key.PublicKey)
}
