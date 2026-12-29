//go:build unix

package box

import "testing"

// ByNumberAlone has a test's descriptors gone through by their numbers, as
// on a system that lists them nowhere. It is for a test that runs alone.
func ByNumberAlone(t *testing.T) {
	was := listed
	listed = nil
	t.Cleanup(func() { listed = was })
}
