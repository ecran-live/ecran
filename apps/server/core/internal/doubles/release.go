package doubles

import (
	"bytes"
	"crypto/ed25519"
	"crypto/sha256"
	"crypto/sha512"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"fmt"
	"io"
	"slices"
	"strings"
	"sync"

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
// Its lowest safe version is one below every version a test has.
func ReleaseList(version string) []byte {
	return ReleaseListSafe(version, "0.0.1")
}

// ReleaseListSafe is the same list, saying this lowest safe version.
func ReleaseListSafe(version, safe string) []byte {
	return fmt.Appendf(nil, "ecran-release 1\nversion %s\nday 2026-01-31\nsafe %s\n%s  28286447  ecran-server-%s-linux-amd64\n", version, safe, strings.Repeat("ab", 32), version)
}

// Newest is what the update feed gives: a list of a version, and its
// signature's lines after it.
func (s *Signer) Newest(namespace, version string) []byte {
	return s.NewestSafe(namespace, version, "0.0.1")
}

// NewestSafe is the same, of a list that says this lowest safe version.
func (s *Signer) NewestSafe(namespace, version, safe string) []byte {
	list := ReleaseListSafe(version, safe)
	return append(list, s.Sign(namespace, list)...)
}

// ASetup is the bytes of a made-up setup of a version for Windows, a
// processor: what a release's list names and the update feed has.
func ASetup(version, processor string) []byte {
	return []byte("the setup of " + version + " for " + processor + "\n")
}

// SetupName is the name a release gives its setup for Windows.
func SetupName(version, processor string) string {
	return "ecran-server-" + version + "-windows-" + processor + "-setup.exe"
}

// AnImage is the made-up bytes of a release's image for a Mac, which is one
// for both of a Mac's processors.
func AnImage(version string) []byte {
	return []byte("the image of " + version + " for a Mac\n")
}

// ImageName is the name a release gives its image for a Mac.
func ImageName(version string) string {
	return "ecran-server-" + version + "-macos.dmg"
}

// ReleaseListWithSetups is the list of a release that has the files a
// server fetches beside its made-up file: the two setups for Windows, each
// with the size and the hash of ASetup's bytes, and the image for a Mac,
// with those of AnImage's.
func ReleaseListWithSetups(version, safe string) []byte {
	list := fmt.Appendf(nil, "ecran-release 1\nversion %s\nday 2026-01-31\nsafe %s\n%s  28286447  ecran-server-%s-linux-amd64\n", version, safe, strings.Repeat("ab", 32), version)
	// A list's files are in the order of their names: a Mac's before
	// Windows'.
	image := AnImage(version)
	list = fmt.Appendf(list, "%x  %d  %s\n", sha256.Sum256(image), len(image), ImageName(version))
	for _, processor := range []string{"amd64", "arm64"} {
		setup := ASetup(version, processor)
		list = fmt.Appendf(list, "%x  %d  %s\n", sha256.Sum256(setup), len(setup), SetupName(version, processor))
	}
	return list
}

// NewestWithSetups is what the update feed gives of such a release: the
// list, and its signature's lines after it.
func (s *Signer) NewestWithSetups(namespace, version, safe string) []byte {
	list := ReleaseListWithSetups(version, safe)
	return append(list, s.Sign(namespace, list)...)
}

// UpdateFiles is the folder of a newer version's file, in memory.
type UpdateFiles struct {
	mu     sync.Mutex
	coming []byte
	files  map[string][]byte
	// Full is what writing comes to, where the disk takes nothing.
	Full error
}

// Write has fill write what comes, and says its size and hash.
func (u *UpdateFiles) Write(fill func(io.Writer) error) (int64, string, error) {
	var written bytes.Buffer
	var into io.Writer = &written
	if u.Full != nil {
		into = fullDisk{u.Full}
	}
	if err := fill(into); err != nil {
		return 0, "", err
	}
	u.mu.Lock()
	defer u.mu.Unlock()
	u.coming = written.Bytes()
	return int64(written.Len()), fmt.Sprintf("%x", sha256.Sum256(written.Bytes())), nil
}

type fullDisk struct{ err error }

func (f fullDisk) Write([]byte) (int, error) { return 0, f.err }

// Keep gives what came its name, and takes every other file away.
func (u *UpdateFiles) Keep(name string) error {
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.coming == nil {
		return errors.New("nothing came")
	}
	u.files, u.coming = map[string][]byte{name: u.coming}, nil
	return nil
}

// Kept is the size and the hash of the file under a name, as it stands.
func (u *UpdateFiles) Kept(name string) (int64, string, bool) {
	u.mu.Lock()
	defer u.mu.Unlock()
	file, there := u.files[name]
	if !there {
		return 0, "", false
	}
	return int64(len(file)), fmt.Sprintf("%x", sha256.Sum256(file)), true
}

// Empty takes everything away.
func (u *UpdateFiles) Empty() error {
	u.mu.Lock()
	defer u.mu.Unlock()
	u.files, u.coming = nil, nil
	return nil
}

// Put puts a file into the folder as a test has it there: a file from
// before a start, or one that somebody changed.
func (u *UpdateFiles) Put(name string, file []byte) {
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.files == nil {
		u.files = map[string][]byte{}
	}
	u.files[name] = file
}

// Names are the names of the files in the folder, in order.
func (u *UpdateFiles) Names() []string {
	u.mu.Lock()
	defer u.mu.Unlock()
	names := make([]string, 0, len(u.files))
	for name := range u.files {
		names = append(names, name)
	}
	slices.Sort(names)
	return names
}
