package records

import (
	"crypto/sha256"
	"encoding/hex"
	"io"
	"os"
	"sync"
)

// The file of a newer version that the server fetched is no record: it is
// kept in a folder of its own beside the records, one file at the most, and
// all of it may be thrown away, since the update feed can be asked again.
//
// A file is written under a name nothing is run by, and is given its own
// name only by whoever held its bytes to a line of a signed list. That name
// is a release's own for the file, which the domain wrote itself from a
// version: the folder is opened as a root, so that no name leads out of it
// whatever it is.

const (
	updatesFolder = "updates"
	// updateComing is the name a file is written under while it comes, and
	// until it was held.
	updateComing = "coming" + newInfix + "file"
)

// Updates keeps the file of a newer version.
type Updates struct {
	dir string
	mu  sync.Mutex
}

// Updates is where the file of a newer version is kept: the folder
// "updates" in the records' folder. It is made when a file is first
// written.
func (f *File) Updates() *Updates {
	return &Updates{dir: f.dir + string(os.PathSeparator) + updatesFolder}
}

// root opens the folder, and makes it first where it is to be written to.
func (u *Updates) root(makeIt bool) (*os.Root, error) {
	if makeIt {
		if err := os.MkdirAll(u.dir, 0o700); err != nil {
			return nil, err
		}
	}
	return os.OpenRoot(u.dir)
}

// Write has fill write a file's bytes under the name of a file that comes,
// and says how many they were and their SHA-256. A file that came before
// and was given no name is written over.
func (u *Updates) Write(fill func(io.Writer) error) (int64, string, error) {
	u.mu.Lock()
	defer u.mu.Unlock()
	root, err := u.root(true)
	if err != nil {
		return 0, "", err
	}
	defer root.Close()
	file, err := root.OpenFile(updateComing, os.O_WRONLY|os.O_CREATE|os.O_TRUNC, 0o700)
	if err != nil {
		return 0, "", err
	}
	sum := sha256.New()
	counted := &counting{to: io.MultiWriter(file, sum)}
	err = fill(counted)
	if closed := file.Close(); err == nil {
		err = closed
	}
	if err != nil {
		root.Remove(updateComing)
		return 0, "", err
	}
	return counted.n, hex.EncodeToString(sum.Sum(nil)), nil
}

type counting struct {
	to io.Writer
	n  int64
}

func (c *counting) Write(p []byte) (int, error) {
	n, err := c.to.Write(p)
	c.n += int64(n)
	return n, err
}

// Keep gives the file that came its name, and takes every other file of the
// folder away: there is one file at the most.
func (u *Updates) Keep(name string) error {
	u.mu.Lock()
	defer u.mu.Unlock()
	root, err := u.root(false)
	if err != nil {
		return err
	}
	defer root.Close()
	// Windows puts no file in the place of one that is there.
	root.Remove(name)
	if err := root.Rename(updateComing, name); err != nil {
		return err
	}
	u.without(root, name)
	return nil
}

// Kept is the size and the hash of the file kept under a name, read anew
// from its bytes: what stands there now, whatever was written once.
func (u *Updates) Kept(name string) (int64, string, bool) {
	u.mu.Lock()
	defer u.mu.Unlock()
	root, err := u.root(false)
	if err != nil {
		return 0, "", false
	}
	defer root.Close()
	file, err := root.Open(name)
	if err != nil {
		return 0, "", false
	}
	defer file.Close()
	sum := sha256.New()
	size, err := io.Copy(sum, file)
	if err != nil {
		return 0, "", false
	}
	return size, hex.EncodeToString(sum.Sum(nil)), true
}

// Empty takes everything in the folder away. A folder that is not there is
// empty already.
func (u *Updates) Empty() error {
	u.mu.Lock()
	defer u.mu.Unlock()
	root, err := u.root(false)
	if os.IsNotExist(err) {
		return nil
	}
	if err != nil {
		return err
	}
	defer root.Close()
	return u.without(root, "")
}

// without takes away every file of the folder but the one named. A folder
// inside it is nobody's of the server's, and is left as it is.
func (u *Updates) without(root *os.Root, keep string) error {
	folder, err := root.Open(".")
	if err != nil {
		return err
	}
	entries, err := folder.ReadDir(-1)
	folder.Close()
	var first error
	for _, entry := range entries {
		if entry.Name() == keep || entry.IsDir() {
			continue
		}
		if gone := root.Remove(entry.Name()); gone != nil && first == nil {
			first = gone
		}
	}
	if first == nil {
		first = err
	}
	return first
}
