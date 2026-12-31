package acts

import (
	"context"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/signed"
)

// Updates asks the update feed whether a newer version of the server is
// out, and holds what it is told for the owner's page. It tells, and
// installs nothing.
//
// It asks one host: the newest stable release's list, and the newest beta's
// where the server follows betas or runs one. Each through the same port as
// a file plugin's fetch, and saying nothing of the server. What comes back
// is looked at only where it is a list with a signature by a key this
// server was built with: nothing of an answer that is not signed is read as
// a list, and so a feed that is somebody else's for a day can say nothing
// here. A list is taken only at the address of its own kind: both kinds are
// signed by the same keys, and a beta's list at the stable's address would
// else be a beta told to who follows none.
//
// A server asks only where it could make something of the answer: it is a
// release, so it has a version to hold the list's against, and it was built
// with a key. Never where whoever started it said not to, and not while its
// owner chose to hear nothing.
//
// The newest list of each kind that was held is kept in the records: a
// server that starts again tells what it told before, and takes no older
// list in a held one's place.
type Updates struct {
	internet domain.Internet
	keys     []signed.Key
	records  domain.UpdateRecords
	clock    domain.Clock
	logf     func(string, ...any)
	// wake is told when an ask became due before its time: a press of the
	// page's button, a channel that was changed.
	wake chan struct{}

	mu    sync.Mutex
	state domain.Updates
	// stable and beta are the newest list of each kind that was held.
	stable, beta domain.HeldRelease
	// next is when the feed is asked next, and began when the last ask
	// began: two asks are UpdatesApart at the least. flying while one is on
	// its way.
	next, began time.Time
	flying      bool
	// logged is the last line written to the log, so that each is written
	// once and not at every ask.
	logged string
}

// NewUpdates puts the asking together. on is whether whoever started the
// server left it on; version is the server's own, and keys the keys it was
// built with. What its owner chose and what it held are read from the
// records.
func NewUpdates(on bool, version string, keys []signed.Key, records domain.UpdateRecords, internet domain.Internet, clock domain.Clock, logf func(string, ...any)) *Updates {
	own, ok := domain.ReadReleaseVersion(version)
	u := &Updates{
		internet: internet, keys: keys, records: records, clock: clock, logf: logf,
		wake: make(chan struct{}, 1),
		// Until its owner chooses, a server hears of every release of the
		// kind it is itself: one that began as a beta follows the betas.
		state: domain.Updates{Own: own, Off: !on, NoRelease: !ok || own.IsNone() || len(keys) == 0,
			Check: domain.CheckAll, Channel: own.Kind()},
		next: clock.Now().Add(domain.UpdatesFirst),
	}
	if choice, chosen := records.UpdateChoice(); chosen {
		u.state.Check, u.state.Channel, u.state.Chosen = choice.Check, choice.Channel, true
	}
	u.stable, u.beta = records.UpdatesHeld()
	u.state = u.state.Hearing(u.stable, u.beta)
	return u
}

// State is how the server stands with hearing of a newer version, now.
func (u *Updates) State() domain.Updates {
	u.mu.Lock()
	defer u.mu.Unlock()
	state := u.state
	state.Given = slices.Clone(state.Given)
	return state
}

// Asks says that this server asks the update feed now.
func (u *Updates) Asks() bool { return u.State().Asks() }

// CouldAsk says that this server asks the update feed wherever its owner
// lets it: it is a release, and was not started with the asking off.
func (u *Updates) CouldAsk() bool { return u.State().CouldAsk() }

// Wake is told when an ask became due before the clock's next look.
func (u *Updates) Wake() <-chan struct{} { return u.wake }

// Choose keeps what the owner chose: what to be told of, and which releases
// to follow. A channel that changed, or an asking that was off, has the
// feed asked by itself, as soon as two asks may be.
func (u *Updates) Choose(check, channel string) error {
	chosenCheck, isCheck := domain.ReadUpdateCheck(check)
	chosenChannel, isChannel := domain.ReadUpdateChannel(channel)
	u.mu.Lock()
	defer u.mu.Unlock()
	switch {
	case u.state.Off:
		return domain.ErrUpdatesRuled
	case u.state.NoRelease:
		return domain.ErrUpdatesNoRelease
	case !isCheck || !isChannel:
		return domain.ErrNotAnUpdateChoice
	}
	now := u.clock.Now()
	if err := u.records.KeepUpdateChoice(domain.UpdateChoice{Check: chosenCheck, Channel: chosenChannel}, now); err != nil {
		return err
	}
	asked := u.state.Asks() && u.state.Channel == chosenChannel
	u.state.Check, u.state.Channel, u.state.Chosen = chosenCheck, chosenChannel, true
	u.state = u.state.Hearing(u.stable, u.beta)
	if u.state.Asks() && !asked {
		u.soon(now)
	}
	return nil
}

// AskNow has the feed asked now, where the last ask began UpdatesApart ago
// or longer. A press before that asks nobody: what the page says is what
// that ask learnt.
func (u *Updates) AskNow() {
	u.mu.Lock()
	defer u.mu.Unlock()
	if now := u.clock.Now(); u.state.Asks() && !now.Before(u.began.Add(domain.UpdatesApart)) {
		u.soon(now)
	}
}

// soon makes the next ask due as soon as two asks may be, and says so.
func (u *Updates) soon(now time.Time) {
	u.next, u.state.Asking = now, true
	if least := u.began.Add(domain.UpdatesApart); !u.began.IsZero() && least.After(now) {
		u.next = least
	}
	select {
	case u.wake <- struct{}{}:
	default:
	}
}

// Tick asks the update feed where the time for it has come: a little after
// the start, a day after an ask that learnt what there is, an hour after
// one that did not, and when the owner asked for it. It is called by the
// server's own clock.
func (u *Updates) Tick(ctx context.Context) {
	now := u.clock.Now()
	u.mu.Lock()
	if u.flying || !u.state.Asks() || now.Before(u.next) {
		u.mu.Unlock()
		return
	}
	u.began, u.flying, u.state.Asking = now, true, true
	kinds := []domain.UpdateChannel{domain.ChannelStable}
	if u.state.AsksBeta() {
		kinds = append(kinds, domain.ChannelBeta)
	}
	stable, beta := u.stable, u.beta
	u.mu.Unlock()

	var given []domain.ReleaseVersion
	var why error
	for _, kind := range kinds {
		held := &stable
		if kind == domain.ChannelBeta {
			held = &beta
		}
		release, there, err := u.ask(ctx, kind)
		switch {
		case err != nil:
		case !there:
			// No release of the kind is out yet. Where one was held, the
			// feed took back what it said.
			if !held.IsNone() {
				err = domain.ErrUpdatesNone
			}
		case held.Version.After(release.Version):
			// A list of a version below one that was held is not taken:
			// the feed does not take back what it said.
			err = domain.ErrUpdatesOlder
		default:
			given = append(given, release.Version)
			*held = release.Held()
		}
		if why == nil {
			why = err
		}
	}
	u.mu.Lock()
	defer u.mu.Unlock()
	u.flying, u.state.Asking = false, false
	if ctx.Err() != nil {
		// The server ends: nothing was learnt.
		return
	}
	now = u.clock.Now()
	if !sameHeld(stable, u.stable) || !sameHeld(beta, u.beta) {
		// Kept before it is told: what the page says a start does not
		// forget. A list that cannot be kept is told all the same.
		if err := u.records.KeepUpdatesHeld(stable, beta); err != nil && why == nil {
			why = err
		}
		u.stable, u.beta = stable, beta
	}
	u.state.Asked, u.state.Why, u.state.Given = now, why, given
	u.state = u.state.Hearing(u.stable, u.beta)
	u.next = now.Add(domain.UpdatesEvery)
	if why != nil {
		u.next = now.Add(domain.UpdatesAgain)
	} else {
		u.state.Heard = now
	}
	// The owner chose the betas while this ask was on its way: the beta's
	// list is asked for as soon as two asks may be.
	if u.state.AsksBeta() && len(kinds) == 1 {
		u.next, u.state.Asking = u.began.Add(domain.UpdatesApart), true
	}
	u.log(u.line(why))
}

func sameHeld(a, b domain.HeldRelease) bool {
	return a.Version == b.Version && a.Safe == b.Safe && a.Day.Equal(b.Day)
}

// line is what the log says of where the server stands: that a version is
// out, where its owner is told of one, and else why an ask learnt nothing.
// The first two are sentences the apps that start the server read.
func (u *Updates) line(why error) string {
	switch {
	case u.state.Unsafe():
		return "version " + u.state.Mends.String() + " of the server is out, a security fix; this one is " + u.state.Own.String()
	case u.state.Tells():
		return "version " + u.state.Newest.String() + " of the server is out; this one is " + u.state.Own.String()
	case why != nil:
		return "the server could not learn whether a newer version is out: " + why.Error()
	}
	return ""
}

// log writes a line once: the same line again is not written until another
// was, so an hour's failure is one line and not twenty-four a day.
func (u *Updates) log(line string) {
	if line != u.logged && line != "" && u.logf != nil {
		u.logf("%s", line)
	}
	u.logged = line
}

// ask is one ask of the update feed: the newest list of a kind, where what
// was answered is that and is signed. there is false where the feed says
// that it has none of the kind.
func (u *Updates) ask(ctx context.Context, kind domain.UpdateChannel) (release domain.Release, there bool, err error) {
	fetched, err := u.internet.Fetch(ctx, []string{domain.UpdatesHost}, domain.UpdatesAddress(kind))
	if err != nil {
		return domain.Release{}, false, err
	}
	if fetched.Status == 404 {
		return domain.Release{}, false, nil
	}
	if fetched.Status != 200 {
		return domain.Release{}, false, domain.ErrUpdatesNone
	}
	if len(fetched.Body) > domain.UpdatesMost {
		return domain.Release{}, false, domain.ErrUpdatesTooLarge
	}
	list, signature, ok := domain.SplitSigned(fetched.Body)
	if !ok {
		return domain.Release{}, false, domain.ErrUpdatesNotSigned
	}
	// The signature first: nothing of a text that is not the project's is
	// read as a list.
	if err := signed.By(u.keys, domain.ReleaseNamespace, list, signature); err != nil {
		return domain.Release{}, false, domain.ErrUpdatesNotSigned
	}
	release, err = domain.ReadRelease(list)
	if err != nil {
		return domain.Release{}, false, err
	}
	if release.Version.Kind() != kind {
		return domain.Release{}, false, domain.ErrUpdatesOtherKind
	}
	return release, true, nil
}
