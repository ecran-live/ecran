//go:build !race

package box_test

import "testing"

// The ways to fill a box that go through the interpreter a step at a time.
// Under the race detector each takes a quarter of a minute, so they run where
// it is off; the ways that run under it too are in attacks_test.go, and hold
// the same most.
func TestABoxsMemoryHasAMostTheSlowWays(t *testing.T) {
	filled(t, map[string]string{
		"a plain array doubled to 96 MB":   `let kept = [0.5, 1.5, 2.5, 3.5]; while (kept.length < 12e6) kept = kept.concat(kept)`,
		"plain arrays of 96 MB":            `const one = new Array(1e5).fill(0.5), kept = []; for (let i = 0; i < 120; i++) kept.push(one.slice())`,
		"two million objects, some 150 MB": `const text = "[" + '{"a":1},'.repeat(2e4) + "1]", kept = []; for (let i = 0; i < 100; i++) kept.push(JSON.parse(text))`,
	})
}
