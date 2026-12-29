package acts

import (
	"cmp"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
)

// The owner's acts on the collection: what the page shows of it, an id
// typed for a file that carries none, and one forgotten. Its folders named
// and removed are in collection_folders.go.

// CollectionState is the collection as the owner's page shows it.
type CollectionState struct {
	// Named: the collection has a folder.
	Named bool
	// Ruled: the folders were named in a variable when the server was
	// started, and the page names none. Waiting is how many folders named
	// at the page are kept meanwhile and not read.
	Ruled   bool
	Waiting int
	// Room: one more folder may be named.
	Room bool
	// Reading: the folders are being read now.
	Reading bool
	Folders []FolderState
	// Unknown are the files without an id, at most UnknownShown of them,
	// and More how many more there are.
	Unknown []Unknown
	More    int
	Matches []domain.Match
}

// FolderState is one folder, as the page shows it.
type FolderState struct {
	Folder string
	At     time.Time
	// Films, Series and Episodes are what it holds with an id.
	Films, Series, Episodes int
	Why                     error
	WhyAt                   time.Time
	NotText                 int
}

// Unknown is what an id may be typed for: a film's file, or a series'
// folder with its episodes.
type Unknown struct {
	Folder, Key string
	Kind        domain.TitleKind
	// Files is how many files the id would be for.
	Files int
	// Name and Year are read from its name: what to search IMDb for.
	Name string
	Year int
}

// State is the collection, for the owner.
func (c *Collection) State(token string) (CollectionState, error) {
	if err := c.owner.SignedIn(token); err != nil {
		return CollectionState{}, err
	}
	state := CollectionState{Ruled: c.ruled(), Matches: c.matches.Matches()}
	if state.Ruled && c.from.Kept != nil {
		state.Waiting = len(c.from.Kept.Folders())
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	state.Named = len(c.read) > 0
	state.Room = !state.Ruled && len(c.read) < domain.MaxCollectionFolders
	state.Reading = c.reads > 0
	unknown := map[[2]string]*Unknown{}
	for _, read := range c.read {
		folder := FolderState{Folder: read.Folder, At: read.At, Why: read.Why, WhyAt: read.WhyAt, NotText: read.NotText}
		series := map[string]bool{}
		for _, f := range read.Found {
			switch {
			case f.IMDb == "":
				key := [2]string{f.Folder, f.Key}
				if u, has := unknown[key]; has {
					u.Files++
				} else {
					unknown[key] = &Unknown{Folder: f.Folder, Key: f.Key, Kind: f.Kind, Files: 1, Name: f.Name, Year: f.Year}
				}
			case f.Kind == domain.Movie:
				folder.Films++
			default:
				folder.Episodes++
				series[f.IMDb] = true
			}
		}
		folder.Series = len(series)
		state.Folders = append(state.Folders, folder)
	}
	for _, u := range unknown {
		state.Unknown = append(state.Unknown, *u)
	}
	slices.SortFunc(state.Unknown, func(a, b Unknown) int {
		return cmp.Or(cmp.Compare(a.Folder, b.Folder), cmp.Compare(a.Key, b.Key))
	})
	if len(state.Unknown) > domain.UnknownShown {
		state.More = len(state.Unknown) - domain.UnknownShown
		state.Unknown = state.Unknown[:domain.UnknownShown]
	}
	return state, nil
}

// Match keeps the id the owner typed for a film's file or a series' folder
// that the last read found, and the files are known by it at once.
func (c *Collection) Match(token, folder, key, typed string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	id, err := domain.ReadTypedID(typed)
	if err != nil {
		return err
	}
	kind, ok := c.kindOf(folder, key)
	if !ok {
		return domain.ErrNoSuchFile
	}
	title := domain.Title{Kind: kind, IMDb: id}
	if err := c.matches.KeepMatch(domain.Match{Folder: folder, Path: key, Title: title, Since: c.clock.Now()}); err != nil {
		return err
	}
	c.mu.Lock()
	c.index()
	c.mu.Unlock()
	return nil
}

// Forget takes an id the owner typed out: the files are known by their
// names again.
func (c *Collection) Forget(token, folder, key string) error {
	if err := c.owner.SignedIn(token); err != nil {
		return err
	}
	if err := c.matches.ForgetMatch(folder, key); err != nil {
		return err
	}
	c.mu.Lock()
	c.index()
	c.mu.Unlock()
	return nil
}

// kindOf is what a key of the last read stands for: a film's file, or a
// series' folder.
func (c *Collection) kindOf(folder, key string) (domain.TitleKind, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	for _, read := range c.read {
		if read.Folder != folder {
			continue
		}
		for _, f := range read.Found {
			if f.Key == key {
				return f.Kind, true
			}
		}
	}
	return "", false
}
