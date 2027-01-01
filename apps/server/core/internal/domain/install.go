package domain

import (
	"context"
	"io"
	"time"
)

// A newer version, fetched. Where what started the server can install a
// release's file, the server fetches that file from the update feed once it
// tells its owner of the version, holds it to its line of the signed list,
// and keeps it for whoever installs. The server installs nothing itself: it
// has the file ready, says so, and passes its owner's word on.
//
// The file is the project's by the list alone: its size and its SHA-256 are
// those of a line of a list that was held to a key the server was built
// with. Where it is fetched from proves nothing, and whoever answers in the
// feed's place, without a key, can give a server only a file it throws away.

const (
	// UpdateFileMost is the most bytes of a release's file a server fetches.
	// A list's line that says more is not fetched: a setup is some 35 MiB,
	// and a Mac's image some 40.
	UpdateFileMost = 256 << 20
	// UpdateFileWait is the most the fetch of one takes, from the name looked
	// up to its last byte.
	UpdateFileWait = 30 * time.Minute
	// UpdateFileAgain is how long after a fetch that kept nothing the file
	// is fetched again by itself.
	UpdateFileAgain = time.Hour
	// InstallQuiet is how long no device must have played from the server
	// before it has a newer version installed by itself, where its owner
	// switched that on.
	InstallQuiet = 30 * time.Minute
	// updateFiles is where the update feed has a release's files that a
	// server fetches, a folder a version.
	updateFiles = "releases"
)

// An Installer is what installs a newer version where the server runs: what
// started the server says which, and a server that was told of none fetches
// nothing.
type Installer string

const (
	// InstallerSetup is a release's setup for Windows, which is the app that
	// starts the server there.
	InstallerSetup Installer = "setup"
	// InstallerImage is a release's image for a Mac: the app in it, which
	// starts the server there, puts itself in the place of the one that runs.
	InstallerImage Installer = "image"
	// InstallerHand is the app on a Mac where it cannot put a newer one in
	// its own place: opened from its image, or in a folder its person cannot
	// change. Nothing is fetched for it, and the owner's page says why.
	InstallerHand Installer = "hand"
)

// InstalledBy is what installs a newer version of this server, and the
// processor it runs on as a release's files name one. The zero one is
// nothing: a server at a terminal, a package's service, a container.
type InstalledBy struct {
	Installer Installer
	Processor string
}

// ReadInstalledBy reads what the server was told installs it, on the system
// and the processor it runs on, each as Go names them. A word is taken only
// where a release has such a file for that system and processor, and the
// word of an app that installs by hand only on the system that app is for.
func ReadInstalledBy(given, system, processor string) (InstalledBy, bool) {
	if processor != "amd64" && processor != "arm64" {
		return InstalledBy{}, false
	}
	switch installer := Installer(given); {
	case installer == InstallerSetup && system == "windows":
		return InstalledBy{Installer: InstallerSetup, Processor: processor}, true
	case (installer == InstallerImage || installer == InstallerHand) && system == "darwin":
		return InstalledBy{Installer: installer, Processor: processor}, true
	}
	return InstalledBy{}, false
}

// Any says that something installs a newer version here.
func (by InstalledBy) Any() bool {
	return by.Installer == InstallerSetup || by.Installer == InstallerImage
}

// ByHand says that what started the server is an app that installs a newer
// version elsewhere and cannot here.
func (by InstalledBy) ByHand() bool { return by.Installer == InstallerHand }

// File is the name of the file of a release that is installed here, as the
// release's list has it; nothing where nothing installs. The server writes
// the name itself, from a version it read: no word of a list's or of the
// feed's is a file's name before it is equal to this one. A Mac's image is
// one for both of its processors.
func (by InstalledBy) File(version ReleaseVersion) string {
	if version.IsNone() {
		return ""
	}
	switch by.Installer {
	case InstallerSetup:
		return "ecran-server-" + version.String() + "-windows-" + by.Processor + "-setup.exe"
	case InstallerImage:
		return "ecran-server-" + version.String() + "-macos.dmg"
	}
	return ""
}

// UpdateFileAddress is where the update feed has a file of a release that a
// server fetches.
func UpdateFileAddress(version ReleaseVersion, name string) string {
	return "https://" + UpdatesHost + "/" + updateFiles + "/" + version.String() + "/" + name
}

// An UpdateFetch is when a server fetches the file of a newer version: by
// itself once it tells its owner of the version, or on its owner's press.
type UpdateFetch string

const (
	FetchItself UpdateFetch = "itself"
	FetchPress  UpdateFetch = "press"
)

// ReadUpdateFetch reads it as the records say it. Records written before a
// server fetched anything say nothing, which is by itself.
func ReadUpdateFetch(given string) (UpdateFetch, bool) {
	switch fetch := UpdateFetch(given); fetch {
	case "":
		return FetchItself, true
	case FetchItself, FetchPress:
		return fetch, true
	}
	return "", false
}

// FormUpdateFetch reads it as the page's form says it: a box that is
// ticked says its word, and one that is not says nothing.
func FormUpdateFetch(given string) (UpdateFetch, bool) {
	switch given {
	case "":
		return FetchPress, true
	case string(FetchItself):
		return FetchItself, true
	}
	return "", false
}

// An UpdateInstall is when a newer version whose file is kept is installed:
// on its owner's press alone, or by the server's own word too, once no
// device has played from it for InstallQuiet.
type UpdateInstall string

const (
	// InstallPress is the press alone, and is what saying nothing says: a
	// server installs nothing by itself until its owner switched that on.
	InstallPress UpdateInstall = ""
	// InstallItself is by itself too.
	InstallItself UpdateInstall = "itself"
)

// ReadUpdateInstall reads it as the records and the page's form say it: a
// box that is ticked says its word, and one that is not says nothing, which
// is also what records say that were written before a server installed
// anything by itself.
func ReadUpdateInstall(given string) (UpdateInstall, bool) {
	switch install := UpdateInstall(given); install {
	case InstallPress, InstallItself:
		return install, true
	}
	return InstallPress, false
}

// An InstallTry is the one time a server said by itself that a version be
// installed: which version, and when. It is kept, since the install ends
// the server: the one that starts after it, which is the newer version
// where the install was made and the same one where it was not, knows by
// it that the version was tried.
type InstallTry struct {
	Version ReleaseVersion
	At      time.Time
}

// IsNone says that nothing was tried.
func (t InstallTry) IsNone() bool { return t.Version.IsNone() }

// ReadInstallTry is a try as it is read back from where it is kept: a
// release's version, and a moment.
func ReadInstallTry(version string, at time.Time) (InstallTry, bool) {
	v, ok := ReadReleaseVersion(version)
	if !ok || v.IsNone() || at.IsZero() {
		return InstallTry{}, false
	}
	return InstallTry{Version: v, At: at}, true
}

// Quiet is how a server stands with its plays at a moment: whether one
// flows, and since when none has, which is the moment the last one ended,
// or the server's start where none was since. The zero one knows of no such
// moment, and is never long.
type Quiet struct {
	Plays bool
	Since time.Time
}

// Long says that no device has played for InstallQuiet, at a moment.
func (q Quiet) Long(now time.Time) bool {
	return !q.Plays && !q.Since.IsZero() && !now.Before(q.Since.Add(InstallQuiet))
}

// PlayCount is the count of plays, as what installs by itself asks it.
type PlayCount interface {
	// Quiet is how the server stands with its plays now.
	Quiet() Quiet
}

// ReadHeldFile is a file's line as it is read back from where it is kept
// with a held list: a name a list may have, a size a list may say, a hash.
func ReadHeldFile(name string, size int64, sha256 string) (ReleaseFile, bool) {
	if !isReleaseName(name) || !isReleaseHash(sha256) || size < 1 || size > releaseSizeMost {
		return ReleaseFile{}, false
	}
	return ReleaseFile{Name: name, Size: size, SHA256: sha256}, true
}

// IsNone says that this is no file.
func (f ReleaseFile) IsNone() bool { return f == ReleaseFile{} }

// Holds says that a file of this size and hash is the one this line of a
// list names.
func (f ReleaseFile) Holds(size int64, sha256 string) bool {
	return !f.IsNone() && size == f.Size && sha256 == f.SHA256
}

// FileInternet fetches a release's file from the update feed.
type FileInternet interface {
	// FetchInto is one GET as Internet's Fetch is one, held in everything
	// as that is, of an answer that is size bytes, written into `into` as
	// it comes: within UpdateFileWait, and never a byte more than size. It
	// answers the host's status; where that is not 200 nothing was written.
	// What goes wrong is one of the domain's sentences.
	FetchInto(ctx context.Context, approved []string, address string, size int64, into io.Writer) (status int, err error)
}

// UpdateFiles keeps the one file of a newer version that was fetched, in a
// folder of its own beside the records.
type UpdateFiles interface {
	// Write has fill write a file's bytes, under no name anything is run
	// by, and says how many they were and their SHA-256. What was written
	// before under no name is gone.
	Write(fill func(io.Writer) error) (size int64, sha256 string, err error)
	// Keep gives what was written its name, and takes every other file of
	// the folder away.
	Keep(name string) error
	// Kept is the size and the hash of the file kept under a name, read
	// anew from its bytes; false where there is none.
	Kept(name string) (size int64, sha256 string, ok bool)
	// Empty takes everything in the folder away.
	Empty() error
}
