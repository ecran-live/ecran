// ecran-linux writes the two files of a release that a Linux machine
// installs the server from, out of the release's own programs
// (docs/spec/on-linux.md). tools/release.sh runs it; it is no part of the
// server.
//
//	ecran-linux deb <the program> <processor> <version> <the commit's time> <the notices' folder> <the file to write>
//	ecran-linux image <the program> <processor> <version> <the commit's time> <the notices' folder> <the file to write>
//	ecran-linux together <an image> <the other processor's> <the file to write>
//
// together is the two images as the one a registry is handed under the
// release's version, and says its digest: the files' own parts, and a list
// over them.
//
// The commit's time is in seconds, as git says it (%ct). The notices' folder
// is the repository's root: the licence and the two files of notices in it
// go with every copy of the program.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"time"

	"ecran.live/server/internal/linux"
)

// notices are the files of the repository's root that go into both.
var notices = []string{"LICENSE", "NOTICE", "THIRD-PARTY-NOTICES.md"}

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "ecran-linux:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) == 4 && args[0] == "together" {
		return together(args[1], args[2], args[3])
	}
	if len(args) != 7 || (args[0] != "deb" && args[0] != "image") {
		return fmt.Errorf("deb | image, then <program> <processor> <version> <the commit's time> <the notices' folder> <the file to write>; or together <an image> <the other processor's> <the file to write>")
	}
	seconds, err := strconv.ParseInt(args[4], 10, 64)
	if err != nil || seconds <= 0 {
		return fmt.Errorf("%q is no time: the commit's, in seconds", args[4])
	}
	release := linux.Release{Version: args[3], When: time.Unix(seconds, 0)}
	for _, name := range notices {
		text, err := os.ReadFile(filepath.Join(args[5], name))
		if err != nil {
			return err
		}
		release.Notices = append(release.Notices, linux.Notice{Name: name, Text: text})
	}
	program, err := os.ReadFile(args[1])
	if err != nil {
		return err
	}
	var written []byte
	if args[0] == "deb" {
		written, err = linux.Deb(program, args[2], release)
	} else {
		written, err = linux.Image(program, args[2], release)
	}
	if err != nil {
		return err
	}
	return os.WriteFile(args[6], written, 0o644)
}

// together writes the two images as one, and says the digest a registry
// then says the image has.
func together(one, other, to string) error {
	var images [][]byte
	for _, name := range []string{one, other} {
		image, err := os.ReadFile(name)
		if err != nil {
			return err
		}
		images = append(images, image)
	}
	written, digest, err := linux.Together(images...)
	if err != nil {
		return err
	}
	if err := os.WriteFile(to, written, 0o644); err != nil {
		return err
	}
	fmt.Println(digest)
	return nil
}
