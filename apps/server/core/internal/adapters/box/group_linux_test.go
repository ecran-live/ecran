//go:build linux

package box_test

import "syscall"

// The system's two kinds of folder that say what a group of processes may
// use, as it names them.
const (
	groupsOfOld = 0x27e0eb
	groupsOfNow = 0x63677270
)

// ofItsGroup says whether a descriptor is a file of the system's about the
// group of processes this one is in.
func ofItsGroup(number int) bool {
	var on syscall.Statfs_t
	if syscall.Fstatfs(number, &on) != nil {
		return false
	}
	return int64(on.Type) == groupsOfOld || int64(on.Type) == groupsOfNow
}
