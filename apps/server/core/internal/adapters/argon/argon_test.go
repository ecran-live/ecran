package argon_test

import (
	"encoding/base64"
	"errors"
	"strings"
	"testing"

	"golang.org/x/crypto/argon2"

	"ecran.live/server/internal/adapters/argon"
)

func TestHashAndVerify(t *testing.T) {
	h := argon.New()
	kept, err := h.Hash("a long enough password")
	if err != nil {
		t.Fatal(err)
	}
	// OWASP's parameters for Argon2id, carried by the hash itself.
	if !strings.HasPrefix(kept, "$argon2id$v=19$m=19456,t=2,p=1$") {
		t.Fatalf("the hash does not say its parameters: %s", kept)
	}
	if strings.Contains(kept, "password") {
		t.Fatal("the password is in the hash")
	}
	if right, err := h.Verify("a long enough password", kept); err != nil || !right {
		t.Fatalf("the right password: %v %v", right, err)
	}
	if right, err := h.Verify("a long enough passwore", kept); err != nil || right {
		t.Fatalf("a wrong password: %v %v", right, err)
	}
	again, _ := h.Hash("a long enough password")
	if again == kept {
		t.Fatal("two hashes of one password are the same: no salt")
	}
}

// A hash made with other parameters still verifies, by the parameters it
// carries: they can be raised and the hashes kept before still work.
func TestVerifyReadsTheHashsOwnParameters(t *testing.T) {
	salt := []byte("a salt of 16 by.")
	key := argon2.IDKey([]byte("x"), salt, 1, 64, 1, 24)
	lighter := "$argon2id$v=19$m=64,t=1,p=1$" + base64.RawStdEncoding.EncodeToString(salt) + "$" + base64.RawStdEncoding.EncodeToString(key)
	h := argon.New()
	if right, err := h.Verify("x", lighter); err != nil || !right {
		t.Fatalf("a hash with other parameters: %v %v", right, err)
	}
	// And a hash whose parameters were changed is no longer the password's.
	kept, _ := h.Hash("x")
	changed := strings.Replace(kept, "m=19456,t=2", "m=64,t=1", 1)
	if right, err := h.Verify("x", changed); err != nil || right {
		t.Fatalf("a hash whose parameters were changed: %v %v", right, err)
	}
}

func TestVerifyRefusesWhatIsNotAHash(t *testing.T) {
	h := argon.New()
	kept, _ := h.Hash("x")
	for _, bad := range []string{
		"",
		"plain",
		"$argon2i$v=19$m=19456,t=2,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=16$m=19456,t=2,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=0,t=2,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=19456,t=0,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=19456,t=2,p=0$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		// More memory than a record may ask for: refused before any is given.
		"$argon2id$v=19$m=4294967295,t=2,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=19456,t=4000000,p=1$c29tZXNhbHQ$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=19456,t=2,p=1$!!!$c29tZWhhc2hzb21laGFzaA",
		"$argon2id$v=19$m=19456,t=2,p=1$c29tZXNhbHQ$",
		kept + "$more",
	} {
		if _, err := h.Verify("x", bad); !errors.Is(err, argon.ErrMalformed) {
			t.Errorf("%q: %v", bad, err)
		}
	}
}
