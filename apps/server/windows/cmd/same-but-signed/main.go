// same-but-signed holds a program for Windows that carries a signature to
// the one that was built:
//
//	go run ./cmd/same-but-signed <the signed file> <the file that was built>       in apps/server/windows
//
// It ends well where the first is the second with a signature put on it and
// nothing else changed (internal/signature), and says which way it is not
// where it is not. A release's programs for Windows are signed after they
// are built, so a signed one's hash is nobody's who builds the commit: this
// is how one is held to the source all the same. It judges nothing of the
// signature itself, which is Windows' own to say. Run by tools/release.sh,
// and no part of the app.
package main

import (
	"fmt"
	"os"

	"ecran.live/server-windows/internal/signature"
)

func main() {
	if len(os.Args) != 3 {
		fail(fmt.Errorf("<the signed file> <the file that was built>"))
	}
	signed, err := os.ReadFile(os.Args[1])
	if err != nil {
		fail(err)
	}
	built, err := os.ReadFile(os.Args[2])
	if err != nil {
		fail(err)
	}
	if err := signature.Under(signed, built); err != nil {
		fail(fmt.Errorf("%s is not %s under a signature: %w", os.Args[1], os.Args[2], err))
	}
}

func fail(err error) {
	fmt.Fprintln(os.Stderr, "same-but-signed:", err)
	os.Exit(1)
}
