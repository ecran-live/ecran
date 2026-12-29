package fetch

import (
	"bytes"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"crypto/x509/pkix"
	"errors"
	"math/big"
	"testing"
	"time"

	"golang.org/x/crypto/x509roots/fallback/bundle"
)

// A system that trusts no authority: the tests run as one (TestMain). A
// fetcher that is made there has the build's own list to hold a host to, the
// authority most of the web's certificates lead to among them.
func TestWhereTheSystemHasNoAuthoritiesTheBuildsOwnAreUsed(t *testing.T) {
	New(DefaultTimes)
	used, err := x509.SystemCertPool()
	if err != nil {
		t.Fatal(err)
	}
	// The list is no system's own, so every subject of it is given.
	subjects := used.Subjects()
	if len(subjects) < 100 {
		t.Fatalf("a fetcher was made, and Go was told of %d authorities to use where the system has none: the build's own list holds over a hundred", len(subjects))
	}
	found := false
	for _, subject := range subjects {
		found = found || bytes.Contains(subject, []byte("ISRG Root X1"))
	}
	if !found {
		t.Fatal("ISRG Root X1 is not among the authorities of the build's own list")
	}
}

// Every authority of the list is one Go can read: none is passed over.
func TestEveryAuthorityOfTheBuildsListIsRead(t *testing.T) {
	listed := 0
	for range bundle.Roots() {
		listed++
	}
	if _, held := builtIn(); held != listed || listed < 100 {
		t.Fatalf("the list names %d authorities and %d were read", listed, held)
	}
}

// An authority of the list may be trusted only for what it vouched for up to
// a day. It is put among the trusted with that bound: a certificate it made
// after the day is held by nobody, and one it made before is held.
func TestAnAuthoritysLastDayGoesWithIt(t *testing.T) {
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	now := time.Now()
	authority := &x509.Certificate{
		SerialNumber: big.NewInt(1), Subject: pkix.Name{CommonName: "an authority of the test's own"},
		NotBefore: now.Add(-48 * time.Hour), NotAfter: now.Add(48 * time.Hour),
		IsCA: true, BasicConstraintsValid: true, KeyUsage: x509.KeyUsageCertSign,
	}
	raw, err := x509.CreateCertificate(rand.Reader, authority, authority, &key.PublicKey, key)
	if err != nil {
		t.Fatal(err)
	}
	made := func(serial int64, since time.Time) *x509.Certificate {
		t.Helper()
		leaf := &x509.Certificate{
			SerialNumber: big.NewInt(serial), Subject: pkix.Name{CommonName: "example.com"}, DNSNames: []string{"example.com"},
			NotBefore: since, NotAfter: now.Add(time.Hour), ExtKeyUsage: []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
		}
		der, err := x509.CreateCertificate(rand.Reader, leaf, authority, &key.PublicKey, key)
		if err != nil {
			t.Fatal(err)
		}
		parsed, err := x509.ParseCertificate(der)
		if err != nil {
			t.Fatal(err)
		}
		return parsed
	}
	lastDay := now.Add(-12 * time.Hour)
	late := errors.New("made after the authority's last day")
	pool := x509.NewCertPool()
	if !trusted(pool, bundle.Root{Certificate: raw, Constraint: func(chain []*x509.Certificate) error {
		for _, c := range chain {
			if c.NotBefore.After(lastDay) {
				return late
			}
		}
		return nil
	}}) {
		t.Fatal("the authority was not read")
	}
	held := func(c *x509.Certificate) error {
		_, err := c.Verify(x509.VerifyOptions{Roots: pool, DNSName: "example.com"})
		return err
	}
	if err := held(made(2, now.Add(-24*time.Hour))); err != nil {
		t.Fatalf("a certificate made before the authority's last day is refused: %v", err)
	}
	if err := held(made(3, now.Add(-time.Hour))); err == nil {
		t.Fatal("a certificate made after the authority's last day is held: the day did not go with the authority")
	}
	if trusted(x509.NewCertPool(), bundle.Root{Certificate: []byte("no certificate")}) {
		t.Fatal("what is no certificate was put among the trusted")
	}
}
