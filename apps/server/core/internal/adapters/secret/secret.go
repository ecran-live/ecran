// Package secret is what the server does with a secret of its own: it seals
// a version's reference, so that a device hands back only what it was
// handed, and makes a device's mark for each plugin, so that two plugins
// cannot match what each was told.
//
// The secret is 32 random bytes, made when the first plugin is turned on and
// kept in the records. Each use has a key of its own, drawn from it by HKDF.
package secret

import (
	"crypto/hkdf"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	json "encoding/json/v2"
	"errors"
	"sync"
	"time"

	"golang.org/x/crypto/chacha20poly1305"

	"ecran.live/server/internal/domain"
)

const (
	secretBytes = 32
	// The labels each key is drawn under. A label names its use and its
	// shape's version: a reference of another shape is opened by no key.
	sealLabel = "ecran references 1"
	markLabel = "ecran marks 1"
	// markBytes is how much of a mark's HMAC a plugin is told: 128 bits.
	markBytes = 16
)

// ErrNoSecret: no plugin was turned on, and the server has made no secret.
var ErrNoSecret = errors.New("the server has no secret yet")

// Secrets hold the server's secret and the keys drawn from it.
type Secrets struct {
	records domain.SecretRecords
	random  domain.Random
	clock   domain.Clock

	mu    sync.Mutex
	drawn cipherKeys
}

type cipherKeys struct {
	ready bool
	seal  []byte
	mark  []byte
}

// New is the secrets over the records.
func New(records domain.SecretRecords, random domain.Random, clock domain.Clock) *Secrets {
	return &Secrets{records: records, random: random, clock: clock}
}

// Ready makes the secret, where there is none yet.
func (s *Secrets) Ready() error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if _, has := s.records.Secret(); has {
		return nil
	}
	made, err := s.random.Bytes(secretBytes)
	if err != nil {
		return err
	}
	err = s.records.KeepSecret(made, s.clock.Now())
	if errors.Is(err, domain.ErrSecretExists) {
		return nil
	}
	return err
}

// keys are the two keys, drawn once from the kept secret. A GET never makes
// the secret: without one, nothing is sealed and no mark is made.
func (s *Secrets) keys() (cipherKeys, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.drawn.ready {
		return s.drawn, nil
	}
	secret, has := s.records.Secret()
	if !has {
		return cipherKeys{}, ErrNoSecret
	}
	seal, err := hkdf.Key(sha256.New, secret, nil, sealLabel, chacha20poly1305.KeySize)
	if err != nil {
		return cipherKeys{}, err
	}
	mark, err := hkdf.Key(sha256.New, secret, nil, markLabel, sha256.Size)
	if err != nil {
		return cipherKeys{}, err
	}
	s.drawn = cipherKeys{ready: true, seal: seal, mark: mark}
	return s.drawn, nil
}

// sealed is a reference as it is sealed: short names, since a device sends
// it back whole.
type sealed struct {
	Plugin  string `json:"p"`
	Path    string `json:"a"`
	Kind    string `json:"k"`
	IMDb    string `json:"i"`
	Season  int    `json:"s,omitzero"`
	Episode int    `json:"e,omitzero"`
	Device  string `json:"d"`
	Ends    int64  `json:"x"`
}

// Seal is a reference sealed: XChaCha20-Poly1305 under the references' key,
// with a random nonce of 24 bytes before it.
func (s *Secrets) Seal(ref domain.Reference) ([]byte, error) {
	keys, err := s.keys()
	if err != nil {
		return nil, err
	}
	plain, err := json.Marshal(sealed{
		Plugin: ref.Plugin, Path: ref.Path, Kind: string(ref.Asked.Kind), IMDb: ref.Asked.IMDb,
		Season: ref.Asked.Season, Episode: ref.Asked.Episode, Device: ref.Device, Ends: ref.Ends.Unix(),
	})
	if err != nil {
		return nil, err
	}
	aead, err := chacha20poly1305.NewX(keys.seal)
	if err != nil {
		return nil, err
	}
	nonce, err := s.random.Bytes(aead.NonceSize())
	if err != nil {
		return nil, err
	}
	return aead.Seal(nonce, nonce, plain, []byte(sealLabel)), nil
}

// Open is a reference this server sealed, or ErrNotAReference: one that was
// changed, made up, or sealed by another server.
func (s *Secrets) Open(given []byte) (domain.Reference, error) {
	keys, err := s.keys()
	if err != nil {
		return domain.Reference{}, domain.ErrNotAReference
	}
	aead, err := chacha20poly1305.NewX(keys.seal)
	if err != nil {
		return domain.Reference{}, err
	}
	if len(given) < aead.NonceSize()+aead.Overhead() {
		return domain.Reference{}, domain.ErrNotAReference
	}
	plain, err := aead.Open(nil, given[:aead.NonceSize()], given[aead.NonceSize():], []byte(sealLabel))
	if err != nil {
		return domain.Reference{}, domain.ErrNotAReference
	}
	var read sealed
	if err := json.Unmarshal(plain, &read, json.RejectUnknownMembers(true)); err != nil {
		return domain.Reference{}, domain.ErrNotAReference
	}
	season, episode := &read.Season, &read.Episode
	if read.Kind == string(domain.Movie) {
		season, episode = nil, nil
	}
	asked, err := domain.ReadAsked(read.Kind, read.IMDb, season, episode)
	if err != nil {
		return domain.Reference{}, domain.ErrNotAReference
	}
	return domain.Reference{Plugin: read.Plugin, Path: read.Path, Asked: asked, Device: read.Device, Ends: time.Unix(read.Ends, 0).UTC()}, nil
}

// Mark is a device's mark for one plugin: an HMAC of the two names under the
// marks' key. The same for the same two, every time; another for another
// plugin; and nothing in it gives the device's id back.
func (s *Secrets) Mark(plugin, device string) (string, error) {
	keys, err := s.keys()
	if err != nil {
		return "", err
	}
	mac := hmac.New(sha256.New, keys.mark)
	mac.Write([]byte(plugin))
	mac.Write([]byte{0})
	mac.Write([]byte(device))
	return base64.RawURLEncoding.EncodeToString(mac.Sum(nil)[:markBytes]), nil
}
