package domain

import (
	"strings"
	"testing"
	"time"
)

// What installs a newer version is said by what started the server, and a
// word is taken only where a release has such a file.
func TestWhatInstallsIsAWordWhereAReleaseHasItsFile(t *testing.T) {
	for _, processor := range []string{"amd64", "arm64"} {
		by, ok := ReadInstalledBy("setup", "windows", processor)
		if !ok || !by.Any() || by.Installer != InstallerSetup || by.Processor != processor {
			t.Fatalf("a setup on Windows, %s: %+v %v", processor, by, ok)
		}
		if name := by.File(ReleaseVersion{0, 2, 0, 3}); name != "ecran-server-0.2.0-beta.3-windows-"+processor+"-setup.exe" || !isReleaseName(name) {
			t.Fatalf("its file: %q", name)
		}
	}
	// A Mac's image is one for both of its processors.
	for _, processor := range []string{"amd64", "arm64"} {
		by, ok := ReadInstalledBy("image", "darwin", processor)
		if !ok || !by.Any() || by.ByHand() || by.Installer != InstallerImage {
			t.Fatalf("an image on a Mac, %s: %+v %v", processor, by, ok)
		}
		if name := by.File(ReleaseVersion{0, 2, 0, 3}); name != "ecran-server-0.2.0-beta.3-macos.dmg" || !isReleaseName(name) {
			t.Fatalf("its file: %q", name)
		}
	}
	// The app on a Mac that cannot install where it is: nothing installs,
	// nothing is fetched, and it is known as that.
	if by, ok := ReadInstalledBy("hand", "darwin", "arm64"); !ok || by.Any() || !by.ByHand() || by.File(ReleaseVersion{0, 2, 0, 3}) != "" {
		t.Fatalf("by hand on a Mac: %+v %v", by, ok)
	}
	for what, c := range map[string][3]string{
		"an image on Windows":         {"image", "windows", "amd64"},
		"an image on Linux":           {"image", "linux", "arm64"},
		"by hand on Windows":          {"hand", "windows", "amd64"},
		"by hand on Linux":            {"hand", "linux", "amd64"},
		"an image, no such processor": {"image", "darwin", "386"},
		"a setup on Linux":            {"setup", "linux", "amd64"},
		"a setup on a Mac":            {"setup", "darwin", "arm64"},
		"a processor with no setup":   {"setup", "windows", "386"},
		"another word":                {"installer", "windows", "amd64"},
		"a word in capital letters":   {"Setup", "windows", "amd64"},
		"a word with a path":          {"../setup", "windows", "amd64"},
		"no word":                     {"", "windows", "amd64"},
		"a processor that is a path":  {"setup", "windows", "../amd64"},
	} {
		if by, ok := ReadInstalledBy(c[0], c[1], c[2]); ok || by.Any() {
			t.Errorf("%s: read as %+v", what, by)
		}
	}
	// Nothing installs: no file, whatever the version.
	if name := (InstalledBy{}).File(ReleaseVersion{0, 2, 0, 0}); name != "" {
		t.Fatalf("nothing installs, and its file is %q", name)
	}
	by, _ := ReadInstalledBy("setup", "windows", "amd64")
	if name := by.File(ReleaseVersion{}); name != "" {
		t.Fatalf("the version of no release has the file %q", name)
	}
	if at := UpdateFileAddress(ReleaseVersion{0, 2, 0, 3}, by.File(ReleaseVersion{0, 2, 0, 3})); at != "https://updates.ecran.live/releases/0.2.0-beta.3/ecran-server-0.2.0-beta.3-windows-amd64-setup.exe" {
		t.Fatalf("where it is fetched: %q", at)
	}
	if _, err := ReadFetchAddress(UpdateFileAddress(ReleaseVersion{0, 2, 0, 3}, by.File(ReleaseVersion{0, 2, 0, 3})), []string{UpdatesHost}); err != nil {
		t.Fatalf("the address is none a fetch takes: %v", err)
	}
}

// When a file is fetched, as the records say it and as the page's form
// does: records that say nothing are from before a server fetched, and a
// box that is not ticked says nothing.
func TestTheWordsOfWhenAFileIsFetched(t *testing.T) {
	for given, want := range map[string]UpdateFetch{"": FetchItself, "itself": FetchItself, "press": FetchPress} {
		if fetch, ok := ReadUpdateFetch(given); !ok || fetch != want {
			t.Errorf("the records' %q: %q %v", given, fetch, ok)
		}
	}
	for given, want := range map[string]UpdateFetch{"": FetchPress, "itself": FetchItself} {
		if fetch, ok := FormUpdateFetch(given); !ok || fetch != want {
			t.Errorf("the form's %q: %q %v", given, fetch, ok)
		}
	}
	for _, given := range []string{"Itself", "on", "press ", "always"} {
		if _, ok := ReadUpdateFetch(given); ok {
			t.Errorf("the records' %q is read", given)
		}
	}
	for _, given := range []string{"press", "on", "Itself"} {
		if _, ok := FormUpdateFetch(given); ok {
			t.Errorf("the form's %q is read", given)
		}
	}
}

// Of a list's files the server keeps the one line of the file that is
// installed where it runs, by the name it wrote itself.
func TestAHeldListKeepsTheLineOfTheFileInstalledHere(t *testing.T) {
	hash := strings.Repeat("cd", 32)
	list := "ecran-release 1\nversion 0.2.0\nday 2026-01-31\nsafe 0.1.0\n" +
		hash + "  300  ecran-server-0.2.0-windows-amd64-setup.exe\n" +
		strings.Repeat("ab", 32) + "  200  ecran-server-0.2.0-windows-amd64.exe\n" +
		strings.Repeat("ef", 32) + "  400  ecran-server-0.2.0-windows-arm64-setup.exe\n"
	release, err := ReadRelease([]byte(list))
	if err != nil {
		t.Fatal(err)
	}
	by, _ := ReadInstalledBy("setup", "windows", "amd64")
	held := release.Held(by.File(release.Version))
	if held.File != (ReleaseFile{Name: "ecran-server-0.2.0-windows-amd64-setup.exe", Size: 300, SHA256: hash}) {
		t.Fatalf("the line kept: %+v", held.File)
	}
	if !held.File.Holds(300, hash) || held.File.Holds(301, hash) || held.File.Holds(300, strings.Repeat("ab", 32)) {
		t.Fatal("a file is held to its line by its size and its hash, both")
	}
	// Nothing installs, or the list names no such file: no line, and no
	// file is the one of no line.
	for what, name := range map[string]string{"nothing installs": "", "a file the list does not name": "ecran-server-0.2.0-windows-386-setup.exe"} {
		if none := release.Held(name); !none.File.IsNone() || none.File.Holds(0, "") || none.Version != release.Version {
			t.Errorf("%s: %+v", what, none)
		}
	}
	// As it is read back from where it is kept.
	if file, ok := ReadHeldFile(held.File.Name, 300, hash); !ok || file != held.File {
		t.Fatalf("%+v %v", file, ok)
	}
	for what, c := range map[string]struct {
		name, hash string
		size       int64
	}{
		"a name with a folder":        {"../ecran-server-0.2.0-windows-amd64-setup.exe", hash, 300},
		"a name with a backslash":     {`a\b.exe`, hash, 300},
		"a name that begins with dot": {".setup.exe", hash, 300},
		"no name":                     {"", hash, 300},
		"a hash in capital letters":   {"a.exe", strings.Repeat("CD", 32), 300},
		"a short hash":                {"a.exe", "cd", 300},
		"no size":                     {"a.exe", hash, 0},
		"a size beyond a list's":      {"a.exe", hash, releaseSizeMost + 1},
	} {
		if file, ok := ReadHeldFile(c.name, c.size, c.hash); ok {
			t.Errorf("%s: read as %+v", what, file)
		}
	}
}

// The file to be had is that of the version the owner is told of, and of no
// other: none where nothing installs here, none where the owner is told of
// nothing.
func TestTheFileToBeHadIsThatOfTheVersionToldOf(t *testing.T) {
	day := time.Date(2026, 1, 31, 0, 0, 0, 0, time.UTC)
	file := func(version string) ReleaseFile {
		return ReleaseFile{Name: "ecran-server-" + version + "-windows-amd64-setup.exe", Size: 300, SHA256: strings.Repeat("cd", 32)}
	}
	held := func(kind UpdateChannel, version, safe string) HeldRelease {
		h, ok := ReadHeldRelease(kind, version, safe, day)
		if !ok {
			t.Fatalf("%s %s is no list", version, safe)
		}
		return h.With(file(version))
	}
	own := func(version string) ReleaseVersion {
		v, _ := ReadReleaseVersion(version)
		return v
	}
	stable, beta := held(ChannelStable, "0.2.1", "0.2.1"), held(ChannelBeta, "0.3.0-beta.2", "0.2.1")
	for what, c := range map[string]struct {
		u    Updates
		want string
	}{
		"every release, the stable ones":        {Updates{Own: own("0.2.1"), Installs: true, Check: CheckAll, Channel: ChannelStable}, ""},
		"every release, a newer stable one":     {Updates{Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable}, "0.2.1"},
		"every release, the betas too":          {Updates{Own: own("0.2.1"), Installs: true, Check: CheckAll, Channel: ChannelBeta}, "0.3.0-beta.2"},
		"security fixes, and none for its own":  {Updates{Own: own("0.2.1"), Installs: true, Check: CheckSecurity, Channel: ChannelBeta}, ""},
		"security fixes, and one for its own":   {Updates{Own: own("0.2.0"), Installs: true, Check: CheckSecurity, Channel: ChannelBeta}, "0.2.1"},
		"every release, and one mends its own":  {Updates{Own: own("0.2.0"), Installs: true, Check: CheckAll, Channel: ChannelBeta}, "0.2.1"},
		"nothing is told":                       {Updates{Own: own("0.1.0"), Installs: true, Check: CheckOff, Channel: ChannelStable}, ""},
		"whoever started it switched it off":    {Updates{Own: own("0.1.0"), Installs: true, Off: true, Check: CheckAll, Channel: ChannelStable}, ""},
		"nothing installs here":                 {Updates{Own: own("0.1.0"), Check: CheckAll, Channel: ChannelStable}, ""},
		"its file is kept already":              {Updates{Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable, Fetched: own("0.2.1")}, ""},
		"the file of an older version is kept":  {Updates{Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable, Fetched: own("0.2.0")}, "0.2.1"},
		"a beta that a newer beta's file mends": {Updates{Own: own("0.3.0-beta.1"), Installs: true, Check: CheckSecurity, Channel: ChannelStable}, ""},
	} {
		u := c.u.Hearing(stable, beta)
		version, wanted := u.ToFetch()
		// Where the owner is told of nothing, or nothing installs, there
		// is no file to be had at all.
		if (!u.Tells() || !u.Installs) && !u.File.IsNone() {
			t.Errorf("%s: the file %+v", what, u.File)
		}
		if c.want == "" {
			if wanted || !version.IsNone() {
				t.Errorf("%s: to fetch %s", what, version)
			}
			continue
		}
		if !wanted || version.String() != c.want || u.File != file(c.want) || u.Ready() {
			t.Errorf("%s: to fetch %s (%v), the file %+v", what, version, wanted, u.File)
		}
	}
	// A list that names no file of the kind installed here: the owner is
	// told of the version, and nothing is to be fetched.
	bare, _ := ReadHeldRelease(ChannelStable, "0.2.1", "0.2.1", day)
	u := Updates{Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable}.Hearing(bare, HeldRelease{})
	if _, wanted := u.ToFetch(); wanted || !u.Tells() || !u.File.IsNone() {
		t.Fatalf("a list with no such file: %+v", u)
	}
	// Ready is the file of the very version told of, kept.
	ready := Updates{Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable, Fetched: own("0.2.1")}.Hearing(stable, beta)
	if !ready.Ready() {
		t.Fatal("the file of the version told of is kept, and is not ready")
	}
	for what, not := range map[string]Updates{
		"another version's": {Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable, Fetched: own("0.2.0")},
		"nothing told":      {Own: own("0.1.0"), Installs: true, Check: CheckOff, Channel: ChannelStable, Fetched: own("0.2.1")},
		"nothing installs":  {Own: own("0.1.0"), Check: CheckAll, Channel: ChannelStable, Fetched: own("0.2.1")},
		"none kept":         {Own: own("0.1.0"), Installs: true, Check: CheckAll, Channel: ChannelStable},
	} {
		if not.Hearing(stable, beta).Ready() {
			t.Errorf("%s: ready", what)
		}
	}
}

// When a fetched version is installed is the press alone until its owner
// says otherwise, and the box says one word.
func TestTheWordsOfWhenAVersionIsInstalled(t *testing.T) {
	if install, ok := ReadUpdateInstall(""); !ok || install != InstallPress {
		t.Fatalf("nothing said: %q %v", install, ok)
	}
	if install, ok := ReadUpdateInstall("itself"); !ok || install != InstallItself {
		t.Fatalf("itself: %q %v", install, ok)
	}
	for _, given := range []string{"press", "always", "Itself", "itself ", "on", "true"} {
		if install, ok := ReadUpdateInstall(given); ok || install != InstallPress {
			t.Errorf("%q is read as %q", given, install)
		}
	}
	at := time.Date(2030, 1, 31, 3, 0, 0, 0, time.UTC)
	if try, ok := ReadInstallTry("0.2.0-beta.3", at); !ok || try.IsNone() || try.Version != (ReleaseVersion{0, 2, 0, 3}) || !try.At.Equal(at) {
		t.Fatalf("a try: %+v %v", try, ok)
	}
	for what, c := range map[string]struct {
		version string
		at      time.Time
	}{
		"no version":           {"", at},
		"the version of none":  {"0.0.0", at},
		"a word for a version": {"newest", at},
		"no moment":            {"0.2.0", time.Time{}},
	} {
		if try, ok := ReadInstallTry(c.version, c.at); ok || !try.IsNone() {
			t.Errorf("%s is read as a try: %+v", what, try)
		}
	}
}

// A version is installed by the server's own word only where all of it
// holds: the owner switched that on, the file is kept and held, no device
// has played for InstallQuiet, the version was not tried by itself before,
// and the word was not said a moment ago.
func TestAVersionIsInstalledByItselfOnlyWhereAllOfItHolds(t *testing.T) {
	now := time.Date(2030, 1, 31, 3, 0, 0, 0, time.UTC)
	newer, own := ReleaseVersion{0, 2, 0, 0}, ReleaseVersion{0, 1, 0, 0}
	ready := Updates{Own: own, Check: CheckAll, Channel: ChannelStable, Newest: newer, Installs: true,
		File: ReleaseFile{Name: "ecran-server-0.2.0-macos.dmg", Size: 1, SHA256: strings.Repeat("a", 64)}, Fetched: newer, Install: InstallItself}
	quiet := Quiet{Since: now.Add(-InstallQuiet)}
	if !ready.Ready() || !ready.ByItself(now, quiet) {
		t.Fatalf("all of it holds, and nothing is installed: %+v", ready)
	}
	for what, c := range map[string]struct {
		change func(*Updates)
		quiet  Quiet
	}{
		"the owner did not switch it on":  {func(u *Updates) { u.Install = InstallPress }, quiet},
		"no file is kept":                 {func(u *Updates) { u.Fetched = ReleaseVersion{} }, quiet},
		"the kept file is another's":      {func(u *Updates) { u.Fetched = ReleaseVersion{0, 1, 5, 0} }, quiet},
		"nothing installs here":           {func(u *Updates) { u.Installs = false }, quiet},
		"the owner hears of nothing":      {func(u *Updates) { u.Check = CheckOff }, quiet},
		"whoever started it said not to":  {func(u *Updates) { u.Off = true }, quiet},
		"a device plays":                  {func(*Updates) {}, Quiet{Plays: true, Since: now.Add(-24 * time.Hour)}},
		"a play ended a second too late":  {func(*Updates) {}, Quiet{Since: now.Add(-InstallQuiet + time.Second)}},
		"a play ended a moment ago":       {func(*Updates) {}, Quiet{Since: now}},
		"nothing is known of the plays":   {func(*Updates) {}, Quiet{}},
		"the version was tried by itself": {func(u *Updates) { u.Tried = InstallTry{Version: newer, At: now.Add(-48 * time.Hour)} }, quiet},
		"the word was said a moment ago":  {func(u *Updates) { u.InstallAsked = now.Add(-UpdatesApart + time.Second) }, quiet},
	} {
		changed := ready
		c.change(&changed)
		if changed.ByItself(now, c.quiet) {
			t.Errorf("%s, and the version is installed by itself", what)
		}
	}
	// An older version that was tried does not hold a newer one back, and a
	// word said longer ago does not either.
	later := ready
	later.Tried, later.InstallAsked = InstallTry{Version: ReleaseVersion{0, 1, 5, 0}, At: now.Add(-time.Hour)}, now.Add(-UpdatesApart)
	if !later.ByItself(now, quiet) {
		t.Fatal("an older try holds a newer version back")
	}
	// Only where its own version is below the lowest safe one, for an owner
	// who chose security fixes.
	security := ready
	security.Check = CheckSecurity
	if security.ByItself(now, quiet) {
		t.Fatal("a release that mends nothing is installed for an owner who chose security fixes")
	}
	security.Safe, security.Mends = newer, newer
	if !security.ByItself(now, quiet) {
		t.Fatal("a security fix is not installed by itself")
	}

	// What the page says afterwards: the version that runs was installed by
	// itself, or one was tried and the server still runs.
	tried := ready
	tried.Tried = InstallTry{Version: newer, At: now}
	if !tried.TriedItself() || tried.InstalledItself() || ready.TriedItself() || ready.InstalledItself() {
		t.Fatalf("a try that left the server running: %+v", tried)
	}
	after := Updates{Own: newer, Check: CheckAll, Channel: ChannelStable, Newest: newer, Installs: true, Tried: tried.Tried}
	if !after.InstalledItself() || after.TriedItself() {
		t.Fatalf("the newer server: %+v", after)
	}
	if (Updates{}).InstalledItself() || (Updates{Own: newer}).InstalledItself() {
		t.Fatal("a server that nothing installed by itself says it was")
	}
}
