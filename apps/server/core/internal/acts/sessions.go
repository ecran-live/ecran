package acts

import (
	"crypto/sha256"
	"encoding/base64"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// sessionTokenBytes is a sign-in's token before it is written out: 256 bits.
const sessionTokenBytes = 32

// Sessions are the owner's sign-ins. They are kept in memory alone: a server
// that starts again has none, and its owner signs in again.
//
// A token is known here only by its hash.
type Sessions struct {
	random domain.Random

	mu  sync.Mutex
	all map[[sha256.Size]byte]domain.Session
}

// NewSessions is an empty set of sign-ins.
func NewSessions(random domain.Random) *Sessions {
	return &Sessions{random: random, all: map[[sha256.Size]byte]domain.Session{}}
}

// Open makes a sign-in in which the password was just given, and hands out
// its token.
func (s *Sessions) Open(now time.Time) (string, error) {
	raw, err := s.random.Bytes(sessionTokenBytes)
	if err != nil {
		return "", err
	}
	token := base64.RawURLEncoding.EncodeToString(raw)
	s.mu.Lock()
	defer s.mu.Unlock()
	s.sweep(now)
	for len(s.all) >= domain.MaxSessions {
		s.dropLeastUsed()
	}
	s.all[sha256.Sum256([]byte(token))] = domain.Session{Since: now, Seen: now, Asked: now}
	return token, nil
}

// Find is the sign-in a token stands for, if it still stands, and notes that
// it was used.
func (s *Sessions) Find(token string, now time.Time) (domain.Session, bool) {
	if token == "" {
		return domain.Session{}, false
	}
	key := sha256.Sum256([]byte(token))
	s.mu.Lock()
	defer s.mu.Unlock()
	session, has := s.all[key]
	if !has {
		return domain.Session{}, false
	}
	if !session.Alive(now) {
		delete(s.all, key)
		return domain.Session{}, false
	}
	session.Seen = now
	s.all[key] = session
	return session, true
}

// Asked notes that the password was given again in a sign-in.
func (s *Sessions) Asked(token string, now time.Time) {
	key := sha256.Sum256([]byte(token))
	s.mu.Lock()
	defer s.mu.Unlock()
	if session, has := s.all[key]; has {
		session.Asked = now
		s.all[key] = session
	}
}

// Close ends one sign-in.
func (s *Sessions) Close(token string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	delete(s.all, sha256.Sum256([]byte(token)))
}

// CloseOthers ends every sign-in but one.
func (s *Sessions) CloseOthers(token string) {
	keep := sha256.Sum256([]byte(token))
	s.mu.Lock()
	defer s.mu.Unlock()
	for key := range s.all {
		if key != keep {
			delete(s.all, key)
		}
	}
}

// Count is how many sign-ins are kept.
func (s *Sessions) Count() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return len(s.all)
}

func (s *Sessions) sweep(now time.Time) {
	for key, session := range s.all {
		if !session.Alive(now) {
			delete(s.all, key)
		}
	}
}

func (s *Sessions) dropLeastUsed() {
	var oldest [sha256.Size]byte
	var seen time.Time
	first := true
	for key, session := range s.all {
		if first || session.Seen.Before(seen) {
			oldest, seen, first = key, session.Seen, false
		}
	}
	delete(s.all, oldest)
}
