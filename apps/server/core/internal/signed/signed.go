// Package signed holds a text to a signature of OpenSSH's own making: the
// proof that a release's list is the project's.
//
// The list is signed with `ssh-keygen -Y sign`, by a key that is in no
// repository and at no host of code, and anybody holds it with `ssh-keygen -Y
// verify`. The server holds it here, with the standard library alone, as
// OpenSSH's PROTOCOL.sshsig writes a signature: between two lines, base64 of
// "SSHSIG", a version, the signer's public key, a namespace, a reserved
// string, the name of a hash and the signature. What is signed is not the
// text itself but "SSHSIG", the namespace, the reserved string, the hash's
// name and the text's hash.
//
// Only Ed25519 is read, only a signature by one of the keys handed in, and
// only one made for the namespace asked for: a signature the same key made
// for something else proves nothing here. It is pure: no disk, no network.
package signed

import (
	"bytes"
	"crypto/ed25519"
	"crypto/sha256"
	"crypto/sha512"
	_ "embed"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"strings"
)

// ErrNotSigned is every way a text is not held: no signature that can be
// read, one by another key, one for another namespace, one that does not
// hold. Which of them it was is told to nobody: whoever sent the text learns
// nothing from being refused.
var ErrNotSigned = errors.New("not signed by a key that is trusted")

const (
	begin = "-----BEGIN SSH SIGNATURE-----"
	end   = "-----END SSH SIGNATURE-----"
	magic = "SSHSIG"
	kind  = "ssh-ed25519"
	// armoredMost is the most a signature's lines are read: one of Ed25519
	// is some 300 bytes.
	armoredMost = 2 << 10
)

// A Key is a public key a text may be signed by.
type Key struct{ public ed25519.PublicKey }

// keys is the file of the project's keys: a line a key, as OpenSSH's file of
// allowed signers has them, so that `ssh-keygen -Y verify` reads the same
// file. The key in use and the spare.
//
//go:embed keys
var keys string

// Keys are the project's own keys, which a build carries: the keys a
// release's list is held to. A build that carries none trusts no list.
func Keys() []Key {
	read, err := ReadKeys(keys)
	if err != nil {
		panic("the file of the project's keys is not read: " + err.Error())
	}
	return read
}

// ReadKeys reads keys from the lines of a file of allowed signers: who,
// "ssh-ed25519", the key in base64, and anything after. A line that is empty
// or begins with "#" says nothing. A line that is none of these is an error:
// a key that is passed over would be a key that is not trusted, without a
// word.
func ReadKeys(lines string) ([]Key, error) {
	var read []Key
	for _, line := range strings.Split(lines, "\n") {
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		fields := strings.Fields(line)
		if len(fields) < 3 || fields[1] != kind {
			return nil, errors.New("a line that is no Ed25519 key of an allowed signer")
		}
		blob, err := base64.StdEncoding.DecodeString(fields[2])
		if err != nil {
			return nil, errors.New("a key that is not base64")
		}
		public, ok := keyOf(blob)
		if !ok {
			return nil, errors.New("a key that is no Ed25519 key")
		}
		read = append(read, Key{public})
	}
	return read, nil
}

// By holds a text to its signature: made by one of the keys, for the
// namespace, over the text as it stands, byte for byte. It answers
// ErrNotSigned for everything else.
func By(trusted []Key, namespace string, text, armored []byte) error {
	if len(armored) > armoredMost {
		return ErrNotSigned
	}
	lines := strings.TrimSpace(strings.ReplaceAll(string(armored), "\r\n", "\n"))
	if !strings.HasPrefix(lines, begin+"\n") || !strings.HasSuffix(lines, "\n"+end) {
		return ErrNotSigned
	}
	blob, err := base64.StdEncoding.DecodeString(strings.ReplaceAll(lines[len(begin):len(lines)-len(end)], "\n", ""))
	if err != nil {
		return ErrNotSigned
	}
	if !bytes.HasPrefix(blob, []byte(magic)) || len(blob) < len(magic)+4 || binary.BigEndian.Uint32(blob[len(magic):]) != 1 {
		return ErrNotSigned
	}
	rest := blob[len(magic)+4:]
	var signer, space, reserved, hash, signature []byte
	for _, into := range []*[]byte{&signer, &space, &reserved, &hash, &signature} {
		var ok bool
		if *into, rest, ok = take(rest); !ok {
			return ErrNotSigned
		}
	}
	if len(rest) != 0 {
		return ErrNotSigned
	}
	theirs, ok := keyOf(signer)
	if !ok {
		return ErrNotSigned
	}
	known := false
	for _, key := range trusted {
		known = known || key.public.Equal(theirs)
	}
	if !known {
		return ErrNotSigned
	}
	var digest []byte
	switch string(hash) {
	case "sha512":
		sum := sha512.Sum512(text)
		digest = sum[:]
	case "sha256":
		sum := sha256.Sum256(text)
		digest = sum[:]
	default:
		return ErrNotSigned
	}
	name, after, ok := take(signature)
	if !ok || string(name) != kind {
		return ErrNotSigned
	}
	raw, after, ok := take(after)
	if !ok || len(raw) != ed25519.SignatureSize || len(after) != 0 {
		return ErrNotSigned
	}
	// Held over the namespace that was asked for, whatever the lines say
	// theirs is: the namespace is what a signature was made for, and a
	// signature the same key made of the same bytes for another use does
	// not hold here.
	_ = space
	if !ed25519.Verify(theirs, Signed(namespace, string(reserved), string(hash), digest), raw) {
		return ErrNotSigned
	}
	return nil
}

// Signed is what a signature is made over: not the text, but these.
func Signed(namespace, reserved, hash string, digest []byte) []byte {
	signed := []byte(magic)
	for _, one := range [][]byte{[]byte(namespace), []byte(reserved), []byte(hash), digest} {
		signed = put(signed, one)
	}
	return signed
}

// take reads one string as SSH writes it: four bytes of its length, then
// its bytes.
func take(from []byte) (one, rest []byte, ok bool) {
	if len(from) < 4 {
		return nil, nil, false
	}
	n := binary.BigEndian.Uint32(from)
	if uint64(n) > uint64(len(from)-4) {
		return nil, nil, false
	}
	return from[4 : 4+n], from[4+n:], true
}

func put(to, one []byte) []byte {
	return append(binary.BigEndian.AppendUint32(to, uint32(len(one))), one...)
}

// keyOf reads a public key as SSH writes it: its kind, then its 32 bytes.
func keyOf(blob []byte) (ed25519.PublicKey, bool) {
	name, rest, ok := take(blob)
	if !ok || string(name) != kind {
		return nil, false
	}
	point, rest, ok := take(rest)
	if !ok || len(point) != ed25519.PublicKeySize || len(rest) != 0 {
		return nil, false
	}
	return ed25519.PublicKey(point), true
}
