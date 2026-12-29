package acts_test

import (
	"errors"
	"net/netip"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

const password = "a long enough password"

// home is somebody on the home's network; outside and another, two who are
// not, each on a network of their own.
var (
	home    = domain.CameFrom(netip.MustParseAddr("192.168.0.20"))
	outside = domain.CameFrom(netip.MustParseAddr("203.0.113.7"))
	another = domain.CameFrom(netip.MustParseAddr("198.51.100.9"))
)

type bench struct {
	clock   *doubles.Clock
	hasher  *doubles.Hasher
	records *doubles.Records
	owner   *acts.Owner
	playing *acts.Playing
	guests  *acts.Guests
	word    string
}

func unclaimed(t *testing.T) *bench {
	t.Helper()
	b := &bench{clock: doubles.NewClock(), hasher: &doubles.Hasher{}, records: &doubles.Records{}}
	first, word, err := domain.NewFirstStart(system.Random{}, b.clock.Now())
	if err != nil {
		t.Fatal(err)
	}
	b.word = word
	b.owner = acts.NewOwner(b.records, b.hasher, b.clock, system.Random{}, first)
	b.playing = acts.NewPlaying(b.clock)
	b.guests = acts.NewGuests(b.owner, b.records, b.records, b.clock, system.Random{}, b.playing)
	return b
}

func owned(t *testing.T) (*bench, string) {
	t.Helper()
	b := unclaimed(t)
	token, err := b.owner.Claim(b.word, password, password)
	if err != nil {
		t.Fatal(err)
	}
	return b, token
}

func TestClaimMakesTheOwnerAndSignsThemIn(t *testing.T) {
	b := unclaimed(t)
	if b.owner.State() != acts.Unclaimed {
		t.Fatal("not unclaimed at the start")
	}
	token, err := b.owner.Claim(b.word, password, password)
	if err != nil {
		t.Fatal(err)
	}
	if b.owner.State() != acts.Owned {
		t.Fatal("not owned after the claim")
	}
	if _, signedIn := b.owner.Who(token); !signedIn {
		t.Fatal("not signed in after the claim")
	}
	kept, _ := b.records.Owner()
	if kept.Password == password || kept.Password == "" {
		t.Fatalf("what is kept of the password: %q", kept.Password)
	}
}

func TestClaimIsRefused(t *testing.T) {
	t.Run("a wrong word", func(t *testing.T) {
		b := unclaimed(t)
		if _, err := b.owner.Claim("AAAA-BBBB", password, password); !errors.Is(err, domain.ErrWrongWord) {
			t.Fatal(err)
		}
		if b.owner.State() != acts.Unclaimed {
			t.Fatal("the state changed")
		}
	})
	t.Run("a password the rules refuse costs no try", func(t *testing.T) {
		b := unclaimed(t)
		for range domain.FirstStartTries + 5 {
			if _, err := b.owner.Claim(b.word, "short", "short"); !errors.Is(err, domain.ErrPasswordTooShort) {
				t.Fatal(err)
			}
			if _, err := b.owner.Claim(b.word, password, password+"x"); !errors.Is(err, domain.ErrPasswordsDiffer) {
				t.Fatal(err)
			}
		}
		if _, err := b.owner.Claim(b.word, password, password); err != nil {
			t.Fatal(err)
		}
	})
	t.Run("after the tries", func(t *testing.T) {
		b := unclaimed(t)
		for range domain.FirstStartTries {
			b.owner.Claim("wrong", password, password)
		}
		if _, err := b.owner.Claim(b.word, password, password); !errors.Is(err, domain.ErrFirstStartClosed) {
			t.Fatal(err)
		}
		if b.owner.State() != acts.Closed {
			t.Fatal("not closed")
		}
	})
	t.Run("after the minutes", func(t *testing.T) {
		b := unclaimed(t)
		b.clock.Advance(domain.FirstStartLife)
		if _, err := b.owner.Claim(b.word, password, password); !errors.Is(err, domain.ErrFirstStartClosed) {
			t.Fatal(err)
		}
	})
	t.Run("when there is an owner", func(t *testing.T) {
		b, _ := owned(t)
		if _, err := b.owner.Claim(b.word, "another password", "another password"); !errors.Is(err, domain.ErrOwnerExists) {
			t.Fatal(err)
		}
		kept, _ := b.records.Owner()
		if kept.Password != "plain$"+password {
			t.Fatal("the owner's record changed")
		}
	})
	t.Run("on a server that started with no first start", func(t *testing.T) {
		clock := doubles.NewClock()
		owner := acts.NewOwner(&doubles.Records{}, &doubles.Hasher{}, clock, system.Random{}, nil)
		if _, err := owner.Claim("anything", password, password); !errors.Is(err, domain.ErrFirstStartClosed) {
			t.Fatal(err)
		}
		if owner.State() != acts.Closed {
			t.Fatal("not closed")
		}
	})
}

// Of many who claim at once with the right word, one becomes the owner.
func TestClaimAtOnceMakesOneOwner(t *testing.T) {
	b := unclaimed(t)
	var wg sync.WaitGroup
	var mu sync.Mutex
	won := 0
	for i := range 32 {
		wg.Go(func() {
			own := password + string(rune('a'+i))
			if _, err := b.owner.Claim(b.word, own, own); err == nil {
				mu.Lock()
				won++
				mu.Unlock()
			} else if !errors.Is(err, domain.ErrOwnerExists) && !errors.Is(err, domain.ErrFirstStartClosed) {
				t.Errorf("a claim that lost: %v", err)
			}
		})
	}
	wg.Wait()
	if won != 1 {
		t.Fatalf("%d claims won", won)
	}
}

func TestSignIn(t *testing.T) {
	b, _ := owned(t)
	token, err := b.owner.SignIn(password, home)
	if err != nil {
		t.Fatal(err)
	}
	if _, signedIn := b.owner.Who(token); !signedIn {
		t.Fatal("not signed in")
	}
	b.owner.SignOut(token)
	if _, signedIn := b.owner.Who(token); signedIn {
		t.Fatal("signed in after signing out")
	}
	if _, signedIn := b.owner.Who(""); signedIn {
		t.Fatal("no token is a sign-in")
	}
	if _, signedIn := b.owner.Who("made up"); signedIn {
		t.Fatal("a made-up token is a sign-in")
	}
}

func TestSignInBeforeThereIsAnOwner(t *testing.T) {
	b := unclaimed(t)
	if _, err := b.owner.SignIn(password, home); !errors.Is(err, domain.ErrNoOwner) {
		t.Fatal(err)
	}
}

func TestWrongPasswordsWaitLonger(t *testing.T) {
	b, _ := owned(t)
	for i, wait := range []time.Duration{time.Second, 2 * time.Second, 4 * time.Second} {
		if _, err := b.owner.SignIn("not the password", home); !errors.Is(err, domain.ErrWrongPassword) {
			t.Fatalf("wrong %d: %v", i+1, err)
		}
		looked := b.hasher.Verified()
		// While the wait runs, even the right password is not looked at.
		var tooSoon *domain.TooSoon
		if _, err := b.owner.SignIn(password, home); !errors.As(err, &tooSoon) || tooSoon.Wait != wait {
			t.Fatalf("during wait %d: %v", i+1, err)
		}
		if b.hasher.Verified() != looked {
			t.Fatal("a password was looked at during the wait")
		}
		b.clock.Advance(wait)
	}
	if _, err := b.owner.SignIn(password, home); err != nil {
		t.Fatalf("the right password after the wait: %v", err)
	}
	if _, err := b.owner.SignIn("wrong again", home); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatal(err)
	}
	var tooSoon *domain.TooSoon
	if _, err := b.owner.SignIn(password, home); !errors.As(err, &tooSoon) || tooSoon.Wait != time.Second {
		t.Fatalf("the count was not forgotten after the right password: %v", err)
	}
}

// Many wrong passwords sent at once are one try, not many.
func TestWrongPasswordsAtOnceAreOneTry(t *testing.T) {
	b, _ := owned(t)
	before := b.hasher.Verified()
	var wg sync.WaitGroup
	for range 50 {
		wg.Go(func() { b.owner.SignIn("not the password", home) })
	}
	wg.Wait()
	if looked := b.hasher.Verified() - before; looked != 1 {
		t.Fatalf("%d passwords were looked at", looked)
	}
}

func TestAPasswordWithoutEndIsAWrongOneAndNotHashed(t *testing.T) {
	b, _ := owned(t)
	before := b.hasher.Verified()
	if _, err := b.owner.SignIn(string(make([]byte, domain.PasswordMaxBytes+1)), home); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatal(err)
	}
	if b.hasher.Verified() != before {
		t.Fatal("it was hashed")
	}
}

func TestSessionsEndAndAreCounted(t *testing.T) {
	b, first := owned(t)
	tokens := []string{first}
	for range domain.MaxSessions + 4 {
		b.clock.Advance(time.Minute)
		token, err := b.owner.SignIn(password, home)
		if err != nil {
			t.Fatal(err)
		}
		tokens = append(tokens, token)
	}
	if got := b.owner.SessionCount(); got != domain.MaxSessions {
		t.Fatalf("%d sign-ins are kept, want %d", got, domain.MaxSessions)
	}
	if _, signedIn := b.owner.Who(tokens[0]); signedIn {
		t.Fatal("the sign-in unused the longest was kept")
	}
	last := tokens[len(tokens)-1]
	b.clock.Advance(domain.SessionIdle)
	if _, signedIn := b.owner.Who(last); signedIn {
		t.Fatal("a sign-in outlived its idle time")
	}
}

func TestChangePasswordAsksAgain(t *testing.T) {
	b, token := owned(t)
	other, _ := b.owner.SignIn(password, home)
	const next = "another long password"

	b.clock.Advance(domain.AskedLife)
	if err := b.owner.ChangePassword(token, next, next); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("without the password given again: %v", err)
	}
	if err := b.owner.Confirm(token, "not the password", home); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatal(err)
	}
	b.clock.Advance(time.Second)
	if err := b.owner.ChangePassword(token, next, next); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("after a wrong password given again: %v", err)
	}
	if err := b.owner.Confirm(token, password, home); err != nil {
		t.Fatal(err)
	}
	if err := b.owner.ChangePassword(token, "short", "short"); !errors.Is(err, domain.ErrPasswordTooShort) {
		t.Fatal(err)
	}
	if err := b.owner.ChangePassword(token, next, next); err != nil {
		t.Fatal(err)
	}
	if _, signedIn := b.owner.Who(token); !signedIn {
		t.Fatal("the sign-in that changed it ended")
	}
	if _, signedIn := b.owner.Who(other); signedIn {
		t.Fatal("another sign-in outlived the change")
	}
	if _, err := b.owner.SignIn(password, home); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatalf("the old password: %v", err)
	}
	b.clock.Advance(time.Second)
	if _, err := b.owner.SignIn(next, home); err != nil {
		t.Fatalf("the new password: %v", err)
	}
}

func TestConfirmAndChangeNeedASignIn(t *testing.T) {
	b, _ := owned(t)
	if err := b.owner.Confirm("made up", password, home); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatal(err)
	}
	if err := b.owner.ChangePassword("made up", "another long password", "another long password"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatal(err)
	}
}

// T2, from outside: each side of the home's door has its own count of wrong
// passwords. Whoever sends them from outside makes nobody at home wait, and
// is not let off by a right one given at home.
func TestWrongPasswordsAreCountedApartAtHomeAndElsewhere(t *testing.T) {
	b, token := owned(t)
	var tooSoon *domain.TooSoon
	for range 3 {
		if _, err := b.owner.SignIn("not the password", outside); !errors.Is(err, domain.ErrWrongPassword) {
			t.Fatal(err)
		}
		b.clock.Advance(domain.ThrottleLongestWait)
	}
	if _, err := b.owner.SignIn("not the password", another); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatal(err)
	}
	// Elsewhere is one side, whatever the address: it changes at will.
	for _, from := range []domain.From{outside, another, {}} {
		if _, err := b.owner.SignIn(password, from); !errors.As(err, &tooSoon) || tooSoon.Wait != 8*time.Second {
			t.Fatalf("from %v during the wait: %v", from, err)
		}
	}
	if _, err := b.owner.SignIn(password, home); err != nil {
		t.Fatalf("at home, meanwhile: %v", err)
	}
	if err := b.owner.Confirm(token, password, home); err != nil {
		t.Fatalf("the password again at home, meanwhile: %v", err)
	}
	// The right one at home forgets nothing of what was counted elsewhere.
	if _, err := b.owner.SignIn(password, outside); !errors.As(err, &tooSoon) {
		t.Fatalf("elsewhere, after a right one at home: %v", err)
	}
	// And the other way round.
	if err := b.owner.Confirm(token, "not the password", home); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatal(err)
	}
	if _, err := b.owner.SignIn(password, home); !errors.As(err, &tooSoon) || tooSoon.Wait != time.Second {
		t.Fatalf("at home during its own wait: %v", err)
	}
	b.clock.Advance(8 * time.Second)
	if _, err := b.owner.SignIn(password, outside); err != nil {
		t.Fatalf("elsewhere, once its wait is over: %v", err)
	}
}
