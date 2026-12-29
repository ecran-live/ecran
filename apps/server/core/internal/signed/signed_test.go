package signed

import (
	"bytes"
	"crypto/ed25519"
	"crypto/sha256"
	"crypto/sha512"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"strings"
	"testing"
)

// A list signed by OpenSSH's own tool (`ssh-keygen -Y sign -n ecran-release`,
// OpenSSH 10.5), with a key made for this test and kept nowhere: what the
// package reads is what the tool writes.
const (
	toolsKey  = "tests@example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPq91vB3so8tz3GXUFKux5MqaLzBNbi3cLa5OwGi9i7x a key made for a test"
	toolsText = "ecran-release 1\nversion 0.1.0\nday 2026-01-01\n"
	toolsSig  = `-----BEGIN SSH SIGNATURE-----
U1NIU0lHAAAAAQAAADMAAAALc3NoLWVkMjU1MTkAAAAg+r3W8Heyjy3PcZdQUq7HkypovM
E1uLdwtrk7AaL2LvEAAAANZWNyYW4tcmVsZWFzZQAAAAAAAAAGc2hhNTEyAAAAUwAAAAtz
c2gtZWQyNTUxOQAAAEAgw9hRE0AbUJ+MoNENHCcc1KnXyCamjaVbyHRY+nbucqLk7IlS8T
zNrDgyjpvFl9HJkRjv7vsSiQ4TJxkzUxsA
-----END SSH SIGNATURE-----
`
)

func toolsKeys(t *testing.T) []Key {
	t.Helper()
	keys, err := ReadKeys(toolsKey)
	if err != nil || len(keys) != 1 {
		t.Fatalf("%v, %d keys", err, len(keys))
	}
	return keys
}

func TestOpenSSHsOwnSignatureIsHeld(t *testing.T) {
	if err := By(toolsKeys(t), "ecran-release", []byte(toolsText), []byte(toolsSig)); err != nil {
		t.Fatal(err)
	}
	// As a checkout on Windows ends its lines.
	if err := By(toolsKeys(t), "ecran-release", []byte(toolsText), []byte(strings.ReplaceAll(toolsSig, "\n", "\r\n"))); err != nil {
		t.Fatal(err)
	}
}

func TestATextThatChangedIsNotHeld(t *testing.T) {
	for _, text := range []string{strings.Replace(toolsText, "0.1.0", "0.1.1", 1), toolsText + "\n", toolsText[:len(toolsText)-1], ""} {
		if err := By(toolsKeys(t), "ecran-release", []byte(text), []byte(toolsSig)); !errors.Is(err, ErrNotSigned) {
			t.Errorf("%q: %v", text, err)
		}
	}
}

// A signature the same key made for another use holds nothing here.
func TestASignatureForAnotherUseIsNotHeld(t *testing.T) {
	if err := By(toolsKeys(t), "ecran-plugin", []byte(toolsText), []byte(toolsSig)); !errors.Is(err, ErrNotSigned) {
		t.Fatal(err)
	}
	key, keys := made(t)
	elsewhere := sign(key, "git", "sha512", []byte(toolsText))
	if err := By(keys, "ecran-release", []byte(toolsText), elsewhere); !errors.Is(err, ErrNotSigned) {
		t.Fatal(err)
	}
	// The namespace is inside what is signed, too: one written over in the
	// signature's own lines does not make it hold.
	if err := By(keys, "ecran-release", []byte(toolsText), written(key.Public().(ed25519.PublicKey), "ecran-release", "sha512", rawOf(key, "git", "sha512", []byte(toolsText)))); !errors.Is(err, ErrNotSigned) {
		t.Fatal(err)
	}
}

func TestAnotherKeysSignatureIsNotHeld(t *testing.T) {
	other, _ := made(t)
	good := sign(other, "ecran-release", "sha512", []byte(toolsText))
	if err := By(toolsKeys(t), "ecran-release", []byte(toolsText), good); !errors.Is(err, ErrNotSigned) {
		t.Fatal(err)
	}
	if err := By(nil, "ecran-release", []byte(toolsText), []byte(toolsSig)); !errors.Is(err, ErrNotSigned) {
		t.Fatalf("held to no key at all: %v", err)
	}
	// The trusted key written into another key's signature: the signature
	// is held to the key it names, so it does not hold.
	forged := written(toolsKeys(t)[0].public, "ecran-release", "sha512", rawOf(other, "ecran-release", "sha512", []byte(toolsText)))
	if err := By(toolsKeys(t), "ecran-release", []byte(toolsText), forged); !errors.Is(err, ErrNotSigned) {
		t.Fatal(err)
	}
}

// The spare signs as the key in use does.
func TestEitherOfTheKeysHolds(t *testing.T) {
	spare, spares := made(t)
	both := append(toolsKeys(t), spares...)
	if err := By(both, "ecran-release", []byte(toolsText), []byte(toolsSig)); err != nil {
		t.Fatal(err)
	}
	for _, hash := range []string{"sha512", "sha256"} {
		if err := By(both, "ecran-release", []byte("another list\n"), sign(spare, "ecran-release", hash, []byte("another list\n"))); err != nil {
			t.Fatalf("%s: %v", hash, err)
		}
	}
	if err := By(both, "ecran-release", []byte("another list\n"), sign(spare, "ecran-release", "md5", []byte("another list\n"))); !errors.Is(err, ErrNotSigned) {
		t.Fatalf("a hash that is not taken: %v", err)
	}
}

func TestWhatIsNoSignatureIsNotHeld(t *testing.T) {
	key, keys := made(t)
	text := []byte("a list\n")
	good := sign(key, "ecran-release", "sha512", text)
	if err := By(keys, "ecran-release", text, good); err != nil {
		t.Fatal(err)
	}
	blob := unarmored(t, good)
	turned := bytes.Clone(blob)
	turned[len(turned)-1] ^= 1
	version2 := bytes.Clone(blob)
	version2[len(magic)+3] = 2
	rsa := bytes.Replace(blob, []byte("ssh-ed25519"), []byte("ssh-ed25518"), 1)
	cases := map[string][]byte{
		"nothing":                    nil,
		"no lines about it":          []byte(base64.StdEncoding.EncodeToString(blob)),
		"not base64":                 []byte(begin + "\n!!!!\n" + end + "\n"),
		"one bit turned":             armor(turned),
		"cut short":                  armor(blob[:len(blob)-10]),
		"cut inside a length":        armor(blob[:len(magic)+6]),
		"bytes after it":             armor(append(bytes.Clone(blob), 0)),
		"another version":            armor(version2),
		"another kind of key":        armor(rsa),
		"another word before it":     armor(append([]byte("SSHSIH"), blob[len(magic):]...)),
		"a length past the end":      armor(append(bytes.Clone(blob[:len(magic)+4]), 0xff, 0xff, 0xff, 0xff)),
		"longer than a signature is": append(bytes.Repeat([]byte("\n"), armoredMost), good...),
	}
	for name, armored := range cases {
		if err := By(keys, "ecran-release", text, armored); !errors.Is(err, ErrNotSigned) {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestTheKeysFileIsReadWhole(t *testing.T) {
	keys, err := ReadKeys("# the key in use\n\n" + toolsKey + "\r\n  # the spare\n" + toolsKey + "\n")
	if err != nil || len(keys) != 2 {
		t.Fatalf("%v, %d keys", err, len(keys))
	}
	if keys, err := ReadKeys("# none yet\n"); err != nil || len(keys) != 0 {
		t.Fatalf("%v, %d keys", err, len(keys))
	}
	// A line that is no key is not passed over: the build fails on it.
	for _, lines := range []string{
		"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPq91vB3so8tz3GXUFKux5MqaLzBNbi3cLa5OwGi9i7x",
		"tests@example.com ssh-rsa AAAAC3NzaC1lZDI1NTE5AAAAIPq91vB3so8tz3GXUFKux5MqaLzBNbi3cLa5OwGi9i7x",
		"tests@example.com ssh-ed25519 not-base64",
		"tests@example.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPq91vB3so8tz3GXUFKux5MqaLzBNbi3cLa5OwGi9i4=",
		"tests@example.com ssh-ed25519 " + base64.StdEncoding.EncodeToString([]byte("short")),
	} {
		if _, err := ReadKeys(toolsKey + "\n" + lines); err == nil {
			t.Errorf("read: %q", lines)
		}
	}
}

// The file the build carries is read, whatever it names: a line of it that
// is no key would end the server as it starts.
func TestTheBuildsOwnKeysAreRead(t *testing.T) {
	_ = Keys()
}

// made is a key of the test's own, and it as the one key trusted.
func made(t *testing.T) (ed25519.PrivateKey, []Key) {
	t.Helper()
	public, private, err := ed25519.GenerateKey(nil)
	if err != nil {
		t.Fatal(err)
	}
	return private, []Key{{public}}
}

// rawOf is the 64 bytes of a signature, made as OpenSSH makes them.
func rawOf(key ed25519.PrivateKey, namespace, hash string, text []byte) []byte {
	var digest []byte
	if hash == "sha256" {
		sum := sha256.Sum256(text)
		digest = sum[:]
	} else {
		sum := sha512.Sum512(text)
		digest = sum[:]
	}
	return ed25519.Sign(key, Signed(namespace, "", hash, digest))
}

// written is a signature's lines: the key and the namespace they name, and
// the bytes of a signature.
func written(public ed25519.PublicKey, namespace, hash string, raw []byte) []byte {
	blob := binary.BigEndian.AppendUint32([]byte(magic), 1)
	blob = put(blob, put(put(nil, []byte(kind)), public))
	blob = put(blob, []byte(namespace))
	blob = put(blob, nil)
	blob = put(blob, []byte(hash))
	blob = put(blob, put(put(nil, []byte(kind)), raw))
	return armor(blob)
}

func sign(key ed25519.PrivateKey, namespace, hash string, text []byte) []byte {
	return written(key.Public().(ed25519.PublicKey), namespace, hash, rawOf(key, namespace, hash, text))
}

func armor(blob []byte) []byte {
	encoded := base64.StdEncoding.EncodeToString(blob)
	var lines strings.Builder
	lines.WriteString(begin + "\n")
	for len(encoded) > 70 {
		lines.WriteString(encoded[:70] + "\n")
		encoded = encoded[70:]
	}
	lines.WriteString(encoded + "\n" + end + "\n")
	return []byte(lines.String())
}

func unarmored(t *testing.T, armored []byte) []byte {
	t.Helper()
	lines := strings.TrimSpace(string(armored))
	blob, err := base64.StdEncoding.DecodeString(strings.ReplaceAll(lines[len(begin):len(lines)-len(end)], "\n", ""))
	if err != nil {
		t.Fatal(err)
	}
	return blob
}
