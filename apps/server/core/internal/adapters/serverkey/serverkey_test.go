package serverkey_test

import (
	"bytes"
	"crypto/ecdsa"
	"crypto/ed25519"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/x509"
	"testing"

	"ecran.live/server/internal/adapters/serverkey"
)

func TestAKeyIsMadeAndItsPublicHalfRead(t *testing.T) {
	maker := serverkey.Maker{}
	private, err := maker.Make()
	if err != nil {
		t.Fatal(err)
	}
	public, err := maker.Public(private)
	if err != nil {
		t.Fatal(err)
	}
	if again, _ := maker.Public(private); !bytes.Equal(public, again) {
		t.Fatal("the public half read twice is not the same")
	}
	parsed, err := x509.ParsePKIXPublicKey(public)
	if err != nil {
		t.Fatal(err)
	}
	key, is := parsed.(*ecdsa.PublicKey)
	if !is || key.Curve != elliptic.P256() {
		t.Fatalf("the public half is a %T", parsed)
	}
	// The two halves are one key: what the private one signs, the public
	// one verifies.
	whole, _ := x509.ParsePKCS8PrivateKey(private)
	digest := sha256.Sum256([]byte("a server"))
	signature, err := ecdsa.SignASN1(rand.Reader, whole.(*ecdsa.PrivateKey), digest[:])
	if err != nil || !ecdsa.VerifyASN1(key, digest[:], signature) {
		t.Fatalf("the halves are not one key: %v", err)
	}
	if bytes.Contains(public, private) {
		t.Fatal("the public half holds the private one")
	}
	other, _ := maker.Make()
	if bytes.Equal(private, other) {
		t.Fatal("two keys made are one")
	}
}

func TestWhatIsNotAKeyOfTheServers(t *testing.T) {
	_, another, _ := ed25519.GenerateKey(rand.Reader)
	ofAnotherKind, _ := x509.MarshalPKCS8PrivateKey(another)
	for name, private := range map[string][]byte{"nothing": nil, "not a key": []byte("not a key"), "a key of another kind": ofAnotherKind} {
		if _, err := (serverkey.Maker{}).Public(private); err != serverkey.ErrNotAKey {
			t.Errorf("%s: %v", name, err)
		}
	}
}
