package doubles

import (
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Folders are the collection's folders the owner named, the first named
// first.
func (r *Records) Folders() []domain.NamedFolder {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.folders)
}

// KeepFolder keeps one more.
func (r *Records) KeepFolder(folder domain.NamedFolder) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if slices.ContainsFunc(r.folders, func(o domain.NamedFolder) bool { return o.Folder == folder.Folder }) {
		return domain.ErrFolderNamed
	}
	if len(r.folders) >= domain.MaxCollectionFolders {
		return domain.ErrTooManyFolders
	}
	r.folders = append(r.folders, folder)
	return nil
}

// ForgetFolder takes one out.
func (r *Records) ForgetFolder(folder string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.folders, func(o domain.NamedFolder) bool { return o.Folder == folder })
	if at < 0 {
		return domain.ErrNoSuchFolder
	}
	r.folders = slices.Delete(r.folders, at, at+1)
	return nil
}

// ServerName is the name the owner gave the server.
func (r *Records) ServerName() (string, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.name, r.name != ""
}

// UpdateChoice is what the owner chose of the updates.
func (r *Records) UpdateChoice() (domain.UpdateChoice, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.updates, r.updates != domain.UpdateChoice{}
}

// KeepUpdateChoice keeps a choice.
func (r *Records) KeepUpdateChoice(choice domain.UpdateChoice, _ time.Time) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.updates = choice
	return nil
}

// UpdateTried is the version that was installed by the server's own word.
func (r *Records) UpdateTried() domain.InstallTry {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.tried
}

// KeepUpdateTried keeps it, or fails with NoTry where that is set.
func (r *Records) KeepUpdateTried(try domain.InstallTry) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.NoTry != nil {
		return r.NoTry
	}
	r.tried = try
	return nil
}

// UpdatesHeld is the newest list of each kind that was held.
func (r *Records) UpdatesHeld() (stable, beta domain.HeldRelease) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.stable, r.beta
}

// KeepUpdatesHeld keeps them.
func (r *Records) KeepUpdatesHeld(stable, beta domain.HeldRelease) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.stable, r.beta = stable, beta
	return nil
}

// KeepServerName keeps a name.
func (r *Records) KeepServerName(name string, _ time.Time) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.name = name
	return nil
}

// Announcing is a network that is not there: it notes what the server was
// called, and says what a test tells it of being found.
type Announcing struct {
	mu     sync.Mutex
	Now    domain.Finding
	called []string
}

// Finding is what the test said.
func (a *Announcing) Finding() domain.Finding {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.Now
}

// Say has it say another finding from now on.
func (a *Announcing) Say(now domain.Finding) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.Now = now
}

// Call notes a name.
func (a *Announcing) Call(name string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.called = append(a.called, name)
	a.Now.Name = name
}

// Called are the names the server was given, in their order.
func (a *Announcing) Called() []string {
	a.mu.Lock()
	defer a.mu.Unlock()
	return slices.Clone(a.called)
}
