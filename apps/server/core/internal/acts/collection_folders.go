package acts

import (
	"path/filepath"
	"slices"

	"ecran.live/server/internal/domain"
)

// The owner's acts on the collection's folders: one named at the page, one
// removed, and the machine's folders walked to find one.
//
// Naming a folder widens the server: its films are played to every device
// that sees the collection. So it takes the password, given with the folder
// itself. The walk shows the names of the machine's folders, and is shown
// only to who gave the password a moment ago. Removing a folder narrows the
// server, and a sign-in is enough.
//
// Where the folders were named in a variable, none of this is done: the
// variable rules, and the page says so.

// AddFolder names a folder of the collection, on the password given with
// it, keeps it, and has the folders read at once. It answers the folder as
// it is kept.
func (c *Collection) AddFolder(token, password string, from domain.From, given string) (string, error) {
	if err := c.owner.Confirm(token, password, from); err != nil {
		return "", err
	}
	if c.fixed() {
		return "", domain.ErrFoldersRuled
	}
	folder, err := domain.ReadFolder(given)
	if err != nil {
		return "", err
	}
	if _, err := c.from.Places.Below(folder); err != nil {
		return "", domain.ErrFolderNotThere
	}
	if err := c.mayBe(folder); err != nil {
		return "", err
	}
	// The collection's versions are sealed under the server's secret, and
	// there may be no plugin to have made it.
	if c.from.Ready != nil {
		if err := c.from.Ready(); err != nil {
			return "", err
		}
	}
	if err := c.from.Kept.KeepFolder(domain.NamedFolder{Folder: folder, Since: c.clock.Now()}); err != nil {
		return "", err
	}
	c.mu.Lock()
	c.read = append(c.read, FolderRead{Folder: folder})
	c.reads++
	c.mu.Unlock()
	go func() {
		c.reading.Lock()
		defer c.reading.Unlock()
		c.readAll()
	}()
	return folder, nil
}

// mayBe says why a folder cannot be one of the collection's as things
// stand, or nil: it is not where the server keeps its records, and neither
// is, holds nor stands in a folder that is one already, whose files would
// then be listed twice.
func (c *Collection) mayBe(folder string) error {
	if c.from.Places.Within(folder, c.from.Records) {
		return domain.ErrFolderIsRecords
	}
	folders := c.Folders()
	if len(folders) >= domain.MaxCollectionFolders {
		return domain.ErrTooManyFolders
	}
	for _, other := range folders {
		in, holds := c.from.Places.Within(folder, other), c.from.Places.Within(other, folder)
		if in && holds {
			return domain.ErrFolderNamed
		}
		if in || holds {
			return domain.ErrFolderNested
		}
	}
	return nil
}

// RemoveFolder takes a folder the owner named out of the collection: its
// films are told to no device from this moment, and it is kept no longer.
// The ids typed for its files stay until they are forgotten.
func (c *Collection) RemoveFolder(token, folder string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	if c.fixed() {
		return domain.ErrFoldersRuled
	}
	if err := c.from.Kept.ForgetFolder(folder); err != nil {
		return err
	}
	c.mu.Lock()
	c.read = slices.DeleteFunc(c.read, func(r FolderRead) bool { return r.Folder == folder })
	c.index()
	c.mu.Unlock()
	return nil
}

// Walked is one step of the owner's walk through the machine's folders.
type Walked struct {
	// At is the folder the walk stands in; empty where it begins.
	At string
	// Up is the folder above it; empty where that is the beginning.
	Up string
	// Places are where a walk begins, shown at the beginning.
	Places []domain.Place
	// Below are the folders in the folder, each with its whole path.
	Below []WalkedFolder
	// More is how many more there are than are listed, and Passed how many
	// were passed over: a name that is not text, or a path past its most.
	More, Passed int
	// Why is why the folder the walk stands in cannot be named as things
	// stand; nil where it can.
	Why error
}

// WalkedFolder is a folder to walk into.
type WalkedFolder struct {
	Name, Path string
}

// Walk is the folders in a folder of the machine's, for the owner to find
// the one to name: their names, never a file's. With no folder given it is
// where a walk begins. It is shown to who gave the password a moment ago.
func (c *Collection) Walk(token, at string) (Walked, error) {
	if err := c.owner.JustAsked(token); err != nil {
		return Walked{}, err
	}
	if c.fixed() {
		return Walked{}, domain.ErrFoldersRuled
	}
	if at == "" {
		return Walked{Places: c.from.Places.Begin()}, nil
	}
	folder, err := domain.ReadFolder(at)
	if err != nil {
		return Walked{}, err
	}
	listed, err := c.from.Places.Below(folder)
	if err != nil {
		return Walked{}, domain.ErrFolderNotThere
	}
	walked := Walked{At: folder, More: listed.More, Passed: listed.NotText, Why: c.mayBe(folder)}
	if up := filepath.Dir(folder); up != folder {
		walked.Up = up
	}
	for _, name := range listed.Names {
		below, err := domain.ReadFolder(filepath.Join(folder, name))
		if err != nil {
			walked.Passed++
			continue
		}
		walked.Below = append(walked.Below, WalkedFolder{Name: name, Path: below})
	}
	return walked, nil
}
