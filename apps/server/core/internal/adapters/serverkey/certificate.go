package serverkey

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"math/big"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Certificates is the server's certificate, made from its own key. TLS needs
// one to carry the key; a device that was paired holds the server to the key
// and to nothing else in it, so nobody vouches for it, it names no address,
// and it is made anew at each start and kept nowhere.
//
// Until the first device is paired the server has no key. It then shows one
// that is nobody's, made for this start: a device that was paired with a
// server set up anew since, its records gone, sees that another answers. A
// server that showed nothing could not be told from one that is down.
type Certificates struct {
	kept domain.KeyRecords

	mu        sync.Mutex
	own       *tls.Certificate
	ofNobodys *tls.Certificate
}

// NewCertificates reads the key where it is kept.
func NewCertificates(kept domain.KeyRecords) *Certificates {
	return &Certificates{kept: kept}
}

// Certificate is the server's, or nobody's while it has no key.
func (c *Certificates) Certificate() (*tls.Certificate, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.own != nil {
		return c.own, nil
	}
	private, has := c.kept.ServerKey()
	if !has {
		if c.ofNobodys == nil {
			key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
			if err != nil {
				return nil, err
			}
			if c.ofNobodys, err = certificate(key); err != nil {
				return nil, err
			}
		}
		return c.ofNobodys, nil
	}
	parsed, err := x509.ParsePKCS8PrivateKey(private)
	if err != nil {
		return nil, ErrNotAKey
	}
	key, is := parsed.(*ecdsa.PrivateKey)
	if !is {
		return nil, ErrNotAKey
	}
	c.own, err = certificate(key)
	return c.own, err
}

// certificate is one that a key signs for itself.
func certificate(key *ecdsa.PrivateKey) (*tls.Certificate, error) {
	template := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "Ecran"},
		// No device reads the days: a clock that is wrong, on either side,
		// ends nothing. The last is the one that means none (RFC 5280,
		// 4.1.2.5).
		NotBefore:             time.Date(2020, 1, 1, 0, 0, 0, 0, time.UTC),
		NotAfter:              time.Date(9999, 12, 31, 23, 59, 59, 0, time.UTC),
		KeyUsage:              x509.KeyUsageDigitalSignature,
		ExtKeyUsage:           []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
		BasicConstraintsValid: true,
		// A name that can be nobody's (RFC 2606): some clients take no
		// certificate without one.
		DNSNames: []string{"ecran.invalid"},
	}
	der, err := x509.CreateCertificate(rand.Reader, template, template, &key.PublicKey, key)
	if err != nil {
		return nil, err
	}
	return &tls.Certificate{Certificate: [][]byte{der}, PrivateKey: key}, nil
}
