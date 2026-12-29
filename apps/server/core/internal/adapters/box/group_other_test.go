//go:build unix && !linux

package box_test

// ofItsGroup is of Linux alone: no other system has such a file.
func ofItsGroup(int) bool { return false }
