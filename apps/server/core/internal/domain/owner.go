package domain

import "time"

// Owner is the one account the server has: whoever made it theirs at the
// first start.
type Owner struct {
	// Password is what the Hasher keeps of the owner's password, never the
	// password.
	Password string
	// Since is when the server was made theirs.
	Since time.Time
}
