//go:build windows

package records

import (
	"errors"
	"fmt"
	"io"
	"syscall"
)

// errSharingViolation is the system's answer when a file is open elsewhere.
const errSharingViolation = syscall.Errno(32)

type handle syscall.Handle

func (h handle) Close() error {
	return syscall.CloseHandle(syscall.Handle(h))
}

// lockFolder takes the folder for one server: a file in it opened so that
// nobody else can open it, which the system lets go when the server ends.
func lockFolder(name string) (io.Closer, error) {
	ptr, err := syscall.UTF16PtrFromString(name)
	if err != nil {
		return nil, err
	}
	h, err := syscall.CreateFile(ptr, syscall.GENERIC_READ|syscall.GENERIC_WRITE, 0, nil,
		syscall.OPEN_ALWAYS, syscall.FILE_ATTRIBUTE_NORMAL, 0)
	if err != nil {
		if errors.Is(err, errSharingViolation) {
			return nil, ErrInUse
		}
		return nil, fmt.Errorf("%w: %v", ErrNoFolder, err)
	}
	return handle(h), nil
}
