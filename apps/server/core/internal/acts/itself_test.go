package acts_test

import (
	"context"
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// A newer version installed by the server's own word: its owner's switch,
// off at first; once no device has played for a while; one try a version.

// counted is a server of a version that a setup installs, with the folder
// its file is kept in and the count of its plays.
func (f *feed) counted(version string, files *doubles.UpdateFiles, plays *acts.Playing) *acts.Updates {
	updates := f.updates(version)
	updates.Installs(bySetup, f.internet, files, plays)
	return updates
}

// installSaid is how often the word to install version 0.2.0 was said.
func (f *feed) installSaid() int {
	return strings.Count(strings.Join(f.logged(), "\n"), install020)
}

// later moves the clock on and has the server's clock look.
func (f *feed) later(updates *acts.Updates, d time.Duration) domain.Updates {
	f.clock.Advance(d)
	updates.Tick(context.Background())
	return updates.State()
}

func TestNothingIsInstalledByItselfUntilItsOwnerSaysSo(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.counted("0.1.0", files, acts.NewPlaying(f.clock))
	if state := first(f, updates); !state.Ready() || state.Install != domain.InstallPress {
		t.Fatalf("%+v", state)
	}
	// A day with nothing playing, and a file that is kept: nothing is said.
	for range 48 {
		f.later(updates, domain.InstallQuiet)
	}
	if f.installSaid() != 0 || !updates.State().Tried.IsNone() || !f.records.UpdateTried().IsNone() {
		t.Fatalf("installed by itself with the switch off: %q", f.logged())
	}
	// A word the box does not say is no choice, and nothing is kept of it.
	if err := updates.Choose("all", "stable", "itself", "always"); !errors.Is(err, domain.ErrNotAnUpdateChoice) {
		t.Fatalf("%v", err)
	}
	if _, chosen := f.records.UpdateChoice(); chosen {
		t.Fatal("kept")
	}
	// Switched on: it is kept, and the time has long come.
	if err := updates.Choose("all", "stable", "itself", "itself"); err != nil {
		t.Fatal(err)
	}
	if choice, _ := f.records.UpdateChoice(); choice.Install != domain.InstallItself || updates.State().Install != domain.InstallItself {
		t.Fatalf("kept: %+v", choice)
	}
	updates.Tick(context.Background())
	if f.installSaid() != 1 {
		t.Fatalf("not installed by itself with the switch on: %q", f.logged())
	}
	// Switched off again: kept so, and a newer release is not installed.
	if err := updates.Choose("all", "stable", "itself", ""); err != nil {
		t.Fatal(err)
	}
	if choice, _ := f.records.UpdateChoice(); choice.Install != domain.InstallPress {
		t.Fatalf("kept: %+v", choice)
	}
	f.releases("0.3.0", "0.0.1", "", "")
	f.later(updates, domain.UpdatesEvery)
	f.later(updates, domain.InstallQuiet)
	if state := updates.State(); !state.Ready() || state.Fetched.String() != "0.3.0" || strings.Contains(strings.Join(f.logged(), "\n"), "version 0.3.0 of the server is to be installed") {
		t.Fatalf("%+v, logged %q", state, f.logged())
	}
}

func TestAVersionIsInstalledByItselfOnceNothingHasPlayedForAWhile(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchItself, Install: domain.InstallItself}, f.clock.Now())
	plays := acts.NewPlaying(f.clock)
	updates := f.counted("0.1.0", files, plays)
	if state := first(f, updates); !state.Ready() || state.Install != domain.InstallItself || f.installSaid() != 0 {
		t.Fatalf("a minute after its start: %+v, logged %q", state, f.logged())
	}
	// A server that just started has played nothing since its start: the
	// while is counted from there.
	f.later(updates, domain.InstallQuiet-domain.UpdatesFirst-time.Second)
	if f.installSaid() != 0 {
		t.Fatal("installed a second early")
	}

	// A device plays: nothing is installed under it, however long.
	_, done := begin(t, plays, "a film", "the-television", "media")
	for range 6 {
		f.later(updates, domain.InstallQuiet)
	}
	if f.installSaid() != 0 {
		t.Fatal("installed under a play")
	}
	done()
	ended := f.clock.Now()
	f.later(updates, domain.InstallQuiet-time.Second)
	if f.installSaid() != 0 {
		t.Fatal("installed a second early, after a play")
	}
	state := f.later(updates, time.Second)
	if f.installSaid() != 1 {
		t.Fatalf("not installed %v after the last play: %q", f.clock.Now().Sub(ended), f.logged())
	}
	// The try is kept, with its moment, and the page has no second button
	// for a moment.
	try := f.records.UpdateTried()
	if try.Version.String() != "0.2.0" || !try.At.Equal(f.clock.Now()) || state.Tried != try || !state.TriedItself() || !state.InstallAsked.Equal(try.At) || !state.Installing.IsNone() {
		t.Fatalf("kept %+v, and %+v", try, state)
	}
	if err := updates.Install(); err != nil || f.installSaid() != 1 {
		t.Fatalf("a press a moment after: %v, said %d times", err, f.installSaid())
	}

	// One try a version: the server still runs, and says nothing more by
	// itself, whatever the time. The owner's button does.
	for range 48 {
		f.later(updates, domain.InstallQuiet)
	}
	if f.installSaid() != 1 {
		t.Fatalf("tried %d times by itself", f.installSaid())
	}
	if err := updates.Install(); err != nil || f.installSaid() != 2 {
		t.Fatalf("the owner's press: %v, said %d times", err, f.installSaid())
	}

	// Over a start, which is what an install makes: the server that starts
	// as the same version knows of the try.
	again := f.counted("0.1.0", files, acts.NewPlaying(f.clock))
	for range 4 {
		f.later(again, domain.InstallQuiet)
	}
	if state := again.State(); f.installSaid() != 2 || !state.Ready() || !state.TriedItself() {
		t.Fatalf("after a start: said %d times, %+v", f.installSaid(), state)
	}
	// The one that starts as the newer version says that it was installed
	// by itself, and when.
	newer := f.counted("0.2.0", files, acts.NewPlaying(f.clock))
	if state := newer.State(); !state.InstalledItself() || state.TriedItself() || !state.Tried.At.Equal(try.At) {
		t.Fatalf("the newer server: %+v", state)
	}

	// A newer release is a version that was not tried.
	f.releases("0.3.0", "0.0.1", "", "")
	f.later(again, domain.UpdatesEvery)
	if state := again.State(); !state.Ready() || state.Fetched.String() != "0.3.0" {
		t.Fatalf("%+v", state)
	}
	f.later(again, domain.UpdatesApart)
	if !strings.Contains(strings.Join(f.logged(), "\n"), "version 0.3.0 of the server is to be installed now; this one is 0.1.0") || f.records.UpdateTried().Version.String() != "0.3.0" {
		t.Fatalf("a newer release is not tried: %q", f.logged())
	}
}

// A try that cannot be kept is not made: the server that starts after it
// would not know of it, and would try again every half hour.
func TestATryThatCannotBeKeptIsNotMade(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Install: domain.InstallItself}, f.clock.Now())
	f.records.NoTry = errors.New("the disk is full")
	updates := f.counted("0.1.0", files, acts.NewPlaying(f.clock))
	first(f, updates)
	for range 4 {
		f.later(updates, domain.InstallQuiet)
	}
	if state := updates.State(); f.installSaid() != 0 || !state.Tried.IsNone() || !state.Ready() {
		t.Fatalf("said %d times, %+v", f.installSaid(), state)
	}
	if n := strings.Count(strings.Join(f.logged(), "\n"), "does not install version 0.2.0 by itself"); n != 1 {
		t.Fatalf("why is said %d times: %q", n, f.logged())
	}
	f.records.NoTry = nil
	f.later(updates, domain.UpdatesApart)
	if f.installSaid() != 1 {
		t.Fatal("not installed once the try can be kept")
	}
}

// The file is held to its line once more, by its bytes as they stand: one
// that was changed where it is kept is thrown away, and nothing is said.
func TestAFileThatWasChangedIsNotInstalledByItself(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchPress, Install: domain.InstallItself}, f.clock.Now())
	updates := f.counted("0.1.0", files, acts.NewPlaying(f.clock))
	first(f, updates)
	if err := updates.FetchNow(); err != nil {
		t.Fatal(err)
	}
	if !f.later(updates, 0).Ready() {
		t.Fatal("not fetched at the press")
	}
	files.Put(doubles.SetupName("0.2.0", "amd64"), []byte("somebody else's program\n"))
	state := f.later(updates, domain.InstallQuiet)
	if f.installSaid() != 0 || state.Ready() || len(files.Names()) != 0 || !errors.Is(state.FetchWhy, domain.ErrUpdateFileOther) || !f.records.UpdateTried().IsNone() {
		t.Fatalf("said %d times, %+v, kept %v", f.installSaid(), state, files.Names())
	}
}

// Where nothing counts the plays, or nothing installs, nothing is installed
// by the server's own word; and what the records say of it stays as it is
// where the page has no box for it.
func TestNothingIsInstalledByItselfWhereNothingCountsThePlays(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	choice := domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchItself, Install: domain.InstallItself}
	f.records.KeepUpdateChoice(choice, f.clock.Now())
	updates := f.installed("0.1.0", files)
	first(f, updates)
	for range 4 {
		f.later(updates, domain.InstallQuiet)
	}
	if !updates.State().Ready() || f.installSaid() != 0 {
		t.Fatalf("said %d times", f.installSaid())
	}

	g := aFeed()
	g.releases("0.2.0", "0.0.1", "", "")
	g.records.KeepUpdateChoice(choice, g.clock.Now())
	bare := g.updates("0.1.0")
	bare.Installs(domain.InstalledBy{}, g.internet, &doubles.UpdateFiles{}, acts.NewPlaying(g.clock))
	first(g, bare)
	for range 4 {
		g.later(bare, domain.InstallQuiet)
	}
	if g.installSaid() != 0 {
		t.Fatal("a server that nothing installs said the word to install")
	}
	if err := bare.Choose("security", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	if kept, _ := g.records.UpdateChoice(); kept.Install != domain.InstallItself || kept.Fetch != domain.FetchItself || kept.Check != domain.CheckSecurity {
		t.Fatalf("kept: %+v", kept)
	}
}

// The switch is the signed-in owner's, on the sign-in alone.
func TestInstallingByItselfIsTheSignedInOwnersToChoose(t *testing.T) {
	b, token := owned(t)
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	updates := f.counted("0.1.0", files, acts.NewPlaying(f.clock))
	server.ToldBy(updates)
	if err := server.ChooseUpdates("no sign-in", "all", "stable", "itself", "itself"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if _, chosen := f.records.UpdateChoice(); chosen || updates.State().Install != domain.InstallPress {
		t.Fatal("switched on without a sign-in")
	}
	if err := server.ChooseUpdates(token, "all", "stable", "itself", "itself"); err != nil {
		t.Fatal(err)
	}
	if state, err := server.State(token); err != nil || state.Updates.Install != domain.InstallItself {
		t.Fatalf("%+v %v", state.Updates, err)
	}
}
