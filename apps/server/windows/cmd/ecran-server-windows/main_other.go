//go:build !windows

// The app that starts Ecran's server on Windows. On another system there is
// nothing for it to do: this file is there so that the module builds
// everywhere its tests run.
package main

import (
	"fmt"
	"os"
)

func main() {
	fmt.Fprintln(os.Stderr, "ecran-server-windows: this program is for Windows")
	os.Exit(2)
}
