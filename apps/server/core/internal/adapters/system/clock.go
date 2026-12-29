// Package system gives the domain the machine's own clock and random bytes.
package system

import "time"

// Clock is the machine's clock.
type Clock struct{}

// Now is the time.
func (Clock) Now() time.Time { return time.Now() }
