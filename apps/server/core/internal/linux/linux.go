// Package linux writes the two files of a release that a Linux machine
// installs the server from: a Debian package with the server's service, and
// a container's image (docs/spec/on-linux.md).
//
// Both are written here, by Go's standard library, and by no tool of a
// system's: so that every machine that builds a release writes the same
// bytes, and both are lines of the release's list that a second machine
// holds, as the programs are (docs/spec/releases.md). Nothing here reads a
// clock, a name of the machine it runs on or an order Go does not fix: every
// time is the one given, every owner is a number, every list is written in
// the order it stands in.
package linux

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"embed"
	"errors"
	"slices"
	"strings"
	"time"

	"ecran.live/server/internal/domain"
)

// What the package carries beside the program, and the unit a machine
// without the package is given by hand.
//
//go:embed files
var files embed.FS

// Names that are the same in the unit, the package's scripts and the docs.
const (
	// Program is where the server is, in the package and in the image.
	Program = "usr/bin/ecran-server"
	// Unit is the service's file in the package.
	Unit = "usr/lib/systemd/system/ecran-server.service"
	// Notices is the folder the project's licence and notices are in.
	Notices = "usr/share/doc/ecran-server/"
	// Nobody is the number the server runs as in the image: no account of
	// any system's, and not root.
	Nobody = 65532
	// Records is the records' folder in the image.
	Records = "/records"
)

// Release is what both files say of the release they are of.
type Release struct {
	// Version is the release's, as 0.1.0, or 0.1.0-beta.1 of a beta.
	Version string
	// When is the moment of the commit the release is built from: every
	// time written into either file is this one.
	When time.Time
	// Notices are the project's licence and its notices, which go with
	// every copy of the program.
	Notices []Notice
}

// Notice is one file of the project's licence and notices.
type Notice struct {
	Name string
	Text []byte
}

// Processors are the processors a release is built for on Linux, as Go,
// Debian and a container's image each name them.
var Processors = []string{"amd64", "arm64"}

var (
	// ErrNoVersion is a release whose version is none.
	ErrNoVersion = errors.New("a release's version is three numbers, as 0.1.0, or a beta's, as 0.1.0-beta.1, and not 0.0.0")
	// ErrNoProcessor is a processor no release is built for.
	ErrNoProcessor = errors.New("a release for Linux is built for amd64 and arm64")
	// ErrNoProgram is a program that is not there.
	ErrNoProgram = errors.New("there is no program to put into the file")
)

// DebVersion is a release's version as a package says it. A stable one as
// it stands. A beta's with a tilde where the release has a hyphen,
// 0.1.0~beta.1: to the system's own tools a hyphen begins the package's own
// revision, and 0.1.0-beta.1 would then be newer than 0.1.0, while a tilde
// sorts before anything, the end of a version too.
func DebVersion(version string) string {
	return strings.Replace(version, "-beta.", "~beta.", 1)
}

func (r Release) held() error {
	version, ok := domain.ReadReleaseVersion(r.Version)
	if !ok || version.IsNone() {
		return ErrNoVersion
	}
	for _, notice := range r.Notices {
		if !plainName(notice.Name) {
			return errors.New("a notice's name is letters, digits, dots and dashes")
		}
	}
	return nil
}

func plainName(name string) bool {
	if name == "" || name[0] == '.' {
		return false
	}
	for _, b := range []byte(name) {
		letter := b >= 'a' && b <= 'z' || b >= 'A' && b <= 'Z' || b >= '0' && b <= '9'
		if !letter && b != '.' && b != '-' {
			return false
		}
	}
	return true
}

// UnitText is the unit's file as the package carries it.
func UnitText() []byte { return file("ecran-server.service") }

// Script is one of the package's scripts, by its name: postinst, prerm,
// postrm.
func Script(name string) []byte { return file(name) }

func file(name string) []byte {
	text, err := files.ReadFile("files/" + name)
	if err != nil {
		panic(err)
	}
	return text
}

// entry is one file or folder of an archive.
type entry struct {
	// name is from the root, with no slash before it; a folder's ends in
	// one.
	name     string
	mode     int64
	body     []byte
	uid, gid int
}

func (e entry) folder() bool { return e.name[len(e.name)-1] == '/' }

// noticed are the entries of the notices' folder, the folders above it
// first.
func noticed(notices []Notice, more ...entry) []entry {
	entries := []entry{
		{name: "usr/share/", mode: 0o755},
		{name: "usr/share/doc/", mode: 0o755},
		{name: Notices, mode: 0o755},
	}
	for _, notice := range notices {
		more = append(more, entry{name: Notices + notice.Name, mode: 0o644, body: notice.Text})
	}
	// In the order of their names: the same whatever order they came in.
	slices.SortFunc(more, func(a, b entry) int { return strings.Compare(a.name, b.name) })
	return append(entries, more...)
}

// archived writes the entries as a tar file, in their order. root is what
// stands before every name, and is written first as a folder itself: "./"
// as dpkg's own tool writes a package's, nothing in an image's layer. owner
// is the name written beside the number 0, where a reader wants one.
func archived(entries []entry, when time.Time, root, owner string) ([]byte, error) {
	var out bytes.Buffer
	w := tar.NewWriter(&out)
	if root != "" {
		entries = append([]entry{{name: "/", mode: 0o755}}, entries...)
	}
	for _, e := range entries {
		name := root + e.name
		if e.name == "/" {
			name = root
		}
		h := &tar.Header{Name: name, Mode: e.mode, Uid: e.uid, Gid: e.gid, ModTime: when, Format: tar.FormatUSTAR}
		if e.uid == 0 {
			h.Uname, h.Gname = owner, owner
		}
		if e.folder() {
			h.Typeflag = tar.TypeDir
		} else {
			h.Typeflag = tar.TypeReg
			h.Size = int64(len(e.body))
		}
		if err := w.WriteHeader(h); err != nil {
			return nil, err
		}
		if _, err := w.Write(e.body); err != nil {
			return nil, err
		}
	}
	if err := w.Close(); err != nil {
		return nil, err
	}
	return out.Bytes(), nil
}

// packed is gzip's, with nothing in its head: no name, no time, no system.
func packed(plain []byte) ([]byte, error) {
	var out bytes.Buffer
	w, err := gzip.NewWriterLevel(&out, gzip.BestCompression)
	if err != nil {
		return nil, err
	}
	if _, err := w.Write(plain); err != nil {
		return nil, err
	}
	if err := w.Close(); err != nil {
		return nil, err
	}
	return out.Bytes(), nil
}
