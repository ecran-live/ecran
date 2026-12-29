package domain

import (
	"bytes"
	"fmt"
	"strconv"
	"strings"
	"time"
)

// A release of the server is its programs, a system each, and a list of
// them: each one's name, size and SHA-256, under the release's version. The
// list is what is signed, by a key of the project's that is at no host of
// code, so a program is the project's when its hash is in a list that is
// signed. Whoever builds the same commit gets the same list, byte for byte.
//
// A server that is itself a release asks the project's site once a day for
// the newest list, holds it to the keys it was built with, and tells its
// owner when the list's version is above its own. It installs nothing.

const (
	// ReleaseNamespace is what a list's signature is made for: a signature
	// the same key made for anything else does not hold a list.
	ReleaseNamespace = "ecran-release"
	// ReleaseFilesMost is the most files a list names.
	ReleaseFilesMost = 64
	// releaseNameMost is the most characters a file's name has.
	releaseNameMost = 96
	// releaseSizeMost is the most bytes a file is said to have.
	releaseSizeMost = 1 << 40

	// UpdatesHost is the one host the server asks by itself: the project's
	// site.
	UpdatesHost = "ecran.live"
	// UpdatesAddress is where the newest release's list is, its signature's
	// lines after it.
	UpdatesAddress = "https://" + UpdatesHost + "/releases/newest.txt"
	// UpdatesMost is the most bytes of an answer that are looked at: a list
	// of every file and its signature are some 8 KiB.
	UpdatesMost = 16 << 10
	// UpdatesUserAgent is what the ask says it is: that an Ecran server
	// asks, and where to read what that is. Never the server's version: the
	// site is told nothing of the server that asks.
	UpdatesUserAgent = "Ecran-server (https://ecran.live)"
	// UpdatesFirst is how long after its start a server first asks,
	// UpdatesEvery how long after an answer it could hold, and UpdatesAgain
	// how long after one it could not.
	UpdatesFirst = time.Minute
	UpdatesEvery = 24 * time.Hour
	UpdatesAgain = time.Hour

	// releaseHead is a list's first line: what it is, and the version of
	// how it is written.
	releaseHead = "ecran-release 1"
	// releaseSignature is the line a list's signature begins with, in the
	// file the site gives: OpenSSH's own.
	releaseSignature = "-----BEGIN SSH SIGNATURE-----\n"
)

// A ReleaseVersion is the version of a release: three numbers.
type ReleaseVersion struct{ Major, Minor, Patch int }

// ReadReleaseVersion reads a version as it is written, "0.1.0": three
// numbers of at most five digits, a dot between two, none with a zero before
// it.
func ReadReleaseVersion(given string) (ReleaseVersion, bool) {
	parts := strings.Split(given, ".")
	if len(parts) != 3 {
		return ReleaseVersion{}, false
	}
	var numbers [3]int
	for i, part := range parts {
		if len(part) == 0 || len(part) > 5 || (len(part) > 1 && part[0] == '0') {
			return ReleaseVersion{}, false
		}
		for _, digit := range []byte(part) {
			if digit < '0' || digit > '9' {
				return ReleaseVersion{}, false
			}
			numbers[i] = numbers[i]*10 + int(digit-'0')
		}
	}
	return ReleaseVersion{numbers[0], numbers[1], numbers[2]}, true
}

func (v ReleaseVersion) String() string {
	return fmt.Sprintf("%d.%d.%d", v.Major, v.Minor, v.Patch)
}

// IsNone says that this is the version of no release: what a server built
// from the repository says it is.
func (v ReleaseVersion) IsNone() bool { return v == ReleaseVersion{} }

// After says that this version is a newer one than the other.
func (v ReleaseVersion) After(other ReleaseVersion) bool {
	if v.Major != other.Major {
		return v.Major > other.Major
	}
	if v.Minor != other.Minor {
		return v.Minor > other.Minor
	}
	return v.Patch > other.Patch
}

// A Release is a release's list, as it was read.
type Release struct {
	Version ReleaseVersion
	// Day is the day of the commit the release was built from, in UTC.
	Day   time.Time
	Files []ReleaseFile
}

// A ReleaseFile is one program of a release.
type ReleaseFile struct {
	Name string
	Size int64
	// SHA256 is the file's hash, in small hexadecimal letters.
	SHA256 string
}

// ReadRelease reads a release's list, strictly: a list is signed as its
// bytes stand, so there is one way to write one.
//
//	ecran-release 1
//	version 0.1.0
//	day 2026-01-31
//	<the SHA-256, 64 characters>  <the size in bytes>  <the file's name>
//
// Every line ended by a line feed, two spaces between a file's three; at
// least one file and at most ReleaseFilesMost, their names in order and none
// twice. A name is small letters, digits, dots and dashes. Anything else is
// ErrNotARelease: each part is read so strictly that a list is plain ASCII
// and of some 12 KiB at the most, without either being looked for.
func ReadRelease(text []byte) (Release, error) {
	if len(text) == 0 || text[len(text)-1] != '\n' {
		return Release{}, ErrNotARelease
	}
	lines := strings.Split(string(text[:len(text)-1]), "\n")
	if len(lines) < 4 || len(lines) > 3+ReleaseFilesMost || lines[0] != releaseHead {
		return Release{}, ErrNotARelease
	}
	var release Release
	written, isVersion := strings.CutPrefix(lines[1], "version ")
	version, ok := ReadReleaseVersion(written)
	if !isVersion || !ok || version.IsNone() {
		return Release{}, ErrNotARelease
	}
	release.Version = version
	written, isDay := strings.CutPrefix(lines[2], "day ")
	day, err := time.Parse(time.DateOnly, written)
	if !isDay || err != nil {
		return Release{}, ErrNotARelease
	}
	release.Day = day
	for _, line := range lines[3:] {
		parts := strings.Split(line, "  ")
		if len(parts) != 3 || !isReleaseHash(parts[0]) || !isReleaseName(parts[2]) {
			return Release{}, ErrNotARelease
		}
		size, err := strconv.ParseInt(parts[1], 10, 64)
		if err != nil || size < 1 || size > releaseSizeMost || strconv.FormatInt(size, 10) != parts[1] {
			return Release{}, ErrNotARelease
		}
		if n := len(release.Files); n > 0 && release.Files[n-1].Name >= parts[2] {
			return Release{}, ErrNotARelease
		}
		release.Files = append(release.Files, ReleaseFile{Name: parts[2], Size: size, SHA256: parts[0]})
	}
	return release, nil
}

func isReleaseHash(given string) bool {
	if len(given) != 64 {
		return false
	}
	for _, b := range []byte(given) {
		if (b < '0' || b > '9') && (b < 'a' || b > 'f') {
			return false
		}
	}
	return true
}

func isReleaseName(given string) bool {
	if len(given) == 0 || len(given) > releaseNameMost {
		return false
	}
	for i, b := range []byte(given) {
		letter := b >= 'a' && b <= 'z' || b >= '0' && b <= '9'
		if !letter && (i == 0 || (b != '.' && b != '-')) {
			return false
		}
	}
	return true
}

// SplitSigned takes apart what the project's site gives: a list, and after
// it the lines of its signature. Neither is read here.
func SplitSigned(answer []byte) (list, signature []byte, ok bool) {
	at := bytes.Index(answer, []byte("\n"+releaseSignature))
	if at < 0 {
		return nil, nil, false
	}
	return answer[:at+1], answer[at+1:], true
}

// Updates is how a server stands with hearing of a newer version, for its
// owner's page: what is so when it is asked.
type Updates struct {
	// Own is the server's own version.
	Own ReleaseVersion
	// Off: whoever started the server switched the asking off. NoRelease:
	// the server is no release, or was built with no key of the project's,
	// and asks nobody: it could not tell a newer version, or hold a list.
	Off, NoRelease bool
	// Asked is when the project's site was last asked, and Heard when it
	// last gave a list that was held; each is zero where that was never.
	Asked, Heard time.Time
	// Why is why the last ask held nothing, one of the domain's sentences;
	// nil where it held a list, or was not made.
	Why error
	// Newest is the newest version a held list named since the server
	// started, and Day that release's day.
	Newest ReleaseVersion
	Day    time.Time
}

// Asks says that the server asks the project's site.
func (u Updates) Asks() bool { return !u.Off && !u.NoRelease }

// Newer says that a version newer than the server's own is out.
func (u Updates) Newer() bool { return u.Asks() && u.Newest.After(u.Own) }
