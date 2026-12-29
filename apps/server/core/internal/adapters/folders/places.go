package folders

import (
	"cmp"
	"errors"
	"io"
	"os"
	"path/filepath"
	"slices"
	"strings"

	"ecran.live/server/internal/domain"
)

// Places lists the folders of the machine the server runs on, for its owner
// to name one as the collection's.
//
// A folder is listed a step at a time, and only what is asked for: the
// names of the folders in it, and nothing of a file. A name that begins
// with a dot is passed over, as the collection's own read passes it; a link
// is neither listed nor walked into, so the list is the machine's folders as
// they stand and no loop; a name that is not text is not drawn. A folder is
// read to a bound and no further.
type Places struct {
	home            string
	listed, entries int
}

// NewPlaces lists the machine's folders, a walk beginning at the home given
// (nothing, where the account has none), the drives and the root.
func NewPlaces(home string) Places {
	return Places{home: home, listed: domain.FoldersListed, entries: domain.FolderEntriesMost}
}

// Begin is where a walk begins: the home of the account the server runs as,
// the drives, and the root of the machine's folders.
func (p Places) Begin() []domain.Place {
	var places []domain.Place
	add := func(kind domain.PlaceKind, folder string) {
		named, err := domain.ReadFolder(folder)
		if err != nil || slices.ContainsFunc(places, func(o domain.Place) bool { return o.Folder == named }) {
			return
		}
		if info, err := os.Stat(named); err != nil || !info.IsDir() {
			return
		}
		places = append(places, domain.Place{Kind: kind, Folder: named})
	}
	if p.home != "" {
		add(domain.PlaceHome, p.home)
	}
	kind, all := drives(p)
	for _, drive := range all {
		add(kind, drive)
	}
	if root != "" {
		add(domain.PlaceRoot, root)
	}
	return places
}

// Below are the folders in a folder: their names, in the alphabet's order.
func (p Places) Below(folder string) (domain.Listed, error) {
	dir, err := openFolder(folder)
	if err != nil {
		return domain.Listed{}, domain.ErrFolderNotThere
	}
	defer dir.Close()
	if info, err := dir.Stat(); err != nil || !info.IsDir() {
		return domain.Listed{}, domain.ErrFolderNotThere
	}
	var listed domain.Listed
	var names []string
	read := 0
	for read < p.entries {
		entries, err := dir.ReadDir(min(1024, p.entries-read))
		if err != nil && read == 0 && len(entries) == 0 && !isEnd(err) {
			// Opened, and not let to be read: a system's own leave that was
			// not given.
			return domain.Listed{}, domain.ErrFolderNotThere
		}
		for _, entry := range entries {
			read++
			// A folder by what the listing itself says it is: a link to one
			// is a link, and a file is told to nobody.
			if !entry.IsDir() || strings.HasPrefix(entry.Name(), ".") {
				continue
			}
			if drawn, ok := domain.ReadName(entry.Name(), domain.FolderNameMost); !ok || drawn != entry.Name() {
				listed.NotText++
				continue
			}
			names = append(names, entry.Name())
		}
		if err != nil {
			break
		}
	}
	slices.SortFunc(names, func(a, b string) int {
		return cmp.Or(cmp.Compare(strings.ToLower(a), strings.ToLower(b)), cmp.Compare(a, b))
	})
	if len(names) > p.listed {
		listed.More = len(names) - p.listed
		names = names[:p.listed]
	}
	listed.Names = names
	return listed, nil
}

// Within says whether a folder is another one, or stands inside it. The two
// are held to what they are on the disk, not to how they are spelled: a link
// that leads into the other, or the other written in other letters where the
// disk takes both, is inside it all the same.
func (Places) Within(folder, other string) bool {
	if folder == "" || other == "" {
		return false
	}
	at := filepath.Clean(folder)
	if whole, err := filepath.EvalSymlinks(at); err == nil {
		at = whole
	}
	target, err := os.Stat(other)
	if err != nil {
		// The other is not there to be looked at: by its spelling.
		rel, err := filepath.Rel(filepath.Clean(other), at)
		return err == nil && rel != ".." && !strings.HasPrefix(rel, ".."+string(filepath.Separator))
	}
	for {
		if info, err := os.Stat(at); err == nil && os.SameFile(info, target) {
			return true
		}
		up := filepath.Dir(at)
		if up == at {
			return false
		}
		at = up
	}
}

// children are the folders in a folder, each with its whole path: where a
// system puts its drives.
func (p Places) children(folder string) []string {
	listed, err := p.Below(folder)
	if err != nil {
		return nil
	}
	var all []string
	for _, name := range listed.Names {
		all = append(all, filepath.Join(folder, name))
	}
	return all
}

// isEnd says whether a folder's listing ended because it was read whole.
func isEnd(err error) bool { return errors.Is(err, io.EOF) }
