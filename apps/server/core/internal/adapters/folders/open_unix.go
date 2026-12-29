//go:build unix

package folders

import (
	"os"
	"syscall"
)

// openNow opens a file for reading without waiting on it: a FIFO opened so
// gives itself away at once, where an open that waits would hold until
// something wrote into it.
func openNow(root *os.Root, at string) (*os.File, error) {
	return root.OpenFile(at, os.O_RDONLY|syscall.O_NONBLOCK, 0)
}

// openFolder opens a folder to be listed, without waiting on it: a FIFO
// named where a folder is asked for is found to be none.
func openFolder(folder string) (*os.File, error) {
	return os.OpenFile(folder, os.O_RDONLY|syscall.O_NONBLOCK, 0)
}
