package acts

import (
	"context"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/signed"
)

// Updates asks the project's site whether a newer version of the server is
// out, and holds what it is told for the owner's page. It tells, and
// installs nothing.
//
// It is the one thing the server asks the internet by itself. It asks one
// address of one host, through the same port as a file plugin's fetch, and
// says nothing of the server. What comes back is looked at only where it is
// a list with a signature by a key this server was built with: nothing of an
// answer that is not signed is read as a list, and so a site that is
// somebody else's for a day can say nothing here.
//
// A server asks only where it could make something of the answer: it is a
// release, so it has a version to hold the list's against, and it was built
// with a key. And never where whoever started it said not to.
type Updates struct {
	internet domain.Internet
	keys     []signed.Key
	clock    domain.Clock
	logf     func(string, ...any)

	mu    sync.Mutex
	state domain.Updates
	// next is when the site is asked next.
	next time.Time
	// logged is the last line written to the log, so that each is written
	// once and not at every ask.
	logged string
}

// NewUpdates puts the asking together. on is whether whoever started the
// server left it on; version is the server's own, and keys the keys it was
// built with.
func NewUpdates(on bool, version string, keys []signed.Key, internet domain.Internet, clock domain.Clock, logf func(string, ...any)) *Updates {
	own, ok := domain.ReadReleaseVersion(version)
	return &Updates{
		internet: internet, keys: keys, clock: clock, logf: logf,
		state: domain.Updates{Own: own, Off: !on, NoRelease: !ok || own.IsNone() || len(keys) == 0},
		next:  clock.Now().Add(domain.UpdatesFirst),
	}
}

// State is how the server stands with hearing of a newer version, now.
func (u *Updates) State() domain.Updates {
	u.mu.Lock()
	defer u.mu.Unlock()
	return u.state
}

// Asks says that this server asks the project's site at all.
func (u *Updates) Asks() bool { return u.State().Asks() }

// Tick asks the project's site where the time for it has come: a little
// after the start, a day after an answer that was held, an hour after one
// that was not. It is called by the server's own clock.
func (u *Updates) Tick(ctx context.Context) {
	now := u.clock.Now()
	u.mu.Lock()
	due := u.state.Asks() && !now.Before(u.next)
	u.mu.Unlock()
	if !due {
		return
	}
	release, err := u.ask(ctx)
	if ctx.Err() != nil {
		// The server ends: nothing was learnt.
		return
	}
	now = u.clock.Now()
	u.mu.Lock()
	defer u.mu.Unlock()
	u.state.Asked = now
	// A list of a version below one that was held is not taken: the site
	// does not take back what it said.
	if err == nil && u.state.Newest.After(release.Version) {
		err = domain.ErrUpdatesOlder
	}
	u.state.Why = err
	if err != nil {
		u.next = now.Add(domain.UpdatesAgain)
		u.log("the server could not learn whether a newer version is out: " + err.Error())
		return
	}
	u.next = now.Add(domain.UpdatesEvery)
	u.state.Heard, u.state.Newest, u.state.Day = now, release.Version, release.Day
	if u.state.Newer() {
		u.log("version " + release.Version.String() + " of the server is out; this one is " + u.state.Own.String())
		return
	}
	u.log("")
}

// log writes a line once: the same line again is not written until another
// was, so an hour's failure is one line and not twenty-four a day.
func (u *Updates) log(line string) {
	if line != u.logged && line != "" && u.logf != nil {
		u.logf("%s", line)
	}
	u.logged = line
}

// ask is one ask of the project's site: the newest release's list, where
// what was answered is that and is signed.
func (u *Updates) ask(ctx context.Context) (domain.Release, error) {
	fetched, err := u.internet.Fetch(ctx, []string{domain.UpdatesHost}, domain.UpdatesAddress)
	if err != nil {
		return domain.Release{}, err
	}
	if fetched.Status != 200 {
		return domain.Release{}, domain.ErrUpdatesNone
	}
	if len(fetched.Body) > domain.UpdatesMost {
		return domain.Release{}, domain.ErrUpdatesTooLarge
	}
	list, signature, ok := domain.SplitSigned(fetched.Body)
	if !ok {
		return domain.Release{}, domain.ErrUpdatesNotSigned
	}
	// The signature first: nothing of a text that is not the project's is
	// read as a list.
	if err := signed.By(u.keys, domain.ReleaseNamespace, list, signature); err != nil {
		return domain.Release{}, domain.ErrUpdatesNotSigned
	}
	return domain.ReadRelease(list)
}
