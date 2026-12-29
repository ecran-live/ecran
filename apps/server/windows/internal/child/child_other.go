//go:build !windows

package child

import (
	"os"
	"os/exec"
)

// The app is for Windows. On another system this package is built for its
// tests alone, which hold everything of it that is not a call of Windows'.

func apart(*exec.Cmd) {}

func ask(cmd *exec.Cmd) error {
	return cmd.Process.Signal(os.Interrupt)
}
