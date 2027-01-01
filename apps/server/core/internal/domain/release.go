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
// list is what is signed, by a key of the project's, so a program is the
// project's when its hash is in a list that is signed. Whoever builds the
// same commit gets the same list, byte for byte.
//
// A release is stable or a beta, by the shape of its version alone. A list
// says the lowest safe version besides: every version below it has a fault
// of security that a newer one mends.
//
// A server that is itself a release asks the update feed once a day for the
// newest list of what it follows, holds it to the keys it was built with,
// and tells its owner when the list's version is above its own, and loudly
// when its own is below the lowest safe one. It installs nothing itself:
// where what started it can, it has the newer version's file ready
// (install.go).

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

	// UpdatesHost is the update feed: the one host the server asks whether a
	// newer version is out.
	UpdatesHost = "updates.ecran.live"
	// UpdatesMost is the most bytes of an answer that are looked at: a list
	// of every file and its signature are some 8 KiB.
	UpdatesMost = 16 << 10
	// UpdatesUserAgent is what the ask says it is: that an Ecran server
	// asks, and where to read what that is. Never the server's version: the
	// feed is told nothing of the server that asks.
	UpdatesUserAgent = "Ecran-server (https://ecran.live)"
	// UpdatesFirst is how long after its start a server first asks,
	// UpdatesEvery how long after an answer it could hold, and UpdatesAgain
	// how long after one it could not.
	UpdatesFirst = time.Minute
	UpdatesEvery = 24 * time.Hour
	UpdatesAgain = time.Hour
	// UpdatesApart is the least time between two asks, whoever wants the
	// second: a button on a page is pressed as often as a browser likes.
	UpdatesApart = time.Minute

	// releaseHead is a list's first line: what it is, and the version of
	// how it is written.
	releaseHead = "ecran-release 1"
	// releaseSignature is the line a list's signature begins with, in the
	// file the feed gives: OpenSSH's own.
	releaseSignature = "-----BEGIN SSH SIGNATURE-----\n"
	// releaseBeta is what stands between a beta's three numbers and its
	// own: the one word a version has.
	releaseBeta = "-beta."
)

// An UpdateChannel is which releases a server follows: the stable ones, or
// the betas too. It is also the kind a release is, by its version's shape.
type UpdateChannel string

const (
	ChannelStable UpdateChannel = "stable"
	ChannelBeta   UpdateChannel = "beta"
)

// ReadUpdateChannel reads a channel as a form or the records say it.
func ReadUpdateChannel(given string) (UpdateChannel, bool) {
	switch channel := UpdateChannel(given); channel {
	case ChannelStable, ChannelBeta:
		return channel, true
	}
	return "", false
}

// UpdatesAddress is where the update feed has the newest list of a kind,
// its signature's lines after it.
func UpdatesAddress(kind UpdateChannel) string {
	return "https://" + UpdatesHost + "/" + string(kind) + ".txt"
}

// An UpdateCheck is what a server's owner wants to be told of: every newer
// release, those alone that mend a fault of security in the version that
// runs, or nothing, and then nobody is asked.
type UpdateCheck string

const (
	CheckAll      UpdateCheck = "all"
	CheckSecurity UpdateCheck = "security"
	CheckOff      UpdateCheck = "off"
)

// ReadUpdateCheck reads a check as a form or the records say it.
func ReadUpdateCheck(given string) (UpdateCheck, bool) {
	switch check := UpdateCheck(given); check {
	case CheckAll, CheckSecurity, CheckOff:
		return check, true
	}
	return "", false
}

// A ReleaseVersion is the version of a release: three numbers, and of a
// beta its own number after them, from 1. Beta is 0 for a stable release.
type ReleaseVersion struct{ Major, Minor, Patch, Beta int }

// ReadReleaseVersion reads a version as it is written, "0.1.0" or
// "0.1.0-beta.2": three numbers of at most five digits, a dot between two,
// none with a zero before it; and of a beta "-beta." and a number from 1,
// written the same way. No other word is a version's. 0.0.0 is the version
// of no release, and has no beta.
func ReadReleaseVersion(given string) (ReleaseVersion, bool) {
	numbers, beta, isBeta := strings.Cut(given, releaseBeta)
	parts := strings.Split(numbers, ".")
	if len(parts) != 3 {
		return ReleaseVersion{}, false
	}
	var read [4]int
	if isBeta {
		parts = append(parts, beta)
	}
	for i, part := range parts {
		n, ok := releaseNumber(part)
		if !ok {
			return ReleaseVersion{}, false
		}
		read[i] = n
	}
	version := ReleaseVersion{read[0], read[1], read[2], read[3]}
	if isBeta && (version.Beta == 0 || version.Major+version.Minor+version.Patch == 0) {
		return ReleaseVersion{}, false
	}
	return version, true
}

func releaseNumber(part string) (int, bool) {
	if len(part) == 0 || len(part) > 5 || (len(part) > 1 && part[0] == '0') {
		return 0, false
	}
	n := 0
	for _, digit := range []byte(part) {
		if digit < '0' || digit > '9' {
			return 0, false
		}
		n = n*10 + int(digit-'0')
	}
	return n, true
}

func (v ReleaseVersion) String() string {
	if v.Beta > 0 {
		return fmt.Sprintf("%d.%d.%d%s%d", v.Major, v.Minor, v.Patch, releaseBeta, v.Beta)
	}
	return fmt.Sprintf("%d.%d.%d", v.Major, v.Minor, v.Patch)
}

// IsNone says that this is the version of no release: what a server built
// from the repository says it is.
func (v ReleaseVersion) IsNone() bool { return v == ReleaseVersion{} }

// IsBeta says that this is a beta's version.
func (v ReleaseVersion) IsBeta() bool { return v.Beta > 0 }

// Kind is the kind of release a version is of, which is the channel it is
// released on.
func (v ReleaseVersion) Kind() UpdateChannel {
	if v.IsBeta() {
		return ChannelBeta
	}
	return ChannelStable
}

// After says that this version is a newer one than the other: by the three
// numbers, and where they are the same a beta is before its stable release
// and after the betas of a lower number.
func (v ReleaseVersion) After(other ReleaseVersion) bool {
	if v.Major != other.Major {
		return v.Major > other.Major
	}
	if v.Minor != other.Minor {
		return v.Minor > other.Minor
	}
	if v.Patch != other.Patch {
		return v.Patch > other.Patch
	}
	if v.Beta == other.Beta {
		return false
	}
	if v.Beta == 0 || other.Beta == 0 {
		return v.Beta == 0
	}
	return v.Beta > other.Beta
}

// A Release is a release's list, as it was read.
type Release struct {
	Version ReleaseVersion
	// Day is the day of the commit the release was built from, in UTC.
	Day time.Time
	// Safe is the lowest safe version: every version of the list's kind
	// below it has a fault of security that a newer one mends.
	Safe  ReleaseVersion
	Files []ReleaseFile
}

// Held is what a server keeps of a list it held: enough to tell its owner
// of it again after a start, and to take no older one in its place. Where a
// file of the release is installed here, by the name given, its line is
// kept too: the one line of the list that the server fetches by.
func (r Release) Held(installed string) HeldRelease {
	held := HeldRelease{Version: r.Version, Day: r.Day, Safe: r.Safe}
	for _, file := range r.Files {
		if installed != "" && file.Name == installed {
			held.File = file
		}
	}
	return held
}

// A HeldRelease is the newest list of a kind a server held, as it is kept:
// of its files the one that is installed where the server runs, and no
// other. The zero one is none.
type HeldRelease struct {
	Version ReleaseVersion
	Day     time.Time
	Safe    ReleaseVersion
	// File is the line of the file that is installed here; none where
	// nothing installs a newer version, or the list names no such file.
	File ReleaseFile
}

// With is the held list with this file's line, as both are read back from
// where they are kept.
func (h HeldRelease) With(file ReleaseFile) HeldRelease {
	h.File = file
	return h
}

// IsNone says that no list of the kind was held.
func (h HeldRelease) IsNone() bool { return h.Version.IsNone() }

// ReadHeldRelease is a held list as it is read back from where it is kept:
// of the kind it is kept as, and with a lowest safe version a list may say.
func ReadHeldRelease(kind UpdateChannel, version, safe string, day time.Time) (HeldRelease, bool) {
	v, isVersion := ReadReleaseVersion(version)
	s, isSafe := ReadReleaseVersion(safe)
	if !isVersion || !isSafe || v.IsNone() || v.Kind() != kind || !safeOf(v, s) {
		return HeldRelease{}, false
	}
	return HeldRelease{Version: v, Day: day, Safe: s}, true
}

// safeOf says that a list of a version may say this lowest safe version:
// one that is a release's, not above the list's own, and of a stable list a
// stable one, since a stable release is held to no beta's number.
func safeOf(version, safe ReleaseVersion) bool {
	return !safe.IsNone() && !safe.After(version) && (version.IsBeta() || !safe.IsBeta())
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
//	safe 0.1.0
//	<the SHA-256, 64 characters>  <the size in bytes>  <the file's name>
//
// Every line ended by a line feed, two spaces between a file's three; at
// least one file and at most ReleaseFilesMost, their names in order and none
// twice. A name is small letters, digits, dots and dashes. The lowest safe
// version is not above the list's own, and a stable list's is no beta.
// Anything else is ErrNotARelease: each part is read so strictly that a
// list is plain ASCII and of some 12 KiB at the most, without either being
// looked for.
func ReadRelease(text []byte) (Release, error) {
	if len(text) == 0 || text[len(text)-1] != '\n' {
		return Release{}, ErrNotARelease
	}
	lines := strings.Split(string(text[:len(text)-1]), "\n")
	if len(lines) < 5 || len(lines) > 4+ReleaseFilesMost || lines[0] != releaseHead {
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
	written, isSafe := strings.CutPrefix(lines[3], "safe ")
	safe, ok := ReadReleaseVersion(written)
	if !isSafe || !ok || !safeOf(version, safe) {
		return Release{}, ErrNotARelease
	}
	release.Safe = safe
	for _, line := range lines[4:] {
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

// SplitSigned takes apart what the update feed gives: a list, and after it
// the lines of its signature. Neither is read here.
func SplitSigned(answer []byte) (list, signature []byte, ok bool) {
	at := bytes.Index(answer, []byte("\n"+releaseSignature))
	if at < 0 {
		return nil, nil, false
	}
	return answer[:at+1], answer[at+1:], true
}

// An UpdateChoice is what a server's owner chose at the page: what to be
// told of, which releases to follow, and whether the file of a newer
// version is fetched by itself.
type UpdateChoice struct {
	Check   UpdateCheck
	Channel UpdateChannel
	Fetch   UpdateFetch
	// Install is whether a version that was fetched is installed by the
	// server's own word too.
	Install UpdateInstall
}

// UpdateRecords keeps what the owner chose of the updates, the newest list
// of each kind the server held, and the version it had installed by itself.
type UpdateRecords interface {
	// UpdateTried is the version the server last said by itself be
	// installed, and when; the zero one where it never did.
	UpdateTried() InstallTry
	// KeepUpdateTried keeps it, in the place of the one before.
	KeepUpdateTried(try InstallTry) error
	// UpdateChoice is what the owner chose, and whether they chose.
	UpdateChoice() (UpdateChoice, bool)
	// KeepUpdateChoice keeps a choice, in the place of the one before.
	KeepUpdateChoice(choice UpdateChoice, since time.Time) error
	// UpdatesHeld is the newest list of each kind that was held; the zero
	// one where none was.
	UpdatesHeld() (stable, beta HeldRelease)
	// KeepUpdatesHeld keeps them, in the place of those before.
	KeepUpdatesHeld(stable, beta HeldRelease) error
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
	// Check is what the owner wants to be told of, and Channel which
	// releases the server follows; Chosen where the owner said either, and
	// not the server by itself.
	Check   UpdateCheck
	Channel UpdateChannel
	Chosen  bool
	// Asked is when the update feed was last asked, and Heard when an ask
	// last ended with nothing amiss; each is zero where that was never.
	Asked, Heard time.Time
	// Asking: an ask is on its way.
	Asking bool
	// Why is why the last ask held nothing, one of the domain's sentences;
	// nil where nothing was amiss, or it was not made.
	Why error
	// Given are the versions of the lists the last ask was given, the
	// stable one first.
	Given []ReleaseVersion
	// Newest is the newest version of what the server follows that a held
	// list named, and Day that release's day.
	Newest ReleaseVersion
	Day    time.Time
	// Safe is the lowest safe version the server is held to, and Mends,
	// where its own is below that, the version that mends it.
	Safe, Mends ReleaseVersion

	// Installs: what started the server installs a newer version, so the
	// server fetches a release's file for it.
	Installs bool
	// ByHand: what started the server installs a newer version elsewhere
	// and cannot where it is, so nothing is fetched, and the page says why.
	ByHand bool
	// Fetch is when the file is fetched: by itself, or on the owner's press.
	Fetch UpdateFetch
	// File is the line of the file that is to be had: that of the version
	// the owner is told of, where something installs it here; none else.
	File ReleaseFile
	// Fetching is the version whose file is being fetched now, and Fetched
	// the one whose file is kept and held to its line; FetchWhy is why the
	// last fetch kept nothing, one of the domain's sentences.
	Fetching, Fetched ReleaseVersion
	FetchWhy          error
	// Installing is the version the owner asked to have installed, and
	// InstallAsked when.
	Installing   ReleaseVersion
	InstallAsked time.Time
	// Install is whether the server says that word by itself too, and Tried
	// the version it last said it of by itself, and when: a version is
	// tried once by itself.
	Install UpdateInstall
	Tried   InstallTry
}

// ByItself says that the server has the fetched version installed by its
// own word at a moment: its owner switched that on, the version's file is
// kept and held, no device has played for InstallQuiet, the version was not
// tried by itself before, and the word was not said within the time two of
// them are apart.
func (u Updates) ByItself(now time.Time, quiet Quiet) bool {
	return u.Ready() && u.Install == InstallItself && u.Tried.Version != u.Fetched && quiet.Long(now) &&
		(u.InstallAsked.IsZero() || !now.Before(u.InstallAsked.Add(UpdatesApart)))
}

// InstalledItself says that the version that runs is one the server had
// installed by itself.
func (u Updates) InstalledItself() bool {
	return !u.Own.IsNone() && !u.Tried.IsNone() && u.Tried.Version == u.Own
}

// TriedItself says that the version that can be installed is one the
// server said by itself be installed, and still does not run: it is not
// tried by itself again.
func (u Updates) TriedItself() bool {
	return u.Ready() && !u.Tried.IsNone() && u.Tried.Version == u.Fetched
}

// CouldAsk says that the server may ask the update feed at all: whatever its
// owner chooses at the page, it is a release, and nobody who started it
// switched the asking off.
func (u Updates) CouldAsk() bool { return !u.Off && !u.NoRelease }

// Asks says that the server asks the update feed.
func (u Updates) Asks() bool { return u.CouldAsk() && u.Check != CheckOff }

// AsksBeta says that the server asks for the newest beta too: where it
// follows betas, and where it runs one, whatever it follows, since a beta's
// fault is said by a beta's list.
func (u Updates) AsksBeta() bool {
	return u.Asks() && (u.Channel == ChannelBeta || u.Own.IsBeta())
}

// Newer says that a version newer than the server's own is out, of those it
// follows.
func (u Updates) Newer() bool { return u.Asks() && u.Newest.After(u.Own) }

// Unsafe says that the server's own version is below the lowest safe one.
func (u Updates) Unsafe() bool { return u.Asks() && u.Safe.After(u.Own) }

// Tells says that the owner is told of a version: a newer one where they
// want to hear of every release, and one that mends their own whatever they
// chose but to hear nothing.
func (u Updates) Tells() bool {
	return u.Unsafe() || (u.Check == CheckAll && u.Newer())
}

// Told is the version the owner is told of, where Tells: the one that mends
// their own, or else the newest.
func (u Updates) Told() ReleaseVersion {
	if u.Unsafe() {
		return u.Mends
	}
	return u.Newest
}

// ToFetch is the version whose file the server is to have and has not:
// the one its owner is told of, where something installs it here.
func (u Updates) ToFetch() (ReleaseVersion, bool) {
	if !u.Installs || u.File.IsNone() || !u.Tells() || u.Fetched == u.Told() {
		return ReleaseVersion{}, false
	}
	return u.Told(), true
}

// Ready says that the file of the version the owner is told of is kept,
// held to its line, and can be installed.
func (u Updates) Ready() bool {
	return u.Installs && u.Tells() && !u.Fetched.IsNone() && u.Fetched == u.Told()
}

// Hearing is how the server stands once it holds these lists, the newest of
// each kind: the zero one where it holds none.
//
// It follows the stable releases, and the betas too where its owner chose
// them: the newest is the higher of the two then, so a stable release
// overtakes a beta without anybody copying one list into the other's place.
//
// It is held to the lowest safe version of the kind it runs. A server that
// runs a stable release is held to the stable list's, and never to a
// beta's: a fault that was only ever in a beta is not its own. One that
// runs a beta is held to the beta list's and the stable's both.
func (u Updates) Hearing(stable, beta HeldRelease) Updates {
	newest, mends := stable, stable
	if u.Channel == ChannelBeta && beta.Version.After(newest.Version) {
		newest = beta
	}
	u.Newest, u.Day = newest.Version, newest.Day
	u.Safe = stable.Safe
	if u.Own.IsBeta() {
		if beta.Safe.After(u.Safe) {
			u.Safe = beta.Safe
		}
		if beta.Version.After(mends.Version) {
			mends = beta
		}
	}
	u.Mends = ReleaseVersion{}
	if u.Safe.After(u.Own) {
		u.Mends = mends.Version
	}
	// The file to be had is that of the version the owner is told of, from
	// the list that names that version: of no other version, and none where
	// the owner is told of nothing.
	u.File = ReleaseFile{}
	if u.Installs && u.Tells() {
		for _, held := range []HeldRelease{stable, beta} {
			if held.Version == u.Told() {
				u.File = held.File
			}
		}
	}
	return u
}
