package acts_test

import (
	"context"
	"errors"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// A server that a setup installs, on Windows: what the app that starts the
// server there says of it.
var bySetup, _ = domain.ReadInstalledBy("setup", "windows", "amd64")

func setupAt(version string) string {
	return "https://updates.ecran.live/releases/" + version + "/" + doubles.SetupName(version, "amd64")
}

// releases has the feed give these two newest lists, each naming the setups
// of its version, and have each setup's file where a server fetches it.
func (f *feed) releases(stable, stableSafe, beta, betaSafe string) {
	files := map[string][]byte{}
	for address, list := range map[string][2]string{stableAt: {stable, stableSafe}, betaAt: {beta, betaSafe}} {
		if list[0] == "" {
			f.mu.Lock()
			delete(f.answers, address)
			f.mu.Unlock()
			continue
		}
		f.givesAt(address, 200, f.signer.NewestWithSetups(domain.ReleaseNamespace, list[0], list[1]))
		files[setupAt(list[0])] = doubles.ASetup(list[0], "amd64")
	}
	f.internet.File = func(address string, _ int64) (int, []byte, error) {
		if file, has := files[address]; has {
			return 200, file, nil
		}
		return 404, nil, nil
	}
}

// installed is a server of a version that a setup installs, with the folder
// its file is kept in.
func (f *feed) installed(version string, files *doubles.UpdateFiles) *acts.Updates {
	updates := f.updates(version)
	updates.Installs(bySetup, f.internet, files, nil)
	return updates
}

// fetchedAt are the addresses a file was fetched at, in order.
func (f *feed) fetchedAt() []string {
	var at []string
	for _, address := range f.asked() {
		if strings.Contains(address, "/releases/") {
			at = append(at, address)
		}
	}
	return at
}

const fetched020 = "version 0.2.0 of the server is fetched, and can be installed; this one is 0.1.0"

func TestAServerThatIsInstalledFetchesTheNewerVersionsFile(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.installed("0.1.0", files)
	if state := updates.State(); !state.Installs || state.Fetch != domain.FetchItself || state.Ready() || len(f.fetchedAt()) != 0 {
		t.Fatalf("before anybody was asked: %+v", state)
	}
	state := first(f, updates)
	if !state.Ready() || state.Fetched.String() != "0.2.0" || state.FetchWhy != nil || !state.Fetching.IsNone() {
		t.Fatalf("after the first ask: %+v", state)
	}
	// From the one host, at the address of its version, by the name the
	// server wrote itself; and kept under that name, alone.
	if at := f.fetchedAt(); !slices.Equal(at, []string{setupAt("0.2.0")}) {
		t.Fatalf("fetched at %v", at)
	}
	for _, fetch := range f.internet.Fetched() {
		if !slices.Equal(fetch.Approved, []string{"updates.ecran.live"}) {
			t.Fatalf("a fetch approved for %v", fetch.Approved)
		}
	}
	if names := files.Names(); !slices.Equal(names, []string{doubles.SetupName("0.2.0", "amd64")}) {
		t.Fatalf("kept: %v", names)
	}
	if !slices.Contains(f.logged(), fetched020) {
		t.Fatalf("the log has %q", f.logged())
	}
	// The line of the file is kept with the list.
	if stable, _ := f.records.UpdatesHeld(); stable.File.Name != doubles.SetupName("0.2.0", "amd64") || stable.File.Size != int64(len(doubles.ASetup("0.2.0", "amd64"))) {
		t.Fatalf("the records keep %+v", stable.File)
	}
	// A file that is kept is not fetched again, and its line not said again.
	f.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	if len(f.fetchedAt()) != 1 || strings.Count(strings.Join(f.logged(), "\n"), "is fetched") != 1 {
		t.Fatalf("a day on: fetched %v, logged %q", f.fetchedAt(), f.logged())
	}
}

// A server that nothing installs fetches no file, whatever the lists name:
// one at a terminal, a package's service, a container.
func TestAServerThatNothingInstallsFetchesNoFile(t *testing.T) {
	f := aFeed()
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.updates("0.1.0")
	updates.Installs(domain.InstalledBy{}, f.internet, &doubles.UpdateFiles{}, nil)
	if state := first(f, updates); !state.Tells() || state.Installs || state.Ready() || !state.File.IsNone() || len(f.fetchedAt()) != 0 {
		t.Fatalf("%+v, fetched %v", state, f.fetchedAt())
	}
	if stable, _ := f.records.UpdatesHeld(); !stable.File.IsNone() {
		t.Fatalf("a line is kept: %+v", stable.File)
	}
	for what, err := range map[string]error{"a fetch": updates.FetchNow(), "an install": updates.Install()} {
		if !errors.Is(err, domain.ErrNoInstaller) {
			t.Errorf("%s: %v", what, err)
		}
	}
	if len(f.fetchedAt()) != 0 || strings.Contains(strings.Join(f.logged(), "\n"), "installed") {
		t.Fatalf("fetched %v, logged %q", f.fetchedAt(), f.logged())
	}
}

// What was fetched is the project's by its line of the signed list alone:
// its size and its SHA-256. Anything else that the feed gives is thrown
// away, under no name, and nothing says that a file is there.
func TestOnlyTheFileTheSignedListNamesIsKept(t *testing.T) {
	setup := doubles.ASetup("0.2.0", "amd64")
	other := []byte(strings.Repeat("x", len(setup)))
	for what, c := range map[string]struct {
		gives func(string, int64) (int, []byte, error)
		why   error
	}{
		"other bytes of the same size": {func(string, int64) (int, []byte, error) { return 200, other, nil }, domain.ErrUpdateFileOther},
		"fewer bytes":                  {func(string, int64) (int, []byte, error) { return 200, setup[:len(setup)-1], nil }, domain.ErrUpdateFileOther},
		"more bytes":                   {func(string, int64) (int, []byte, error) { return 200, append(slices.Clone(setup), 'x'), nil }, domain.ErrUpdateFileOther},
		"no such file":                 {func(string, int64) (int, []byte, error) { return 404, []byte("a page\n"), nil }, domain.ErrUpdateFileNotThere},
		"a redirect":                   {func(string, int64) (int, []byte, error) { return 302, nil, nil }, domain.ErrUpdateFileNotThere},
		"a host that is not reached":   {func(string, int64) (int, []byte, error) { return 0, nil, domain.ErrFetchSilent }, domain.ErrFetchSilent},
		"a file cut short":             {func(string, int64) (int, []byte, error) { return 0, nil, domain.ErrFetchCutShort }, domain.ErrFetchCutShort},
	} {
		f, files := aFeed(), &doubles.UpdateFiles{}
		f.releases("0.2.0", "0.0.1", "", "")
		f.internet.File = c.gives
		updates := f.installed("0.1.0", files)
		state := first(f, updates)
		if state.Ready() || !state.Fetched.IsNone() || state.FetchWhy != c.why || !state.Tells() {
			t.Errorf("%s: %+v", what, state)
		}
		if names := files.Names(); len(names) != 0 {
			t.Errorf("%s: kept %v", what, names)
		}
		logged := strings.Join(f.logged(), "\n")
		if strings.Contains(logged, "is fetched") || !strings.Contains(logged, "could not fetch version 0.2.0 of itself: "+c.why.Error()) {
			t.Errorf("%s: logged %q", what, logged)
		}
		if err := updates.Install(); !errors.Is(err, domain.ErrNothingFetched) {
			t.Errorf("%s: an install of nothing: %v", what, err)
		}
	}
}

// A file that kept nothing is fetched again by itself an hour on and not
// before; and the owner's press fetches it now.
func TestAFileThatWasNotKeptIsFetchedAgain(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	has := f.internet.File
	f.internet.File = nil
	updates := f.installed("0.1.0", files)
	if state := first(f, updates); !errors.Is(state.FetchWhy, domain.ErrUpdateFileNotThere) {
		t.Fatalf("%+v", state)
	}
	f.internet.File = has
	f.clock.Advance(domain.UpdateFileAgain - domain.UpdatesApart)
	updates.Tick(context.Background())
	if len(f.fetchedAt()) != 1 || updates.State().Ready() {
		t.Fatalf("fetched again before its time: %v", f.fetchedAt())
	}
	f.clock.Advance(domain.UpdatesApart)
	updates.Tick(context.Background())
	if state := updates.State(); len(f.fetchedAt()) != 2 || !state.Ready() || state.FetchWhy != nil {
		t.Fatalf("an hour on: %+v, fetched %v", state, f.fetchedAt())
	}

	// The press: now, but not two fetches within the least time.
	g, again := aFeed(), &doubles.UpdateFiles{}
	g.releases("0.2.0", "0.0.1", "", "")
	gHas := g.internet.File
	g.internet.File = nil
	pressed := g.installed("0.1.0", again)
	first(g, pressed)
	g.internet.File = gHas
	if err := pressed.FetchNow(); err != nil {
		t.Fatal(err)
	}
	pressed.Tick(context.Background())
	if len(g.fetchedAt()) != 1 {
		t.Fatalf("a press within the least time fetched: %v", g.fetchedAt())
	}
	g.clock.Advance(domain.UpdatesApart)
	if err := pressed.FetchNow(); err != nil {
		t.Fatal(err)
	}
	select {
	case <-pressed.Wake():
	default:
		t.Fatal("a press did not wake the server's clock")
	}
	pressed.Tick(context.Background())
	if state := pressed.State(); len(g.fetchedAt()) != 2 || !state.Ready() {
		t.Fatalf("after the press: %+v, fetched %v", state, g.fetchedAt())
	}
	// With its file kept there is nothing to fetch.
	if err := pressed.FetchNow(); !errors.Is(err, domain.ErrNothingToFetch) {
		t.Fatalf("a press with the file kept: %v", err)
	}
}

// A list's line that says more than the server fetches asks nobody.
func TestAFileLargerThanTheMostIsNotFetched(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	list := []byte("ecran-release 1\nversion 0.2.0\nday 2026-01-31\nsafe 0.0.1\n" + strings.Repeat("ab", 32) + "  268435457  " + doubles.SetupName("0.2.0", "amd64") + "\n")
	f.gives(200, append(list, f.signer.Sign(domain.ReleaseNamespace, list)...))
	state := first(f, f.installed("0.1.0", files))
	if !errors.Is(state.FetchWhy, domain.ErrUpdateFileTooLarge) || len(f.fetchedAt()) != 0 || state.Ready() {
		t.Fatalf("%+v, fetched %v", state, f.fetchedAt())
	}
}

// What is fetched is what the owner chose to be told of: every newer
// version, only one that mends the version that runs, or nothing.
func TestWhatIsFetchedIsWhatTheOwnerIsToldOf(t *testing.T) {
	for what, c := range map[string]struct {
		own, check, channel string
		want                string
	}{
		"every release":                        {"0.1.0", "all", "stable", "0.2.1"},
		"every release, the betas too":         {"0.2.1", "all", "beta", "0.3.0-beta.2"},
		"security fixes, and its own is safe":  {"0.2.1", "security", "beta", ""},
		"security fixes, and its own is not":   {"0.2.0", "security", "stable", "0.2.1"},
		"every release, and its own is unsafe": {"0.2.0", "all", "beta", "0.2.1"},
		"nothing":                              {"0.1.0", "off", "stable", ""},
	} {
		f, files := aFeed(), &doubles.UpdateFiles{}
		f.releases("0.2.1", "0.2.1", "0.3.0-beta.2", "0.2.1")
		f.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.UpdateCheck(c.check), Channel: domain.UpdateChannel(c.channel)}, f.clock.Now())
		state := first(f, f.installed(c.own, files))
		var want []string
		if c.want != "" {
			want = []string{setupAt(c.want)}
		}
		if at := f.fetchedAt(); !slices.Equal(at, want) || state.Ready() != (c.want != "") {
			t.Errorf("%s: fetched %v, %+v", what, at, state)
		}
	}
}

// Fetching by itself is a switch of the owner's, on until they say
// otherwise. Switched off, nothing is fetched but on a press, and a file
// that was fetched goes; switched on again, it is fetched.
func TestFetchingByItselfIsTheOwnersSwitch(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.installed("0.1.0", files)
	if !first(f, updates).Ready() {
		t.Fatal("not fetched by itself")
	}
	// The form's box not ticked.
	if err := updates.Choose("all", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	if state := updates.State(); state.Fetch != domain.FetchPress || state.Ready() || len(files.Names()) != 0 {
		t.Fatalf("switched off: %+v, kept %v", state, files.Names())
	}
	if choice, _ := f.records.UpdateChoice(); choice.Fetch != domain.FetchPress {
		t.Fatalf("kept: %+v", choice)
	}
	f.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	if len(f.fetchedAt()) != 1 || updates.State().Ready() {
		t.Fatalf("fetched by itself though switched off: %v", f.fetchedAt())
	}
	if err := updates.FetchNow(); err != nil {
		t.Fatal(err)
	}
	updates.Tick(context.Background())
	if state := updates.State(); len(f.fetchedAt()) != 2 || !state.Ready() {
		t.Fatalf("after a press: %+v", state)
	}
	// A file fetched on a press stays while the switch stays off.
	if err := updates.Choose("all", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	if !updates.State().Ready() {
		t.Fatal("a file fetched on a press went with a choice that changed nothing")
	}
	// A word the form does not say is no choice.
	if err := updates.Choose("all", "stable", "always", ""); !errors.Is(err, domain.ErrNotAnUpdateChoice) {
		t.Fatalf("%v", err)
	}
	// Chosen to hear nothing: the file goes.
	if err := updates.Choose("off", "stable", "itself", ""); err != nil {
		t.Fatal(err)
	}
	if state := updates.State(); state.Ready() || len(files.Names()) != 0 {
		t.Fatalf("chosen to hear nothing: %+v, kept %v", state, files.Names())
	}
	// And switched on again, it is fetched as soon as the clock looks.
	if err := updates.Choose("all", "stable", "itself", ""); err != nil {
		t.Fatal(err)
	}
	f.clock.Advance(domain.UpdatesApart)
	updates.Tick(context.Background())
	if state := updates.State(); !state.Ready() || state.Fetch != domain.FetchItself {
		t.Fatalf("switched on again: %+v", state)
	}

	// Where nothing installs, the form has no box, and what the records say
	// of the fetching is not changed by a form without one.
	g := aFeed()
	g.records.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchItself}, g.clock.Now())
	bare := g.updates("0.1.0")
	if err := bare.Choose("security", "stable", "", ""); err != nil {
		t.Fatal(err)
	}
	if choice, _ := g.records.UpdateChoice(); choice.Fetch != domain.FetchItself || choice.Check != domain.CheckSecurity {
		t.Fatalf("kept: %+v", choice)
	}
}

// A newer release takes a kept file's place: the older goes, and the newer
// is fetched.
func TestANewerReleaseTakesTheKeptFilesPlace(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.installed("0.1.0", files)
	first(f, updates)
	f.releases("0.3.0", "0.0.1", "", "")
	f.clock.Advance(domain.UpdatesEvery)
	updates.Tick(context.Background())
	state := updates.State()
	if !state.Ready() || state.Fetched.String() != "0.3.0" || !slices.Equal(files.Names(), []string{doubles.SetupName("0.3.0", "amd64")}) {
		t.Fatalf("%+v, kept %v", state, files.Names())
	}
	// The newer one's file is not there yet: the older is gone all the
	// same, since it is no longer the one to install.
	g, other := aFeed(), &doubles.UpdateFiles{}
	g.releases("0.2.0", "0.0.1", "", "")
	later := g.installed("0.1.0", other)
	first(g, later)
	g.releases("0.3.0", "0.0.1", "", "")
	g.internet.File = nil
	g.clock.Advance(domain.UpdatesEvery)
	later.Tick(context.Background())
	if state := later.State(); state.Ready() || len(other.Names()) != 0 || !errors.Is(state.FetchWhy, domain.ErrUpdateFileNotThere) {
		t.Fatalf("%+v, kept %v", state, other.Names())
	}
}

// Over a start: a kept file that is still the one to be had, by its bytes
// read anew, is said again and nobody is asked; anything else in the folder
// goes.
func TestWhatIsKeptOfAFileOverAStart(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	first(f, f.installed("0.1.0", files))
	asked := len(f.asked())

	again := f.installed("0.1.0", files)
	if state := again.State(); !state.Ready() || len(f.asked()) != asked {
		t.Fatalf("after a start: %+v, asked %v", state, f.asked()[asked:])
	}
	if n := strings.Count(strings.Join(f.logged(), "\n"), fetched020); n != 2 {
		t.Fatalf("the line was said %d times over two starts: %q", n, f.logged())
	}

	// The file was changed where it is kept: it is gone, and fetched anew.
	files.Put(doubles.SetupName("0.2.0", "amd64"), []byte("somebody else's program\n"))
	changed := f.installed("0.1.0", files)
	if state := changed.State(); state.Ready() || len(files.Names()) != 0 {
		t.Fatalf("a file that was changed: %+v, kept %v", state, files.Names())
	}
	if !first(f, changed).Ready() {
		t.Fatal("not fetched anew")
	}

	// The server that starts is that version: the file goes, and nothing
	// says that one is there.
	before := len(f.logged())
	newer := f.installed("0.2.0", files)
	if state := newer.State(); state.Ready() || len(files.Names()) != 0 || len(f.logged()) != before {
		t.Fatalf("the newer server: %+v, kept %v", state, files.Names())
	}
	// A server that nothing installs leaves the folder as it is: it is told
	// of none.
	files.Put("a-file", []byte("x"))
	f.updates("0.1.0").Installs(domain.InstalledBy{}, f.internet, files, nil)
	if len(files.Names()) != 1 {
		t.Fatal("a server that nothing installs emptied the folder")
	}
	// One that was switched off keeps no file.
	off := acts.NewUpdates(false, "0.1.0", f.signer.Keys(), f.records, f.internet, f.clock, f.logf)
	off.Installs(bySetup, f.internet, files, nil)
	if len(files.Names()) != 0 || off.State().Ready() {
		t.Fatalf("a server switched off keeps %v", files.Names())
	}
}

// On a Mac what is fetched is the release's image, one for both processors,
// by the name the server writes itself and from under the version at the
// feed; and the app there that cannot install where it is has nothing
// fetched for it, and is known as that.
func TestAMacsImageIsFetchedAndAnAppThatInstallsByHandFetchesNothing(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	f.internet.File = func(string, int64) (int, []byte, error) { return 200, doubles.AnImage("0.2.0"), nil }
	byImage, _ := domain.ReadInstalledBy("image", "darwin", "arm64")
	updates := f.updates("0.1.0")
	updates.Installs(byImage, f.internet, files, nil)
	state := first(f, updates)
	if !state.Ready() || state.ByHand || !slices.Equal(files.Names(), []string{doubles.ImageName("0.2.0")}) {
		t.Fatalf("%+v, kept %v", state, files.Names())
	}
	if at := f.fetchedAt(); len(at) != 1 || at[0] != "https://updates.ecran.live/releases/0.2.0/ecran-server-0.2.0-macos.dmg" {
		t.Fatalf("fetched at %v", at)
	}

	g, none := aFeed(), &doubles.UpdateFiles{}
	g.releases("0.2.0", "0.0.1", "", "")
	byHand, _ := domain.ReadInstalledBy("hand", "darwin", "arm64")
	stuck := g.updates("0.1.0")
	stuck.Installs(byHand, g.internet, none, nil)
	state = first(g, stuck)
	if !state.ByHand || state.Installs || state.Ready() || !state.Tells() || len(g.fetchedAt()) != 0 || len(none.Names()) != 0 {
		t.Fatalf("by hand: %+v, fetched %v, kept %v", state, g.fetchedAt(), none.Names())
	}
	if err := stuck.FetchNow(); !errors.Is(err, domain.ErrNoInstaller) {
		t.Fatalf("a fetch asked for where it is by hand: %v", err)
	}
}

// A file's line that was kept is the one of the file installed here, by the
// name the server writes itself, or it is not used: records carried from a
// machine of another processor fetch nothing by them.
func TestAKeptLineOfAnotherFileIsNotUsed(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	arm, _ := domain.ReadInstalledBy("setup", "windows", "arm64")
	there := f.updates("0.1.0")
	there.Installs(arm, f.internet, &doubles.UpdateFiles{}, nil)
	first(f, there)
	if stable, _ := f.records.UpdatesHeld(); stable.File.Name != doubles.SetupName("0.2.0", "arm64") {
		t.Fatalf("%+v", stable.File)
	}
	before := len(f.fetchedAt())
	here := f.installed("0.1.0", files)
	if state := here.State(); !state.File.IsNone() || state.Ready() || !state.Tells() {
		t.Fatalf("a line of another processor's file: %+v", state)
	}
	// The clock looks before the feed is asked again: nothing is fetched.
	here.Tick(context.Background())
	if len(f.fetchedAt()) != before {
		t.Fatalf("fetched by a line of another file: %v", f.fetchedAt()[before:])
	}
	// Its own list, asked for, names its own.
	if state := first(f, here); !state.Ready() || !slices.Equal(files.Names(), []string{doubles.SetupName("0.2.0", "amd64")}) {
		t.Fatalf("%+v, kept %v", state, files.Names())
	}
}

// Where the file cannot be written, the page says that it could not, and
// the log why: the page's sentence names no folder of the machine's.
func TestAFileThatCannotBeKeptSaysSo(t *testing.T) {
	f := aFeed()
	f.releases("0.2.0", "0.0.1", "", "")
	files := &doubles.UpdateFiles{Full: errors.New("write /a/folder/of/the/machine: no space left")}
	state := first(f, f.installed("0.1.0", files))
	if state.FetchWhy != domain.ErrUpdateFileNotKept || state.Ready() {
		t.Fatalf("%+v", state)
	}
	if logged := strings.Join(f.logged(), "\n"); !strings.Contains(logged, "the file of version 0.2.0 could not be kept: write /a/folder") {
		t.Fatalf("logged %q", logged)
	}
}

const install020 = "version 0.2.0 of the server is to be installed now; this one is 0.1.0"

// The owner's word to install is passed on in one line of the log, once,
// and only of a file that is kept and is still the list's by its bytes.
func TestTheOwnersWordToInstallIsPassedOn(t *testing.T) {
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	updates := f.installed("0.1.0", files)
	if err := updates.Install(); !errors.Is(err, domain.ErrNothingFetched) {
		t.Fatalf("before a file is kept: %v", err)
	}
	first(f, updates)
	said := func() int { return strings.Count(strings.Join(f.logged(), "\n"), install020) }
	if said() != 0 {
		t.Fatal("said before anybody asked")
	}
	if err := updates.Install(); err != nil {
		t.Fatal(err)
	}
	if state := updates.State(); said() != 1 || state.Installing.String() != "0.2.0" || state.InstallAsked.IsZero() {
		t.Fatalf("said %d times, %+v", said(), state)
	}
	// A second press within the least time says nothing more.
	if err := updates.Install(); err != nil || said() != 1 {
		t.Fatalf("a second press: %v, said %d times", err, said())
	}
	f.clock.Advance(domain.UpdatesApart)
	if err := updates.Install(); err != nil || said() != 2 {
		t.Fatalf("a press after the least time: %v, said %d times", err, said())
	}

	// The file is not the list's any more: thrown away, nothing said.
	files.Put(doubles.SetupName("0.2.0", "amd64"), []byte("somebody else's program\n"))
	f.clock.Advance(domain.UpdatesApart)
	if err := updates.Install(); !errors.Is(err, domain.ErrUpdateFileOther) || said() != 2 {
		t.Fatalf("a file that was changed: %v, said %d times", err, said())
	}
	if state := updates.State(); state.Ready() || len(files.Names()) != 0 || !state.Installing.IsNone() {
		t.Fatalf("%+v, kept %v", state, files.Names())
	}
}

// Fetching and installing are the signed-in owner's.
func TestAFileIsTheSignedInOwnersToFetchAndInstall(t *testing.T) {
	b, token := owned(t)
	f, files := aFeed(), &doubles.UpdateFiles{}
	f.releases("0.2.0", "0.0.1", "", "")
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	for what, err := range map[string]error{"a fetch": server.FetchUpdate(token), "an install": server.InstallUpdate(token)} {
		if !errors.Is(err, domain.ErrNoInstaller) {
			t.Errorf("%s on a server nothing asks for: %v", what, err)
		}
	}
	updates := f.installed("0.1.0", files)
	server.ToldBy(updates)
	first(f, updates)
	for what, err := range map[string]error{"a fetch": server.FetchUpdate("no sign-in"), "an install": server.InstallUpdate("no sign-in")} {
		if !errors.Is(err, domain.ErrNotSignedIn) {
			t.Errorf("%s without a sign-in: %v", what, err)
		}
	}
	if strings.Contains(strings.Join(f.logged(), "\n"), install020) {
		t.Fatal("an install was passed on without a sign-in")
	}
	if err := server.InstallUpdate(token); err != nil || !strings.Contains(strings.Join(f.logged(), "\n"), install020) {
		t.Fatalf("%v, logged %q", err, f.logged())
	}
	if state, err := server.State(token); err != nil || state.Updates.Installing.String() != "0.2.0" {
		t.Fatalf("%+v %v", state.Updates, err)
	}
}
