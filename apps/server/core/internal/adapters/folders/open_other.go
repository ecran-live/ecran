//go:build !unix

package folders

import "os"

// openNow opens a file for reading. A folder on Windows holds no FIFO: a
// pipe is named elsewhere, never below a folder.
func openNow(root *os.Root, at string) (*os.File, error) {
	return root.Open(at)
}

// openFolder opens a folder to be listed.
func openFolder(folder string) (*os.File, error) {
	return os.Open(folder)
}
