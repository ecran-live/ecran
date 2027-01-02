package main

import (
	"crypto/sha256"
	"encoding/hex"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// The list a release is signed over is written by the release's script and
// read by the server: the two are held together here. The script is bash's,
// and is run where a release is made, which is not on Windows.
func TestTheListTheScriptWritesIsOneTheServerReads(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("the release's script is not run on Windows")
	}
	bash, err := exec.LookPath("bash")
	if err != nil {
		t.Skip("no bash to run the release's script with")
	}
	script := filepath.Join("..", "..", "..", "..", "..", "tools", "release.sh")
	folder := t.TempDir()
	programs := map[string]string{
		"ecran-server-0.1.0-windows-amd64.exe": "a program for Windows\n",
		"ecran-server-0.1.0-linux-amd64":       "a program for Linux, of another length\n",
		"ecran-server-0.1.0-macos-arm64":       "",
		// The Mac's disk image is a line of the list as a program is.
		"ecran-server-0.1.0-macos.dmg": "an image, made on one machine\n",
		// And what a Linux machine installs from: a package, and the image
		// of a container.
		"ecran-server-0.1.0-linux-arm64.deb":       "a package\n",
		"ecran-server-0.1.0-linux-arm64-image.tar": "an image of a container\n",
		// And what a Windows machine installs from: the app that starts the
		// server there, which is its own setup.
		"ecran-server-0.1.0-windows-amd64-setup.exe": "a setup\n",
		// And an app: the product by its bare name, at this version.
		"ecran-0.1.0-macos.dmg": "the image of the app for a Mac\n",
	}
	for name, bytes := range programs {
		if bytes == "" {
			bytes = strings.Repeat("\x00\xff", 70000)
			programs[name] = bytes
		}
		if err := os.WriteFile(filepath.Join(folder, name), []byte(bytes), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	// What is no file of this release is not listed: the list itself and
	// its signature, an image that was not sent to Apple, another version's
	// file, and whatever else is in the folder.
	for _, name := range []string{"ecran-0.1.0.txt", "ecran-0.1.0.txt.sig", "not-notarized-ecran-0.1.0-macos.dmg", "ecran-0.2.0-macos.dmg", "notes"} {
		if err := os.WriteFile(filepath.Join(folder, name), []byte("not a program\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	// The lowest safe versions are a test's own here: the kept file's change
	// with the releases.
	floors := filepath.Join(t.TempDir(), "floors")
	floorsAre := func(text string) {
		t.Helper()
		if err := os.WriteFile(floors, []byte(text), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	floorsAre("stable 0.0.9\nbeta 0.1.0-beta.1\n")
	written, err := exec.Command(bash, script, "list", "0.1.0", "2026-01-31", folder, floors).Output()
	if err != nil {
		t.Fatalf("the script: %v", err)
	}
	release, err := domain.ReadRelease(written)
	if err != nil {
		t.Fatalf("%v:\n%s", err, written)
	}
	if release.Version.String() != "0.1.0" || release.Day.Format("2006-01-02") != "2026-01-31" || release.Safe.String() != "0.0.9" || len(release.Files) != len(programs) {
		t.Fatalf("%+v", release)
	}
	for _, file := range release.Files {
		bytes, listed := programs[file.Name]
		sum := sha256.Sum256([]byte(bytes))
		if !listed || file.Size != int64(len(bytes)) || file.SHA256 != hex.EncodeToString(sum[:]) {
			t.Errorf("%+v", file)
		}
	}
	// A beta's list: its own files, the lowest safe version of the betas,
	// and a version the server reads as a beta's. And a stable release's
	// list names no beta's file of the same three numbers.
	for _, name := range []string{"ecran-0.1.0-beta.2-macos.dmg", "ecran-server-0.1.0-beta.2-linux-amd64"} {
		if err := os.WriteFile(filepath.Join(folder, name), []byte("a beta's file\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	written, err = exec.Command(bash, script, "list", "0.1.0-beta.2", "2026-01-31", folder, floors).Output()
	if err != nil {
		t.Fatalf("the script, of a beta: %v", err)
	}
	beta, err := domain.ReadRelease(written)
	if err != nil || !beta.Version.IsBeta() || beta.Version.String() != "0.1.0-beta.2" || beta.Safe.String() != "0.1.0-beta.1" {
		t.Fatalf("%+v %v:\n%s", beta, err, written)
	}
	if !slices.ContainsFunc(beta.Files, func(f domain.ReleaseFile) bool { return f.Name == "ecran-0.1.0-beta.2-macos.dmg" }) {
		t.Errorf("a beta's list does not name the beta's app:\n%s", written)
	}
	written, err = exec.Command(bash, script, "list", "0.1.0", "2026-01-31", folder, floors).Output()
	if err != nil || strings.Contains(string(written), "ecran-0.1.0-beta.2-macos.dmg") {
		t.Errorf("a stable release's list names a beta's app: %v\n%s", err, written)
	}
	// A lowest safe version the server would not take is not written into a
	// list: one above the version, a beta for the stable releases, a file
	// written another way, none.
	for name, text := range map[string]string{
		"above the version":          "stable 0.1.1\nbeta 0.1.0-beta.1\n",
		"a beta for the stable ones": "stable 0.1.0-beta.1\nbeta 0.1.0-beta.1\n",
		"no version":                 "stable\nbeta 0.1.0-beta.1\n",
		"the version of no release":  "stable 0.0.0\nbeta 0.1.0-beta.1\n",
		"a release candidate":        "stable 0.1.0-rc.1\nbeta 0.1.0-beta.1\n",
		"one line":                   "stable 0.1.0\n",
		"the lines the other way":    "beta 0.1.0-beta.1\nstable 0.1.0\n",
		"a third line":               "stable 0.1.0\nbeta 0.1.0-beta.1\nnightly 0.1.0\n",
		"two versions on a line":     "stable 0.1.0 0.0.9\nbeta 0.1.0-beta.1\n",
		"nothing":                    "",
	} {
		floorsAre(text)
		if written, err := exec.Command(bash, script, "list", "0.1.0", "2026-01-31", folder, floors).Output(); err == nil {
			t.Errorf("%s: a list was written:\n%s", name, written)
		}
	}
	floorsAre("stable 0.0.9\nbeta 0.1.0-beta.3\n")
	if written, err := exec.Command(bash, script, "list", "0.1.0-beta.2", "2026-01-31", folder, floors).Output(); err == nil {
		t.Errorf("a beta's list held to a later beta was written:\n%s", written)
	}
	if written, err := exec.Command(bash, script, "list", "0.1.0", "2026-01-31", folder, filepath.Join(folder, "no such file")).Output(); err == nil {
		t.Errorf("a list with no lowest safe version was written:\n%s", written)
	}
	floorsAre("stable 0.0.9\nbeta 0.1.0-beta.1\n")
	// The script signs for, and holds to, what the server holds a list to:
	// the namespace, and the one file of keys.
	text, err := os.ReadFile(script)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(text), "\nnamespace="+domain.ReleaseNamespace+"\n") || !strings.Contains(string(text), `keys="$root/apps/server/core/internal/signed/keys"`) {
		t.Error("the script's namespace or its file of keys is not the server's")
	}
	if _, err := os.Stat(filepath.Join("..", "..", "internal", "signed", "keys")); err != nil {
		t.Error(err)
	}
	// A version the server would not read is not written into a list.
	for _, version := range []string{"0.0.0", "1.0", "v0.1.0", "0.1.0-rc1", "01.1.0", "0.1.0-beta", "0.1.0-beta.0", "0.1.0-beta.01", "0.1.0-rc.1", "0.0.0-beta.1", "0.1.0-beta.1.2", "0.1.0~beta.1"} {
		if _, ok := domain.ReadReleaseVersion(version); ok && version != "0.0.0" {
			t.Errorf("the server reads %q as a version", version)
		}
		if written, err := exec.Command(bash, script, "list", version, "2026-01-31", folder, floors).Output(); err == nil {
			t.Errorf("a list of version %q was written:\n%s", version, written)
		}
	}
}

// The lowest safe versions a release's list is written with are a kept file
// a person changes before a tag: two lines, each a version of its kind that
// the server reads.
func TestTheKeptLowestSafeVersionsAreOnesAListMaySay(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "tools", "release-safe.txt"))
	if err != nil {
		t.Fatal(err)
	}
	lines := strings.Split(strings.ReplaceAll(string(text), "\r\n", "\n"), "\n")
	if len(lines) != 3 || lines[2] != "" {
		t.Fatalf("tools/release-safe.txt is two lines: %q", text)
	}
	for i, kind := range []domain.UpdateChannel{domain.ChannelStable, domain.ChannelBeta} {
		written, isKind := strings.CutPrefix(lines[i], string(kind)+" ")
		version, ok := domain.ReadReleaseVersion(written)
		if !isKind || !ok || version.IsNone() || (kind == domain.ChannelStable && version.IsBeta()) {
			t.Errorf("line %d of tools/release-safe.txt, %q, is no lowest safe version of the %s releases", i+1, lines[i], kind)
		}
	}
}

// scripted runs a word of the release's script, and gives what it wrote and
// whether it ended well.
func scripted(t *testing.T, args ...string) (string, bool) {
	t.Helper()
	if runtime.GOOS == "windows" {
		t.Skip("the release's script is not run on Windows")
	}
	bash, err := exec.LookPath("bash")
	if err != nil {
		t.Skip("no bash to run the release's script with")
	}
	script := filepath.Join("..", "..", "..", "..", "..", "tools", "release.sh")
	written, err := exec.Command(bash, append([]string{script}, args...)...).Output()
	return string(written), err == nil
}

// aFeedsFile is a list of a version and a signature's lines, written by the
// script as the feed gives them, in a file.
func aFeedsFile(t *testing.T, version, day string) string {
	t.Helper()
	folder := t.TempDir()
	if err := os.WriteFile(filepath.Join(folder, "ecran-server-"+version+"-linux-amd64"), []byte("a program\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	floors := filepath.Join(folder, "floors")
	if err := os.WriteFile(floors, []byte("stable 0.0.1\nbeta 0.0.1-beta.1\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	list, ok := scripted(t, "list", version, day, folder, floors)
	if !ok {
		t.Fatalf("no list of %s", version)
	}
	at := filepath.Join(folder, "list")
	signature := "-----BEGIN SSH SIGNATURE-----\nbWFkZSB1cA==\n-----END SSH SIGNATURE-----\n"
	if err := os.WriteFile(at, []byte(list), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(at+".sig", []byte(signature), 0o600); err != nil {
		t.Fatal(err)
	}
	whole, ok := scripted(t, "feed", at, at+".sig")
	if !ok || whole != list+signature {
		t.Fatalf("the feed's file is not the list and its signature's lines after it:\n%s", whole)
	}
	file := filepath.Join(folder, "feed")
	if err := os.WriteFile(file, []byte(whole), 0o600); err != nil {
		t.Fatal(err)
	}
	return file
}

// What the script writes for the feed is what a server takes apart: the
// list, as it was signed, and the signature's lines. And no more than a
// server reads of an answer.
func TestWhatTheScriptPutsAtTheFeedIsWhatAServerTakesApart(t *testing.T) {
	file := aFeedsFile(t, "0.1.0-beta.1", "2026-01-31")
	whole, err := os.ReadFile(file)
	if err != nil {
		t.Fatal(err)
	}
	list, signature, ok := domain.SplitSigned(whole)
	if !ok {
		t.Fatalf("a server finds no signature in\n%s", whole)
	}
	release, err := domain.ReadRelease(list)
	if err != nil || release.Version.String() != "0.1.0-beta.1" {
		t.Fatalf("a server reads the list as %+v: %v", release, err)
	}
	if !strings.HasPrefix(string(signature), "-----BEGIN SSH SIGNATURE-----\n") || len(whole) > domain.UpdatesMost {
		t.Fatalf("the signature's lines: %q", signature)
	}
	// The most is the server's own number, and a file above it is not
	// written.
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "tools", "release.sh"))
	if err != nil {
		t.Fatal(err)
	}
	if domain.UpdatesMost != 16384 || !strings.Contains(string(text), "\nfeed_most=16384\n") {
		t.Error("the script and the server do not say the same most of the feed's answer")
	}
	folder := t.TempDir()
	long := filepath.Join(folder, "long.sig")
	if err := os.WriteFile(long, []byte("-----BEGIN SSH SIGNATURE-----\n"+strings.Repeat("A", domain.UpdatesMost)+"\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	plain := filepath.Join(folder, "list")
	if err := os.WriteFile(plain, list, 0o600); err != nil {
		t.Fatal(err)
	}
	if written, ok := scripted(t, "feed", plain, long); ok {
		t.Errorf("a file larger than a server reads was written: %d bytes", len(written))
	}
	if written, ok := scripted(t, "feed", plain, plain); ok {
		t.Errorf("a list was written with no signature after it:\n%s", written)
	}
}

// The feed does not take back what it said: the script puts a list where
// none stands, over an older one of its kind and over what is no list, says
// that the very bytes stand already, and refuses a list over a newer one,
// over its own version with other bytes, and at the other kind's place.
func TestAListIsNotPutOverANewerOne(t *testing.T) {
	older := aFeedsFile(t, "0.1.0-beta.1", "2026-01-31")
	newer := aFeedsFile(t, "0.1.0-beta.2", "2026-02-01")
	again := aFeedsFile(t, "0.1.0-beta.1", "2026-02-02")
	stable := aFeedsFile(t, "0.1.0", "2026-02-03")
	junk := filepath.Join(t.TempDir(), "junk")
	if err := os.WriteFile(junk, []byte("nothing of the kind\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		stands, put, want string
	}{
		{"none", older, "put\n"},
		{older, newer, "put\n"},
		{older, older, "same\n"},
		{junk, older, "put\n"},
		{newer, older, ""},
		{again, older, ""},
		{stable, newer, ""},
		{older, stable, ""},
		{filepath.Join(t.TempDir(), "not there"), older, ""},
	} {
		said, ok := scripted(t, "over", c.stands, c.put)
		if ok != (c.want != "") || (ok && said != c.want) {
			t.Errorf("%s over %s: %q, ended well: %v; want %q", filepath.Base(c.put), filepath.Base(c.stands), said, ok, c.want)
		}
	}
}

// The files of a list that the script says are fetched are the ones a
// server writes the names of, for each processor a setup is built for and
// for a Mac, and the one Ecran for a Mac writes the name of for itself; and
// a list that lacks one is refused, since a server or an app there would be
// told of a version it cannot fetch.
func TestTheFilesTheScriptSaysAreFetchedAreTheOnesAServerFetches(t *testing.T) {
	const written = "0.2.0-beta.3"
	version, _ := domain.ReadReleaseVersion(written)
	var want string
	for _, processor := range []string{"amd64", "arm64"} {
		by, ok := domain.ReadInstalledBy("setup", "windows", processor)
		if !ok {
			t.Fatalf("no setup installs on Windows, %s", processor)
		}
		want += by.File(version) + "\n"
	}
	onAMac, ok := domain.ReadInstalledBy("image", "darwin", "arm64")
	if !ok {
		t.Fatal("no image installs on a Mac")
	}
	want += onAMac.File(version) + "\n"
	// The image Ecran for a Mac fetches for itself: the app writes its
	// name, in the Swift package, and no server does.
	kit, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "apple-kit", "Sources", "Releases", "Install.swift"))
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(kit), `"ecran-\(version)-macos.dmg"`) {
		t.Fatal("the Swift package no longer writes the name of the app's image as ecran-<version>-macos.dmg: the script's word for it is held to that")
	}
	theApps := "ecran-" + written + "-macos.dmg"
	want += theApps + "\n"
	// A list's files are in the order of their names: the app's image
	// before every file of the server's.
	withSetups := doubles.ReleaseListWithSetups(written, "0.0.1")
	head, files, cut := strings.Cut(string(withSetups), "safe 0.0.1\n")
	if !cut {
		t.Fatal("the double's list has no line of its lowest safe version")
	}
	whole := []byte(head + "safe 0.0.1\n" + strings.Repeat("cd", 32) + "  47187480  " + theApps + "\n" + files)
	folder := t.TempDir()
	list := filepath.Join(folder, "list")
	if err := os.WriteFile(list, whole, 0o600); err != nil {
		t.Fatal(err)
	}
	if said, ok := scripted(t, "fetched", list); !ok || said != want {
		t.Fatalf("the script says that %q are fetched, and what is fetched is %q", said, want)
	}
	// Every name the script says is one of the list's own lines.
	release, err := domain.ReadRelease(whole)
	if err != nil {
		t.Fatal(err)
	}
	for _, name := range strings.Fields(want) {
		if release.Held(name).File.IsNone() {
			t.Errorf("%s is no line of the list", name)
		}
	}
	bare := filepath.Join(folder, "bare")
	if err := os.WriteFile(bare, doubles.ReleaseList(written), 0o600); err != nil {
		t.Fatal(err)
	}
	if said, ok := scripted(t, "fetched", bare); ok {
		t.Fatalf("a list with no setup: %q", said)
	}
	// One that has everything a server fetches and no image of the app's.
	noApp := filepath.Join(folder, "no app")
	if err := os.WriteFile(noApp, withSetups, 0o600); err != nil {
		t.Fatal(err)
	}
	if said, ok := scripted(t, "fetched", noApp); ok {
		t.Fatalf("a list with no image of Ecran for a Mac: %q", said)
	}
	// And one that has the setups and the app's image, and no image of
	// the server's for a Mac.
	var lines []string
	for _, line := range strings.SplitAfter(string(whole), "\n") {
		if !strings.Contains(line, "ecran-server-"+written+"-macos.dmg") {
			lines = append(lines, line)
		}
	}
	noImage := filepath.Join(folder, "no image")
	if err := os.WriteFile(noImage, []byte(strings.Join(lines, "")), 0o600); err != nil {
		t.Fatal(err)
	}
	if said, ok := scripted(t, "fetched", noImage); ok {
		t.Fatalf("a list with no image for a Mac: %q", said)
	}
	if said, ok := scripted(t, "fetched", filepath.Join(folder, "not there")); ok {
		t.Fatalf("no list: %q", said)
	}
}

// The script orders two versions as the server does: the names at the
// registry move by it.
func TestTheScriptOrdersVersionsAsTheServerDoes(t *testing.T) {
	versions := []string{"0.1.0-beta.1", "0.1.0-beta.2", "0.1.0-beta.10", "0.1.0", "0.1.1-beta.1", "0.2.0", "0.10.0", "1.0.0-beta.1"}
	for _, one := range versions {
		for _, other := range versions {
			a, _ := domain.ReadReleaseVersion(one)
			b, _ := domain.ReadReleaseVersion(other)
			want := one
			if b.After(a) {
				want = other
			}
			if said, ok := scripted(t, "newest", one, other); !ok || said != want+"\n" {
				t.Errorf("the newer of %s and %s is %q to the script, %s to the server", one, other, said, want)
			}
		}
	}
	if said, ok := scripted(t, "newest", "0.1.0", "nothing"); ok {
		t.Errorf("what is no version was ordered: %q", said)
	}
}

// A release's page says what its list's files are for, how the image is
// pulled, of a beta that it is one, and the release's own words whole; and
// a version with no words of its own has no page.
func TestAReleasesPageSaysItsFilesAndItsOwnWords(t *testing.T) {
	const version = "0.1.0-beta.1"
	words, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "docs", "releases", version+".md"))
	if err != nil {
		t.Fatal(err)
	}
	folder := t.TempDir()
	names := []string{
		"ecran-server-" + version + "-macos.dmg", "ecran-" + version + "-macos.dmg",
		"ecran-server-" + version + "-windows-amd64-setup.exe", "ecran-server-" + version + "-windows-arm64-setup.exe",
		"ecran-server-" + version + "-linux-amd64.deb", "ecran-server-" + version + "-linux-arm64.deb",
		"ecran-server-" + version + "-linux-amd64-image.tar", "ecran-server-" + version + "-linux-arm64-image.tar",
	}
	for _, name := range names {
		if err := os.WriteFile(filepath.Join(folder, name), []byte("a file\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	list, ok := scripted(t, "list", version, "2026-01-31", folder)
	if !ok {
		t.Fatal("no list")
	}
	listed := filepath.Join(t.TempDir(), "list")
	if err := os.WriteFile(listed, []byte(list), 0o600); err != nil {
		t.Fatal(err)
	}
	page, ok := scripted(t, "page", version, listed)
	if !ok {
		t.Fatal("no page")
	}
	for _, said := range append(names,
		"> **This is a beta.**",
		"`docker pull ghcr.io/ecran-live/ecran-server:"+version+"`",
		"/blob/v"+version+"/docs/server/installing.md",
		"`ecran-"+version+".txt.sig`",
		"## What is in this release\n\n"+string(words),
	) {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q", said)
		}
	}
	// A file that is not in the list is not on the page.
	if err := os.Remove(filepath.Join(folder, names[1])); err != nil {
		t.Fatal(err)
	}
	list, _ = scripted(t, "list", version, "2026-01-31", folder)
	if err := os.WriteFile(listed, []byte(list), 0o600); err != nil {
		t.Fatal(err)
	}
	if page, ok := scripted(t, "page", version, listed); !ok || strings.Contains(page, names[1]) {
		t.Errorf("the page names a file its list does not: %v", ok)
	}
	// And a version nobody wrote words for has none.
	other := strings.ReplaceAll(list, "version "+version, "version 0.0.1-beta.9")
	if err := os.WriteFile(listed, []byte(other), 0o600); err != nil {
		t.Fatal(err)
	}
	if page, ok := scripted(t, "page", "0.0.1-beta.9", listed); ok {
		t.Errorf("a release with no words of its own has a page:\n%s", page)
	}
}
