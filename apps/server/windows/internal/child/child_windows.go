//go:build windows

package child

import (
	"os/exec"
	"syscall"

	"ecran.live/server-windows/internal/win"
)

// apart starts the server with no window, and in a group of its own with a
// console nobody sees: it is through that console that it is asked to end.
func apart(cmd *exec.Cmd) {
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true, CreationFlags: win.CreateNoWindow | win.CreateNewProcessGroup}
}

// ask asks the server to end as a terminal would: Ctrl+Break, which Go
// reads as a request to end.
func ask(cmd *exec.Cmd) error {
	return win.Break(cmd.Process.Pid)
}
