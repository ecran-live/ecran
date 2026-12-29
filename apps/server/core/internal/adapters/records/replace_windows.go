//go:build windows

package records

import (
	"errors"
	"os"
	"syscall"
	"unsafe"
)

var replaceFileW = syscall.NewLazyDLL("kernel32.dll").NewProc("ReplaceFileW")

// replaceFile puts a new file in an old one's place. A rename over a file
// that is there is not atomic on Windows; ReplaceFile is the call the system
// has for this. It needs a file to replace: the first write is a rename.
func replaceFile(from, to string) error {
	if _, err := os.Stat(to); errors.Is(err, os.ErrNotExist) {
		return os.Rename(from, to)
	}
	toPtr, err := syscall.UTF16PtrFromString(to)
	if err != nil {
		return err
	}
	fromPtr, err := syscall.UTF16PtrFromString(from)
	if err != nil {
		return err
	}
	ok, _, callErr := replaceFileW.Call(
		uintptr(unsafe.Pointer(toPtr)),
		uintptr(unsafe.Pointer(fromPtr)),
		0, 0, 0, 0,
	)
	if ok == 0 {
		return &os.LinkError{Op: "replace", Old: from, New: to, Err: callErr}
	}
	return nil
}

// syncFolder does nothing here: Windows has no way to force a folder's
// entries to the disk.
func syncFolder(string) error {
	return nil
}
