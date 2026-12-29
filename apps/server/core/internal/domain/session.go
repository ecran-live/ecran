package domain

import "time"

const (
	// SessionLife is how long a sign-in lasts at the most.
	SessionLife = 30 * 24 * time.Hour
	// SessionIdle is how long it lasts unused.
	SessionIdle = 7 * 24 * time.Hour
	// AskedLife is how long the password counts as given a moment ago.
	AskedLife = 10 * time.Minute
	// MaxSessions is how many sign-ins are kept at once; the one unused the
	// longest makes room.
	MaxSessions = 16
)

// Session is one sign-in of the owner's.
type Session struct {
	// Since is when the owner signed in.
	Since time.Time
	// Seen is when it was last used.
	Seen time.Time
	// Asked is when the password was last given in it.
	Asked time.Time
}

// Alive says whether the sign-in still stands.
func (s Session) Alive(now time.Time) bool {
	return now.Sub(s.Since) < SessionLife && now.Sub(s.Seen) < SessionIdle
}

// JustAsked says whether the password was given a moment ago: what an act
// that widens the server asks for.
func (s Session) JustAsked(now time.Time) bool {
	return now.Sub(s.Asked) < AskedLife
}
