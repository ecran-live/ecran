//go:build !unix

package box_test

import "testing"

// Where a process has handles and no descriptors, what a child holds is not
// looked at: Go hands a child there the three it names and no other.
type descriptor struct{}

func open() []descriptor { return nil }

type held struct{}

func holding(*testing.T) held { return held{} }

func (held) notIn(*testing.T, []descriptor) {}
