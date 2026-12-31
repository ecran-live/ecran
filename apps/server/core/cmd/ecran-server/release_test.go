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
