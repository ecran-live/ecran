package acts

import (
	"context"
	"io"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/signed"
)

// Updates asks the update feed whether a newer version of the server is
// out, and holds what it is told for the owner's page. It tells; and where
// what started the server can install a release's file, it fetches that
// file, holds it to its line of the signed list, keeps it, and passes its
// owner's word to install on; where its owner switched that on, it says that
// word by itself, once, of a version whose file is kept, when no device has
// played for a while. It installs nothing itself.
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

	// by is what installs a newer version here, fileNet how its file is
	// fetched and files where it is kept: each nothing where nothing
	// installs.
	by      domain.InstalledBy
	fileNet domain.FileInternet
	files   domain.UpdateFiles
	// plays is the count of plays, which says since when no device has
	// played: nothing where nothing is installed by the server's own word.
	plays domain.PlayCount
	// chose is when a file is fetched as the records have it, which says
	// nothing where the owner never said.
	chose domain.UpdateFetch
	// pressed is the version whose file the owner asked for with a press;
	// fetchNext is when a file is next fetched by itself, fetchBegan when
	// the last fetch began, and fetchFlying while one is on its way.
	pressed               domain.ReleaseVersion
	fetchNext, fetchBegan time.Time
	fetchFlying           bool
	// empty: the folder of the file is known to hold nothing.
	empty bool
	// fetchLogged is the last line written of a file, each written once.
	fetchLogged string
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
			Check: domain.CheckAll, Channel: own.Kind(), Fetch: domain.FetchItself},
		next: clock.Now().Add(domain.UpdatesFirst),
	}
	if choice, chosen := records.UpdateChoice(); chosen {
		u.state.Check, u.state.Channel, u.state.Chosen = choice.Check, choice.Channel, true
		u.chose = choice.Fetch
		u.state.Fetch, _ = domain.ReadUpdateFetch(string(choice.Fetch))
		u.state.Install, _ = domain.ReadUpdateInstall(string(choice.Install))
	}
	u.state.Tried = records.UpdateTried()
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

// Choose keeps what the owner chose: what to be told of, which releases to
// follow, and, where something installs a newer version here, whether its
// file is fetched by itself and whether it is installed by itself. A channel
// that changed, or an asking that was off, has the feed asked by itself, as
// soon as two asks may be.
//
// A file that is kept goes where it is no longer the one to be had: its
// owner chose to hear nothing, the version told of is another, or the
// fetching by itself was switched off.
func (u *Updates) Choose(check, channel, fetch, install string) error {
	chosenCheck, isCheck := domain.ReadUpdateCheck(check)
	chosenChannel, isChannel := domain.ReadUpdateChannel(channel)
	u.mu.Lock()
	defer u.mu.Unlock()
	// Where nothing installs, the page has no box for the fetching and none
	// for the installing, and what the records say of each stays as it is.
	chosenFetch, isFetch := u.chose, true
	chosenInstall, isInstall := u.state.Install, true
	if u.by.Any() {
		chosenFetch, isFetch = domain.FormUpdateFetch(fetch)
		chosenInstall, isInstall = domain.ReadUpdateInstall(install)
	}
	switch {
	case u.state.Off:
		return domain.ErrUpdatesRuled
	case u.state.NoRelease:
		return domain.ErrUpdatesNoRelease
	case !isCheck || !isChannel || !isFetch || !isInstall:
		return domain.ErrNotAnUpdateChoice
	}
	now := u.clock.Now()
	if err := u.records.KeepUpdateChoice(domain.UpdateChoice{Check: chosenCheck, Channel: chosenChannel, Fetch: chosenFetch, Install: chosenInstall}, now); err != nil {
		return err
	}
	asked := u.state.Asks() && u.state.Channel == chosenChannel
	switchedOff := u.state.Fetch == domain.FetchItself && chosenFetch == domain.FetchPress
	u.state.Check, u.state.Channel, u.state.Chosen, u.chose = chosenCheck, chosenChannel, true, chosenFetch
	u.state.Fetch, _ = domain.ReadUpdateFetch(string(chosenFetch))
	u.state.Install = chosenInstall
	u.state = u.state.Hearing(u.stable, u.beta)
	if u.by.Any() {
		if switchedOff || (!u.state.Fetched.IsNone() && !u.state.Ready()) {
			u.clear()
		}
		u.pressed, u.fetchNext = domain.ReleaseVersion{}, now
		u.woken()
	}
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
	u.woken()
}

// woken has the server's clock look now.
func (u *Updates) woken() {
	select {
	case u.wake <- struct{}{}:
	default:
	}
}

// Tick asks the update feed where the time for it has come: a little after
// the start, a day after an ask that learnt what there is, an hour after
// one that did not, and when the owner asked for it. And it fetches the
// file of the version its owner is told of, where something installs it
// here and the file is not kept yet. And where its owner switched that on,
// it says by itself that the kept version be installed, once no device has
// played for a while. It is called by the server's own clock.
func (u *Updates) Tick(ctx context.Context) {
	u.hear(ctx)
	u.fetch(ctx)
	if ctx.Err() == nil {
		u.itself()
	}
}

// hear is the ask of the feed's lists.
func (u *Updates) hear(ctx context.Context) {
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
	stable, beta, by := u.stable, u.beta, u.by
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
			// Of the list's files the server keeps the one line of the
			// file that is installed here, by the name it writes itself.
			*held = release.Held(by.File(release.Version))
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
	// A file that is kept and is no longer the one to be had goes: a newer
	// release took its place.
	if u.by.Any() && !u.state.Fetched.IsNone() && !u.state.Ready() {
		u.clear()
	}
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
	return a.Version == b.Version && a.Safe == b.Safe && a.Day.Equal(b.Day) && a.File == b.File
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

// Installs tells the asking that something installs a newer version where
// the server runs: what, how a release's file is fetched, and where it is
// kept. The server then fetches the file of the version its owner is told
// of. plays is the count of plays, which says since when no device has
// played; with none, nothing is installed by the server's own word. It is
// said once, before the server's clock first looks.
//
// What is kept from before is looked at: a file that is the one to be had,
// by its size and its hash read anew, is said to be fetched; anything else
// in the folder goes, which is the file of a version this server now is.
func (u *Updates) Installs(by domain.InstalledBy, internet domain.FileInternet, files domain.UpdateFiles, plays domain.PlayCount) {
	u.mu.Lock()
	defer u.mu.Unlock()
	if !by.Any() {
		u.state.ByHand = by.ByHand()
		return
	}
	u.by, u.fileNet, u.files, u.plays = by, internet, files, plays
	u.state.Installs = true
	// A file's line that was kept is the one of the file installed here,
	// by the name the server writes itself, or it is none.
	for _, held := range []*domain.HeldRelease{&u.stable, &u.beta} {
		if held.File.Name != by.File(held.Version) {
			held.File = domain.ReleaseFile{}
		}
	}
	u.state = u.state.Hearing(u.stable, u.beta)
	if version, wanted := u.state.ToFetch(); wanted {
		if size, sum, there := files.Kept(u.state.File.Name); there && u.state.File.Holds(size, sum) {
			u.state.Fetched = version
			u.logFile(u.fetchedLine())
			return
		}
	}
	u.clear()
}

// clear takes the kept file away, and whatever else is in its folder.
func (u *Updates) clear() {
	u.state.Fetched, u.state.Installing, u.state.InstallAsked = domain.ReleaseVersion{}, domain.ReleaseVersion{}, time.Time{}
	u.empty = u.files.Empty() == nil
}

// FetchNow has the file of the version the owner is told of fetched now:
// the owner's press, where the file is not fetched by itself, or a fetch
// kept nothing. Two fetches begin UpdatesApart apart at the least.
func (u *Updates) FetchNow() error {
	u.mu.Lock()
	defer u.mu.Unlock()
	if !u.by.Any() {
		return domain.ErrNoInstaller
	}
	version, wanted := u.state.ToFetch()
	if !wanted {
		return domain.ErrNothingToFetch
	}
	if u.fetchFlying || u.clock.Now().Before(u.fetchBegan.Add(domain.UpdatesApart)) {
		return nil
	}
	u.pressed = version
	u.woken()
	return nil
}

// Install passes the owner's word on, that the fetched version be installed
// now: one line of the log, which what started the server reads. The file
// is held to its line once more, by its bytes as they stand now; one that
// is no longer the list's is thrown away and nothing is said.
func (u *Updates) Install() error {
	u.mu.Lock()
	defer u.mu.Unlock()
	if !u.by.Any() {
		return domain.ErrNoInstaller
	}
	if !u.state.Ready() {
		return domain.ErrNothingFetched
	}
	now := u.clock.Now()
	if asked := u.state.InstallAsked; !asked.IsZero() && now.Before(asked.Add(domain.UpdatesApart)) {
		return nil
	}
	if !u.stillHeld() {
		return domain.ErrUpdateFileOther
	}
	u.state.Installing, u.state.InstallAsked = u.state.Fetched, now
	u.sayInstall()
	return nil
}

// stillHeld holds the kept file to its line once more, by its bytes as they
// stand now. One that is no longer the list's is thrown away.
func (u *Updates) stillHeld() bool {
	file := u.state.File
	if size, sum, there := u.files.Kept(file.Name); !there || !file.Holds(size, sum) {
		u.clear()
		u.state.FetchWhy = domain.ErrUpdateFileOther
		return false
	}
	return true
}

// sayInstall is the one line that what started the server reads as the
// word to install: the same whoever said it, the owner with a press or the
// server by itself.
func (u *Updates) sayInstall() {
	if u.logf != nil {
		u.logf("%s", "version "+u.state.Fetched.String()+" of the server is to be installed now; this one is "+u.state.Own.String())
	}
}

// itself says the word to install by itself, where the time for it has
// come: the owner switched that on, the version's file is kept, and no
// device has played for InstallQuiet. The file is held to its line once
// more, as at the owner's press.
//
// A version is tried once by itself, and the try is kept before the word is
// said: the install ends the server, and the one that starts after it must
// know of the try, or a version whose install leaves the old server running
// would be installed again every half hour. A try that cannot be kept is
// not made. The owner's button tries as often as it is pressed.
func (u *Updates) itself() {
	u.mu.Lock()
	defer u.mu.Unlock()
	if !u.by.Any() || u.plays == nil {
		return
	}
	now := u.clock.Now()
	if !u.state.ByItself(now, u.plays.Quiet()) || !u.stillHeld() {
		return
	}
	try := domain.InstallTry{Version: u.state.Fetched, At: now}
	if err := u.records.KeepUpdateTried(try); err != nil {
		u.logFile("the server does not install version " + try.Version.String() + " by itself, since it could not keep that it did: " + err.Error())
		return
	}
	u.state.Tried, u.state.InstallAsked = try, now
	u.sayInstall()
}

// fetch fetches the file of the version the owner is told of, where the
// time for it has come: by itself once the owner is told, again
// UpdateFileAgain after a fetch that kept nothing, and at the owner's press.
func (u *Updates) fetch(ctx context.Context) {
	now := u.clock.Now()
	u.mu.Lock()
	if !u.by.Any() || u.fetchFlying {
		u.mu.Unlock()
		return
	}
	version, wanted := u.state.ToFetch()
	byItself := u.state.Fetch == domain.FetchItself && !now.Before(u.fetchNext)
	if !wanted || !(byItself || u.pressed == version) {
		// A folder that could not be emptied is emptied when it can be: the
		// setup that just installed this server was still running from it.
		if !u.empty && u.state.Fetched.IsNone() {
			u.clear()
		}
		u.mu.Unlock()
		return
	}
	file := u.state.File
	u.fetchFlying, u.fetchBegan, u.pressed = true, now, domain.ReleaseVersion{}
	u.state.Fetching, u.state.FetchWhy = version, nil
	u.mu.Unlock()

	why := u.have(ctx, version, file)

	u.mu.Lock()
	defer u.mu.Unlock()
	u.fetchFlying, u.state.Fetching = false, domain.ReleaseVersion{}
	u.empty = false
	if ctx.Err() != nil {
		// The server ends: what came has no name, and the next start takes
		// it away.
		return
	}
	still, _ := u.state.ToFetch()
	switch {
	case why != nil:
		u.state.FetchWhy, u.fetchNext = why, u.clock.Now().Add(domain.UpdateFileAgain)
		u.logFile("the server could not fetch version " + version.String() + " of itself: " + why.Error())
	case still != version || u.state.File != file:
		// What is to be had changed while this one came.
		u.clear()
	default:
		u.state.Fetched = version
		u.logFile(u.fetchedLine())
	}
}

// have fetches a file, holds it and keeps it: under its name only once its
// size and its SHA-256 are those of its line of the signed list. Where it
// came from proves nothing of it.
func (u *Updates) have(ctx context.Context, version domain.ReleaseVersion, file domain.ReleaseFile) error {
	if file.Size > domain.UpdateFileMost {
		return domain.ErrUpdateFileTooLarge
	}
	var hosts error
	size, sum, err := u.files.Write(func(into io.Writer) error {
		to := &written{into: into}
		status, err := u.fileNet.FetchInto(ctx, []string{domain.UpdatesHost}, domain.UpdateFileAddress(version, file.Name), file.Size, to)
		if to.failed != nil {
			return to.failed
		}
		if err == nil && status != 200 {
			err = domain.ErrUpdateFileNotThere
		}
		hosts = err
		return err
	})
	switch {
	case hosts != nil:
		return hosts
	case err != nil:
		return u.notKept(version, err)
	case !file.Holds(size, sum):
		u.files.Empty()
		return domain.ErrUpdateFileOther
	}
	if err := u.files.Keep(file.Name); err != nil {
		return u.notKept(version, err)
	}
	return nil
}

// notKept says in the log why a file could not be kept, which names a
// folder of the machine's, and on the page that it could not.
func (u *Updates) notKept(version domain.ReleaseVersion, err error) error {
	if u.logf != nil {
		u.logf("%s", "the file of version "+version.String()+" could not be kept: "+err.Error())
	}
	return domain.ErrUpdateFileNotKept
}

// written writes on, and remembers a failure of where it writes to apart
// from a failure of the host's.
type written struct {
	into   io.Writer
	failed error
}

func (w *written) Write(p []byte) (int, error) {
	n, err := w.into.Write(p)
	if err != nil {
		w.failed = err
	}
	return n, err
}

// fetchedLine is the sentence what started the server reads: that the file
// of a version is kept, and can be installed.
func (u *Updates) fetchedLine() string {
	return "version " + u.state.Fetched.String() + " of the server is fetched, and can be installed; this one is " + u.state.Own.String()
}

// logFile writes a line of a file once, as log does of a list.
func (u *Updates) logFile(line string) {
	if line != u.fetchLogged && u.logf != nil {
		u.logf("%s", line)
	}
	u.fetchLogged = line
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
