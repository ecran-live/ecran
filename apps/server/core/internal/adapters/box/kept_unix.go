//go:build unix

package box

import (
	"os"
	"runtime"
	"strconv"
	"syscall"
)

// listed is where a system shows a process its own descriptors, a name
// each. Where a system has no such folder, or shows only a part of them
// there, they are gone through by their numbers.
var listed = map[string]string{
	"linux":  "/proc/self/fd",
	"darwin": "/dev/fd",
}

// byNumberMost is the most descriptors gone through by their numbers.
const byNumberMost = 1 << 16

// keepFromAChild marks every descriptor the program holds, beyond its
// three, to be closed in a program it starts.
//
// Go marks so each one it opens. One the program was itself started with is
// not Go's: whoever started the server may have left a file, a pipe or a
// socket open in it, and that one would go on to every child. The server
// keeps it; a child is started without it.
func keepFromAChild() {
	if folder := listed[runtime.GOOS]; folder != "" {
		if entries, err := os.ReadDir(folder); err == nil {
			for _, entry := range entries {
				if number, err := strconv.Atoi(entry.Name()); err == nil && number > 2 {
					syscall.CloseOnExec(number)
				}
			}
			return
		}
	}
	most := uint64(byNumberMost)
	var limit syscall.Rlimit
	if syscall.Getrlimit(syscall.RLIMIT_NOFILE, &limit) == nil && uint64(limit.Cur) < most {
		most = uint64(limit.Cur)
	}
	for number := 3; number < int(most); number++ {
		syscall.CloseOnExec(number)
	}
}
