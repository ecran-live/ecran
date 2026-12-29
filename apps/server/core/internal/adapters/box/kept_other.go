//go:build !unix

package box

// keepFromAChild has nothing to do where a process has handles and no
// descriptors: Go hands a child there the three it names and no other,
// whatever the server was itself started with.
func keepFromAChild() {}
