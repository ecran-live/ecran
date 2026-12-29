package acts

import (
	"sync"

	"ecran.live/server/internal/domain"
)

// Owner is the acts of the owner and of whoever would become one.
type Owner struct {
	records  domain.Records
	hasher   domain.Hasher
	clock    domain.Clock
	sessions *Sessions

	// first is nil when the server started with an owner.
	first *domain.FirstStart

	// mu makes a try at the password one at a time: checked against the
	// wait, verified and counted before the next one is looked at.
	mu sync.Mutex
	// atHome and elsewhere count the wrong ones apart: whoever sends wrong
	// passwords from outside the home makes nobody in it wait.
	atHome, elsewhere domain.Throttle
}

// NewOwner puts the acts together. first is the first start that was opened
// when the server started without an owner, or nil.
func NewOwner(records domain.Records, hasher domain.Hasher, clock domain.Clock, random domain.Random, first *domain.FirstStart) *Owner {
	return &Owner{
		records:  records,
		hasher:   hasher,
		clock:    clock,
		sessions: NewSessions(random),
		first:    first,
	}
}

// State is where the server stands with its owner.
type State int

const (
	// Unclaimed: no owner, and the first start's word is taken.
	Unclaimed State = iota
	// Closed: no owner, and no word is taken until the server starts again.
	Closed
	// Owned: the server has its owner.
	Owned
)

// State reads where the server stands, from the owner's record itself.
func (o *Owner) State() State {
	if _, has := o.records.Owner(); has {
		return Owned
	}
	if o.first != nil && o.first.Open(o.clock.Now()) {
		return Unclaimed
	}
	return Closed
}

// Who is the sign-in a token stands for, if it still stands.
func (o *Owner) Who(token string) (domain.Session, bool) {
	return o.sessions.Find(token, o.clock.Now())
}

// SignedIn says whether a token stands for a sign-in, as an error an act
// hands on.
func (o *Owner) SignedIn(token string) error {
	if _, signedIn := o.Who(token); !signedIn {
		return domain.ErrNotSignedIn
	}
	return nil
}

// JustAsked says whether the password was given a moment ago in a sign-in:
// what every act that widens the server asks before anything else.
func (o *Owner) JustAsked(token string) error {
	now := o.clock.Now()
	session, signedIn := o.sessions.Find(token, now)
	if !signedIn {
		return domain.ErrNotSignedIn
	}
	if !session.JustAsked(now) {
		return domain.ErrAskAgain
	}
	return nil
}

// verify hears one try at the owner's password: refused while the wait after
// a wrong one from the same side of the home's door runs, counted when wrong.
func (o *Owner) verify(password string, from domain.From) error {
	o.mu.Lock()
	defer o.mu.Unlock()
	throttle := &o.elsewhere
	if from.Home {
		throttle = &o.atHome
	}
	owner, has := o.records.Owner()
	if !has {
		return domain.ErrNoOwner
	}
	now := o.clock.Now()
	if wait := throttle.Wait(now); wait > 0 {
		return &domain.TooSoon{Wait: wait}
	}
	if len(password) > domain.PasswordMaxBytes {
		throttle.Failed(now)
		return domain.ErrWrongPassword
	}
	right, err := o.hasher.Verify(password, owner.Password)
	if err != nil {
		return err
	}
	if !right {
		throttle.Failed(o.clock.Now())
		return domain.ErrWrongPassword
	}
	throttle.Passed()
	return nil
}

// SessionCount is how many sign-ins are kept.
func (o *Owner) SessionCount() int {
	return o.sessions.Count()
}
