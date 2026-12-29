package doubles

import (
	"crypto/ed25519"
	"crypto/sha512"
	"encoding/base64"
	"encoding/binary"
	"fmt"
	"strings"

	"ecran.live/server/internal/signed"
)

// Signer signs a release's list as the project's key does, with a key of a
// test's own: the lines OpenSSH's tool would write.
type Signer struct{ private ed25519.PrivateKey }

// NewSigner is a signer with a key made now.
func NewSigner() *Signer {
	_, private, err := ed25519.GenerateKey(nil)
	if err != nil {
		panic(err)
	}
	return &Signer{private}
}

func sshString(to, one []byte) []byte {
	return append(binary.BigEndian.AppendUint32(to, uint32(len(one))), one...)
}

func (s *Signer) public() []byte {
	return sshString(sshString(nil, []byte("ssh-ed25519")), s.private.Public().(ed25519.PublicKey))
}

// Keys is the signer's key as a server is built with one.
func (s *Signer) Keys() []signed.Key {
	keys, err := signed.ReadKeys("tests@example.com ssh-ed25519 " + base64.StdEncoding.EncodeToString(s.public()))
	if err != nil {
		panic(err)
	}
	return keys
}

// Sign is the lines of a signature of the text, made for a namespace.
func (s *Signer) Sign(namespace string, text []byte) []byte {
	digest := sha512.Sum512(text)
	raw := ed25519.Sign(s.private, signed.Signed(namespace, "", "sha512", digest[:]))
	blob := binary.BigEndian.AppendUint32([]byte("SSHSIG"), 1)
	blob = sshString(blob, s.public())
	blob = sshString(blob, []byte(namespace))
	blob = sshString(blob, nil)
	blob = sshString(blob, []byte("sha512"))
	blob = sshString(blob, sshString(sshString(nil, []byte("ssh-ed25519")), raw))
	encoded := base64.StdEncoding.EncodeToString(blob)
	var lines strings.Builder
	lines.WriteString("-----BEGIN SSH SIGNATURE-----\n")
	for len(encoded) > 70 {
		lines.WriteString(encoded[:70] + "\n")
		encoded = encoded[70:]
	}
	lines.WriteString(encoded + "\n-----END SSH SIGNATURE-----\n")
	return []byte(lines.String())
}

// ReleaseList is the list of a release of a version, with one made-up file.
func ReleaseList(version string) []byte {
	return fmt.Appendf(nil, "ecran-release 1\nversion %s\nday 2026-01-31\n%s  28286447  ecran-server-%s-linux-amd64\n", version, strings.Repeat("ab", 32), version)
}

// Newest is what the project's site gives: a list of a version, and its
// signature's lines after it.
func (s *Signer) Newest(namespace, version string) []byte {
	list := ReleaseList(version)
	return append(list, s.Sign(namespace, list)...)
}
