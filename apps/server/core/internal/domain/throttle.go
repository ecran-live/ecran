package domain

import "time"

const (
	// throttleFirstWait is the wait after the first wrong password; each
	// further one doubles it.
	throttleFirstWait = time.Second
	// ThrottleLongestWait is where the doubling stops. A wait without an end
	// would let anybody who reaches the server keep its owner out.
	ThrottleLongestWait = time.Minute
)

// Throttle counts wrong passwords by the account, not by where they came
// from, and makes the next try wait longer after each. It is not safe for
// use from two places at once: whoever holds it holds a lock.
type Throttle struct {
	failures int
	until    time.Time
}

// Wait is how long the next try has to wait; zero when it may be made.
func (t *Throttle) Wait(now time.Time) time.Duration {
	if now.Before(t.until) {
		return t.until.Sub(now)
	}
	return 0
}

// Failed counts a wrong password.
func (t *Throttle) Failed(now time.Time) {
	t.failures++
	wait := ThrottleLongestWait
	if shift := t.failures - 1; shift < 16 {
		wait = min(throttleFirstWait<<shift, ThrottleLongestWait)
	}
	t.until = now.Add(wait)
}

// Passed forgets the wrong ones.
func (t *Throttle) Passed() {
	t.failures = 0
	t.until = time.Time{}
}
