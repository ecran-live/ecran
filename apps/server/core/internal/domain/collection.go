package domain

import (
	"errors"
	"fmt"
	"io"
	"path/filepath"
	"time"
)

// The collection is the films and episodes in the folders the server is
// given, by whoever starts it in a variable or by its owner at the page: the
// server plays them by itself, with no plugin. A file is
// known by the id the catalogue knows its title by, read from its name, from
// an NFO file beside it, or typed by the owner; nothing is asked on the
// internet. What a scan finds is held in memory and made again at every
// start; only what the owner typed is kept.
//
// A folder's files are the operator's own, but their names and their
// contents are somebody else's text: a name is drawn as text, a path never
// leaves its folder, and only a regular file is opened.

// CollectionName is the collection's name where a plugin's would be: in a
// version's reference, in the count of plays, and before its row's id. No
// plugin may be given it.
const CollectionName = "collection"

const (
	// MaxCollectionFolders is the most folders that are named, in the
	// variable or at the page.
	MaxCollectionFolders = 16
	// CollectionFolderMost is the most bytes of a folder's path as named.
	CollectionFolderMost = 512
	// FoldersListed is the most folders of one folder that the owner is
	// listed to walk into, and FolderEntriesMost the most entries read of a
	// folder to find them: a folder of a million files is read to there.
	FoldersListed     = 500
	FolderEntriesMost = 20_000
	// FolderNameMost is the most characters of a folder's name in that
	// list: a longer one is passed over.
	FolderNameMost = 255
	// CollectionDepth is how deep below its folder a file is looked for.
	CollectionDepth = 16
	// CollectionFilesMost is the most files taken of one folder, and
	// CollectionEntriesMost the most entries walked in it: a tree without
	// end is read to there and no further.
	CollectionFilesMost   = 200_000
	CollectionEntriesMost = 2_000_000
	// CollectionPathMost is the most characters of a file's path below its
	// folder that is drawn as one line.
	CollectionPathMost = 1024
	// NFOMost is the most bytes of an NFO file that is read: a larger one is
	// none.
	NFOMost = 64 << 10
	// HeadBytes is how much of a file's beginning names its container.
	HeadBytes = 4096
	// CollectionEvery is how often the folders are read, unless the operator
	// says otherwise; CollectionEveryLeast the most often they may be.
	CollectionEvery      = time.Hour
	CollectionEveryLeast = time.Minute
	// MaxMatches is the most ids the owner types that are kept.
	MaxMatches = 2000
	// TypedMost is the most bytes of what the owner types for an id.
	TypedMost = 300
	// UnknownShown is the most files without an id the page lists.
	UnknownShown = 500
)

// The collection's row: its titles, newest first.
const (
	CollectionRowID   = "new"
	CollectionRowName = "My collection"
)

// Seen is a file below a folder that may be a video: a regular file whose
// name ends as a video's, in no folder that is passed over.
type Seen struct {
	// Path is below the folder, a slash between two names.
	Path    string
	Bytes   int64
	Changed time.Time
}

// Found is a video of the collection, as a scan reads it.
type Found struct {
	// Folder is the folder as the operator named it.
	Folder string
	Seen
	// Asked is the film or the episode it is. Its IMDb id is empty where
	// none was found.
	Asked
	// Last is the last episode a file of several holds; Episode otherwise.
	Last int
	// Name and Year are read from its name, or from its series' folder's:
	// words to draw while the catalogue is asked for the rest.
	Name string
	Year int
	// Height and HDR are read from the release words in its name.
	Height int
	HDR    string
	// Key is what an id the owner types is kept against: the file, for a
	// film; its series' folder, for an episode.
	Key string
	// Said is the id its name or an NFO beside it gave, where one did.
	Said string
	// Typed says that the id is the owner's, and no name's.
	Typed bool
}

// Holds says whether a file is of what a device asked for. A question names
// an id always, so a file without one holds nothing.
func (f Found) Holds(asked Asked) bool {
	if f.Kind != asked.Kind || f.IMDb != asked.IMDb {
		return false
	}
	if f.Kind == Movie {
		return true
	}
	return f.Season == asked.Season && asked.Episode >= f.Episode && asked.Episode <= f.Last
}

// Match is an id the owner typed for a file, or for a series' folder.
type Match struct {
	Folder string
	// Path is the Key of what it is for, below the folder.
	Path string
	Title
	Since time.Time
}

// ReadFolder is a folder as it is named for the collection: a whole path on
// this system, one line of text that is drawn as it is, within its bounds.
// What it gives is the path made plain ("a/../b" is "b"); whether there is
// such a folder is not looked at here.
func ReadFolder(given string) (string, error) {
	if given == "" || len(given) > CollectionFolderMost || !filepath.IsAbs(given) {
		return "", ErrNotAFolder
	}
	folder := filepath.Clean(given)
	if drawn, ok := ReadLine(folder, CollectionFolderMost); !ok || drawn != folder {
		return "", ErrNotAFolder
	}
	return folder, nil
}

// NamedFolder is a folder of the collection that the owner named at the
// page, as it is kept.
type NamedFolder struct {
	Folder string
	Since  time.Time
}

// FolderRecords is where the folders the owner named at the page are kept.
type FolderRecords interface {
	// Folders are all of them, the first named first.
	Folders() []NamedFolder
	// KeepFolder keeps one more. ErrFolderNamed for one that is kept
	// already, ErrTooManyFolders at MaxCollectionFolders.
	KeepFolder(NamedFolder) error
	// ForgetFolder takes one out. ErrNoSuchFolder where it is not kept.
	ForgetFolder(folder string) error
}

// PlaceKind is what a place a walk begins at is.
type PlaceKind string

const (
	// PlaceHome is the home of the account the server runs as.
	PlaceHome PlaceKind = "home"
	// PlaceDrive is a drive, and PlaceDrives a folder the system puts the
	// drives in.
	PlaceDrive  PlaceKind = "drive"
	PlaceDrives PlaceKind = "drives"
	// PlaceRoot is the root of the machine's folders.
	PlaceRoot PlaceKind = "root"
)

// Place is a folder a walk through the machine's folders begins at.
type Place struct {
	Kind   PlaceKind
	Folder string
}

// Listed are the folders in a folder, for the owner to walk into: their
// names, never a file's.
type Listed struct {
	// Names are the folders' names, in the order of the alphabet, at most
	// FoldersListed of them.
	Names []string
	// More is how many more folders there are than are listed, as far as
	// the folder was read.
	More int
	// NotText is how many were passed over for a name that is not text.
	NotText int
}

// Places is how the server looks at the folders of the machine it runs on,
// for its owner to name one of them: folders' names alone, a folder at a
// time, each within bounds. Nothing hidden is listed and no link is.
type Places interface {
	// Begin is where a walk begins: the home, the drives, the root.
	Begin() []Place
	// Below are the folders in a folder. ErrFolderNotThere where it is no
	// folder the server can open.
	Below(folder string) (Listed, error)
	// Within says whether a folder is another one, or stands inside it,
	// whatever links or spellings lead to either.
	Within(folder, other string) bool
}

// Folders is how the server reads the folders of the collection: each
// through itself alone, so that no path, no link and no name leads out of
// it, and nothing is opened that is not a regular file.
type Folders interface {
	// Walk is every file below a folder that may be a video. ErrFolderCut,
	// with the files read so far: the folder is past the collection's
	// bounds. ErrFolderUnread: the folder is not there, cannot be read
	// whole, or holds nothing (ErrFolderEmpty: an unplugged drive's mount
	// point is an empty folder).
	Walk(folder string) ([]Seen, error)
	// Small is a small file below a folder, whole: an NFO. ErrNoSuchFile
	// where there is no regular file there, or one larger than most.
	Small(folder, path string, most int) ([]byte, error)
	// Open is a file below a folder, to play.
	Open(folder, path string) (PlayFile, error)
}

// PlayFile is a file of the collection, opened to be played.
type PlayFile interface {
	io.ReaderAt
	io.Closer
	// Size is its size when it was opened.
	Size() int64
}

// emptyFolder is ErrFolderEmpty: a way a folder is unread, said as what was
// seen of it.
type emptyFolder struct{}

func (emptyFolder) Error() string {
	return "the folder holds nothing, which is also how a drive that is not mounted looks"
}

func (emptyFolder) Is(target error) bool { return target == ErrFolderUnread }

// MatchRecords is where the ids the owner typed are kept.
type MatchRecords interface {
	// Matches are all of them, the first typed first.
	Matches() []Match
	// KeepMatch keeps one, in the place of one for the same folder and
	// path. ErrTooManyMatches at MaxMatches.
	KeepMatch(Match) error
	// ForgetMatch takes one out. ErrNoSuchMatch where there is none.
	ForgetMatch(folder, path string) error
}

var (
	// ErrNotAFolder: what was given is not a folder's whole path.
	ErrNotAFolder = fmt.Errorf("that is not the whole path of a folder: it begins at the machine's root or at a drive (a ~ for the home folder is not read), is one line, and has at most %d bytes", CollectionFolderMost)
	// ErrFolderNotThere: there is no such folder, or the server cannot open
	// it.
	ErrFolderNotThere = errors.New("there is no such folder on the server's machine, or the server is not let into it")
	// ErrFolderNamed: the folder is one of the collection's already.
	ErrFolderNamed = errors.New("that folder is one of the collection's already")
	// ErrFolderNested: the folder stands in one of the collection's, or
	// holds one: its files would be read twice.
	ErrFolderNested = errors.New("that folder is inside one of the collection's, or holds one: its files would be listed twice")
	// ErrTooManyFolders: the collection has no more folders than
	// MaxCollectionFolders.
	ErrTooManyFolders = fmt.Errorf("the collection has at most %d folders: remove one first", MaxCollectionFolders)
	// ErrNoSuchFolder: no folder of that path was named at the page.
	ErrNoSuchFolder = errors.New("no such folder was named here")
	// ErrFolderIsRecords: the folder is where the server keeps its records,
	// or inside it.
	ErrFolderIsRecords = errors.New("that is the folder the server keeps its own records in: name another")
	// ErrFoldersRuled: the folders were named in a variable when the server
	// was started, and the page names none.
	ErrFoldersRuled = errors.New("the collection's folders were named when the server was started, and are not changed here")
	// ErrFolderUnread: a folder of the collection could not be read whole.
	ErrFolderUnread = errors.New("the folder could not be read")
	// ErrFolderEmpty: a folder holds nothing at all. It is unread, as
	// ErrFolderUnread is: a drive that is not mounted leaves its mount point
	// empty, and that is no folder whose films all went.
	ErrFolderEmpty error = emptyFolder{}
	// ErrFolderCut: a folder holds more than the collection's bounds, and
	// was read to them and no further.
	ErrFolderCut = fmt.Errorf("the folder holds more than %d files or %d entries, or is deeper than %d folders, and was read to there",
		CollectionFilesMost, CollectionEntriesMost, CollectionDepth)
	// ErrNoSuchFile: no file of the collection is there.
	ErrNoSuchFile = errors.New("there is no such file in the collection")
	// ErrNotAFilm: a file's first bytes are no film's container.
	ErrNotAFilm = errors.New("the file's first bytes are not a film's")
	// ErrNotAnID: what was typed holds no IMDb id, or more than one.
	ErrNotAnID = errors.New("that is not an IMDb id or an IMDb address")
	// ErrNoSuchMatch: no id was typed for that.
	ErrNoSuchMatch = errors.New("no id was typed for that")
	// ErrCollectionsName: a plugin may not be named as the collection is.
	ErrCollectionsName = fmt.Errorf("%q is the collection's own name, and no plugin's", CollectionName)
	// ErrTooManyMatches: the server keeps no more typed ids than MaxMatches.
	ErrTooManyMatches = fmt.Errorf("the server keeps at most %d typed ids: forget one first", MaxMatches)
)
