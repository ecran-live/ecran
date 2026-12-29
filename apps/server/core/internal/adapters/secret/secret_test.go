package secret_test

import (
	"bytes"
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

func ready(t *testing.T) (*secret.Secrets, *doubles.Records) {
	t.Helper()
	records := &doubles.Records{}
	secrets := secret.New(records, system.Random{}, doubles.NewClock())
	if err := secrets.Ready(); err != nil {
		t.Fatal(err)
	}
	return secrets, records
}

func reference(t *testing.T, kind string, season, episode *int) domain.Reference {
	t.Helper()
	asked, err := domain.ReadAsked(kind, "tt0108778", season, episode)
	if err != nil {
		t.Fatal(err)
	}
	return domain.Reference{Plugin: "media", Path: "/play/tt0108778/s10e1?part=1", Asked: asked, Device: "a-device-id", Ends: time.Date(2030, 1, 2, 12, 0, 0, 0, time.UTC)}
}

func number(n int) *int { return &n }

func TestAReferenceOpensAsItWasSealed(t *testing.T) {
	secrets, _ := ready(t)
	for _, ref := range []domain.Reference{reference(t, "movie", nil, nil), reference(t, "series", number(0), number(2)), reference(t, "series", number(10), number(1))} {
		sealed, err := secrets.Seal(ref)
		if err != nil {
			t.Fatal(err)
		}
		opened, err := secrets.Open(sealed)
		if err != nil || opened != ref {
			t.Fatalf("%+v\nopened as %+v, %v", ref, opened, err)
		}
	}
}

// A device can hand back only what it was handed: a reference changed by a
// byte, cut, made up, or sealed by another server opens to nothing.
func TestAReferenceThatWasNotSealedHereIsNone(t *testing.T) {
	secrets, _ := ready(t)
	other, _ := ready(t)
	ref := reference(t, "movie", nil, nil)
	sealed, _ := secrets.Seal(ref)
	elsewhere, _ := other.Seal(ref)
	for name, given := range map[string][]byte{
		"nothing":              nil,
		"a byte changed":       append(bytes.Clone(sealed[:len(sealed)-1]), sealed[len(sealed)-1]^1),
		"a byte of its nonce":  append([]byte{sealed[0] ^ 1}, sealed[1:]...),
		"cut short":            sealed[:len(sealed)-1],
		"its nonce alone":      sealed[:24],
		"made up":              bytes.Repeat([]byte{7}, len(sealed)),
		"another server's own": elsewhere,
	} {
		if _, err := secrets.Open(given); !errors.Is(err, domain.ErrNotAReference) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

// Two seals of one reference differ: each has a nonce of its own.
func TestEveryReferenceHasANonceOfItsOwn(t *testing.T) {
	secrets, _ := ready(t)
	ref := reference(t, "movie", nil, nil)
	one, _ := secrets.Seal(ref)
	two, _ := secrets.Seal(ref)
	if bytes.Equal(one[:24], two[:24]) || bytes.Equal(one, two) {
		t.Fatal("two seals share a nonce")
	}
}

// T8: a device's mark is the same to one plugin every time, another to
// another plugin, and gives nothing of the device's id back.
func TestADevicesMarkIsMadeForEachPlugin(t *testing.T) {
	secrets, _ := ready(t)
	device := "a5Gq0YbQyIuPdyGTm4UOkg"
	one, _ := secrets.Mark("media", device)
	again, _ := secrets.Mark("media", device)
	other, _ := secrets.Mark("lists", device)
	another, _ := secrets.Mark("media", "Zb3ZM4Lb2zt3GJkQdlhXNg")
	if one != again {
		t.Fatal("one device is two marks to one plugin")
	}
	if one == other || one == another {
		t.Fatal("two plugins, or two devices, share a mark")
	}
	if len(one) != 22 || strings.Contains(one, device) || strings.Contains(device, one) {
		t.Fatalf("the mark %q", one)
	}
	// The name and the device are kept apart in what is hashed.
	joined, _ := secrets.Mark("media"+"a", "b")
	split, _ := secrets.Mark("media", "ab")
	if joined == split {
		t.Fatal("a name and a device run together")
	}
	elsewhere, _ := ready(t)
	if theirs, _ := elsewhere.Mark("media", device); theirs == one {
		t.Fatal("two servers make one mark")
	}
}

// The secret is made by Ready alone, which an act behind the owner's door
// calls: nothing sealed and no mark made makes it, so a GET never writes it.
func TestTheSecretIsMadeOnlyWhenAPluginIsTurnedOn(t *testing.T) {
	records := &doubles.Records{}
	secrets := secret.New(records, system.Random{}, doubles.NewClock())
	if _, err := secrets.Mark("media", "device"); !errors.Is(err, secret.ErrNoSecret) {
		t.Fatalf("a mark without a secret: %v", err)
	}
	if _, err := secrets.Seal(reference(t, "movie", nil, nil)); !errors.Is(err, secret.ErrNoSecret) {
		t.Fatalf("a seal without a secret: %v", err)
	}
	if _, has := records.Secret(); has {
		t.Fatal("a secret was made")
	}
	if err := secrets.Ready(); err != nil {
		t.Fatal(err)
	}
	first, has := records.Secret()
	if !has || len(first) != 32 {
		t.Fatalf("the secret: %d bytes", len(first))
	}
	if err := secrets.Ready(); err != nil {
		t.Fatal(err)
	}
	if again, _ := records.Secret(); !bytes.Equal(again, first) {
		t.Fatal("the secret was made again")
	}
}
