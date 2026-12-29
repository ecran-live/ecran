//go:build unix

package records

import (
	"fmt"
	"io"
	"os"
	"syscall"
)

// lockFolder takes the folder for one server: a lock on a file in it, which
// the system lets go when the server ends, however it ends.
func lockFolder(name string) (io.Closer, error) {
	file, err := os.OpenFile(name, os.O_CREATE|os.O_RDWR, 0o600)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrNoFolder, err)
	}
	if err := syscall.Flock(int(file.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
		file.Close()
		return nil, ErrInUse
	}
	return file, nil
}
