package main

import (
	"crypto/sha256"
	"encoding/hex"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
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
	written, err := exec.Command(bash, script, "list", "0.1.0", "2026-01-31", folder).Output()
	if err != nil {
		t.Fatalf("the script: %v", err)
	}
	release, err := domain.ReadRelease(written)
	if err != nil {
		t.Fatalf("%v:\n%s", err, written)
	}
	if release.Version.String() != "0.1.0" || release.Day.Format("2006-01-02") != "2026-01-31" || len(release.Files) != len(programs) {
		t.Fatalf("%+v", release)
	}
	for _, file := range release.Files {
		bytes, listed := programs[file.Name]
		sum := sha256.Sum256([]byte(bytes))
		if !listed || file.Size != int64(len(bytes)) || file.SHA256 != hex.EncodeToString(sum[:]) {
			t.Errorf("%+v", file)
		}
	}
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
	for _, version := range []string{"0.0.0", "1.0", "v0.1.0", "0.1.0-rc1", "01.1.0"} {
		if written, err := exec.Command(bash, script, "list", version, "2026-01-31", folder).Output(); err == nil {
			t.Errorf("a list of version %q was written:\n%s", version, written)
		}
	}
}
