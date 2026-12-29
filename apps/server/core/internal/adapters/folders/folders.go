// Package folders reads the collection's folders.
//
// Each is read through os.Root alone: no path, no link and no name leads out
// of it, a link that points out of it is not followed, and one is not walked
// into. A file is opened without waiting and kept only where it is a regular
// file, so that a FIFO named as a film holds nothing up. Nothing is written
// into a folder.
package folders

import (
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"strings"

	"ecran.live/server/internal/domain"
)

// Folders reads the folders on this machine's disks, within bounds.
type Folders struct {
	files, entries, depth int
}

// New is the folders' reader, within the collection's bounds.
func New() Folders {
	return Folders{files: domain.CollectionFilesMost, entries: domain.CollectionEntriesMost, depth: domain.CollectionDepth}
}

// errEnough stops a walk at the collection's bounds.
var errEnough = errors.New("enough")

// Walk is every file below a folder that may be a video: a regular file
// whose name ends as a video's, in no folder that is passed over, within
// the collection's bounds.
func (f Folders) Walk(folder string) ([]domain.Seen, error) {
	root, err := os.OpenRoot(folder)
	if err != nil {
		return nil, fmt.Errorf("%w: %v", domain.ErrFolderUnread, err)
	}
	defer root.Close()
	top, err := fs.ReadDir(root.FS(), ".")
	if err != nil {
		return nil, fmt.Errorf("%w: %v", domain.ErrFolderUnread, err)
	}
	if len(top) == 0 {
		// A drive that is not mounted leaves its mount point empty: that is
		// no folder whose files all went.
		return nil, domain.ErrFolderEmpty
	}
	var seen []domain.Seen
	entries, cut := 0, false
	err = fs.WalkDir(root.FS(), ".", func(at string, entry fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if at == "." {
			return nil
		}
		if entries++; entries > f.entries {
			cut = true
			return errEnough
		}
		if domain.Passed(entry.Name(), entry.IsDir()) {
			if entry.IsDir() {
				return fs.SkipDir
			}
			return nil
		}
		if entry.IsDir() {
			if strings.Count(at, "/")+1 >= f.depth {
				cut = true
				return fs.SkipDir
			}
			return nil
		}
		// A link, a FIFO, a device or a socket is no film: only a regular
		// file is taken, by what the folder's listing says it is.
		if !entry.Type().IsRegular() || !domain.IsVideoName(entry.Name()) {
			return nil
		}
		info, err := entry.Info()
		if err != nil {
			return err
		}
		if len(seen) == f.files {
			cut = true
			return errEnough
		}
		seen = append(seen, domain.Seen{Path: at, Bytes: info.Size(), Changed: info.ModTime().UTC()})
		return nil
	})
	if err != nil && !errors.Is(err, errEnough) {
		// Part of a folder that could not be read is not files that went.
		return nil, fmt.Errorf("%w: %v", domain.ErrFolderUnread, err)
	}
	if cut {
		return seen, domain.ErrFolderCut
	}
	return seen, nil
}

// Small is a small file below a folder, whole: an NFO.
func (Folders) Small(folder, at string, most int) ([]byte, error) {
	file, err := open(folder, at)
	if err != nil {
		return nil, err
	}
	defer file.Close()
	data, err := io.ReadAll(io.LimitReader(file.File, int64(most)+1))
	if err != nil || len(data) > most {
		return nil, domain.ErrNoSuchFile
	}
	return data, nil
}

// Open is a file below a folder, to play.
func (Folders) Open(folder, at string) (domain.PlayFile, error) {
	return open(folder, at)
}

// file is a regular file of a folder, open.
type file struct {
	*os.File
	size int64
}

func (f file) Size() int64 { return f.size }

// open opens a regular file below a folder, through the folder alone: a
// path that leaves it, by a "..", a link or a name, opens nothing. It is
// opened without waiting, so that a FIFO put in a film's place is found to
// be one rather than waited on.
func open(folder, at string) (file, error) {
	root, err := os.OpenRoot(folder)
	if err != nil {
		return file{}, domain.ErrNoSuchFile
	}
	defer root.Close()
	opened, err := openNow(root, at)
	if err != nil {
		return file{}, domain.ErrNoSuchFile
	}
	info, err := opened.Stat()
	if err != nil || !info.Mode().IsRegular() {
		opened.Close()
		return file{}, domain.ErrNoSuchFile
	}
	return file{File: opened, size: info.Size()}, nil
}
