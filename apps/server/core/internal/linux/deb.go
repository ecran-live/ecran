package linux

import (
	"bytes"
	"crypto/md5"
	"encoding/hex"
	"fmt"
	"slices"
)

// Package is the name the package has for a machine's own list of what is
// installed, and the name of the service and of its account.
const Package = "ecran-server"

// Deb is the Debian package of a release for one processor: the program, the
// unit that starts it with the machine, and the scripts that make its
// account and start it. The program is the very bytes given.
//
// A package is three files in one: a line that says what it is, what dpkg
// reads of it (its name, its version, its scripts), and its files.
func Deb(program []byte, processor string, release Release) ([]byte, error) {
	if err := release.held(); err != nil {
		return nil, err
	}
	if !slices.Contains(Processors, processor) {
		return nil, ErrNoProcessor
	}
	if len(program) == 0 {
		return nil, ErrNoProgram
	}
	changes, err := packed([]byte(fmt.Sprintf("%s (%s) stable; urgency=medium\n\n  * Version %s of the server.\n\n -- Ecran <releases@ecran.live>  %s\n",
		Package, DebVersion(release.Version), release.Version, release.When.UTC().Format("Mon, 02 Jan 2006 15:04:05 +0000"))))
	if err != nil {
		return nil, err
	}
	data := []entry{
		{name: "usr/", mode: 0o755},
		{name: "usr/bin/", mode: 0o755},
		{name: Program, mode: 0o755, body: program},
		{name: "usr/lib/", mode: 0o755},
		{name: "usr/lib/systemd/", mode: 0o755},
		{name: "usr/lib/systemd/system/", mode: 0o755},
		{name: Unit, mode: 0o644, body: file("ecran-server.service")},
	}
	data = append(data, noticed(release.Notices,
		entry{name: Notices + "changelog.gz", mode: 0o644, body: changes},
		entry{name: Notices + "copyright", mode: 0o644, body: file("copyright")},
	)...)

	// What dpkg holds the files to afterwards, and how much room they take.
	var sums bytes.Buffer
	kib := 0
	for _, e := range data {
		if e.folder() {
			kib++
			continue
		}
		sum := md5.Sum(e.body)
		fmt.Fprintf(&sums, "%s  %s\n", hex.EncodeToString(sum[:]), e.name)
		kib += (len(e.body) + 1023) / 1024
	}
	control := fmt.Sprintf(`Package: %s
Version: %s
Architecture: %s
Maintainer: Ecran <releases@ecran.live>
Installed-Size: %d
Depends: adduser
Section: video
Priority: optional
Homepage: https://ecran.live
Description: server run at home for watching films and series
 Ecran's server plays the films and series in the folders its owner names,
 to the apps that are paired with it. It is one program and one folder of
 records, started with the machine as a service under an account of its own.
`, Package, DebVersion(release.Version), processor, kib)
	head := []entry{
		{name: "control", mode: 0o644, body: []byte(control)},
		{name: "md5sums", mode: 0o644, body: sums.Bytes()},
		{name: "postinst", mode: 0o755, body: file("postinst")},
		{name: "postrm", mode: 0o755, body: file("postrm")},
		{name: "prerm", mode: 0o755, body: file("prerm")},
	}

	var out bytes.Buffer
	out.WriteString(arHead)
	arMember(&out, "debian-binary", []byte("2.0\n"), release)
	for _, member := range []struct {
		name    string
		entries []entry
	}{{"control.tar.gz", head}, {"data.tar.gz", data}} {
		plain, err := archived(member.entries, release.When, "./", "root")
		if err != nil {
			return nil, err
		}
		small, err := packed(plain)
		if err != nil {
			return nil, err
		}
		arMember(&out, member.name, small, release)
	}
	return out.Bytes(), nil
}

// arHead begins the kind of file a package is, an archive of ar's.
const arHead = "!<arch>\n"

// arMember writes one file of the three: its name, the release's time, no
// owner, and its length; a file of an odd length is followed by a line's end.
func arMember(out *bytes.Buffer, name string, body []byte, release Release) {
	fmt.Fprintf(out, "%-16s%-12d%-6d%-6d%-8o%-10d`\n", name, release.When.Unix(), 0, 0, 0o100644, len(body))
	out.Write(body)
	if len(body)%2 == 1 {
		out.WriteByte('\n')
	}
}
