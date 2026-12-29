package main

import (
	"bytes"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"

	"ecran.live/server-windows/internal/resource"
)

// The two files the linker takes the app's picture and words from are kept
// beside this one, and are what the repository's own program writes from the
// brand's numbers: nobody edits them, and nothing else stands behind what
// they hold. Where this fails, `go run ./cmd/make-resource` in
// apps/server/windows writes them anew.
func TestTheKeptResourceIsWhatItsProgramWrites(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "brand", "brand.json"))
	if err != nil {
		t.Fatal(err)
	}
	brand, err := resource.ReadBrand(text)
	if err != nil {
		t.Fatal(err)
	}
	for _, arch := range []string{"amd64", "arm64"} {
		name := "resource_windows_" + arch + ".syso"
		kept, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		written, err := resource.Write(brand, arch)
		if err != nil {
			t.Fatal(err)
		}
		if !bytes.Equal(kept, written) {
			t.Errorf("%s is not what the program writes from packages/brand/brand.json: run `go run ./cmd/make-resource` in apps/server/windows", name)
		}
	}
	// And no other such file is linked in.
	all, _ := filepath.Glob("*.syso")
	if len(all) != 2 {
		t.Fatalf("the files a linker takes: %v", all)
	}
}

// The app asks for no module: Go's standard library, and nothing else.
func TestTheModuleAsksForNothing(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "go.mod"))
	if err != nil {
		t.Fatal(err)
	}
	mod := strings.ReplaceAll(string(text), "\r\n", "\n")
	if strings.Contains(mod, "require") || strings.Contains(mod, "replace") {
		t.Fatalf("the module names another:\n%s", mod)
	}
	if _, err := os.Stat(filepath.Join("..", "..", "go.sum")); err == nil {
		t.Fatal("there is a go.sum: something was fetched for the app")
	}
	// It is built with the Go the server is built with: a release's script
	// reads the server's, and builds both.
	servers, err := os.ReadFile(filepath.Join("..", "..", "..", "core", "go.mod"))
	if err != nil {
		t.Fatal(err)
	}
	lines := regexp.MustCompile(`(?m)^(go|toolchain) \S+$`)
	mine, theirs := lines.FindAllString(mod, -1), lines.FindAllString(strings.ReplaceAll(string(servers), "\r\n", "\n"), -1)
	if len(mine) != 2 || strings.Join(mine, "\n") != strings.Join(theirs, "\n") {
		t.Fatalf("the app's Go is %q and the server's %q", mine, theirs)
	}
}

// A release's script builds the setup out of this module: with the tag that
// takes the server in, the version put in by the linker, without a console,
// and the release's own program put where the code takes it in from. Each is
// held here to the code's own names, so that neither changes alone.
func TestTheReleasesScriptBuildsTheSetupAsTheCodeReadsIt(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "tools", "release.sh"))
	if err != nil {
		t.Fatal(err)
	}
	script := string(text)
	for _, part := range []string{
		`inside="$root/apps/server/windows/internal/inside/server"`,
		`cp "$out/ecran-server-$version-windows-$arch.exe" "$inside/ecran-server-$arch.exe"`,
		`-tags release -ldflags "-H=windowsgui -X ecran.live/server-windows/internal/piece.Version=$version"`,
		`-o "$out/ecran-server-$version-windows-$arch-setup.exe" ./cmd/ecran-server-windows`,
		`trap 'rm -f "$inside"/ecran-server-*.exe' EXIT`,
	} {
		if !strings.Contains(script, part) {
			t.Errorf("the release's script no longer says: %s", part)
		}
	}
	for _, arch := range []string{"amd64", "arm64"} {
		code, err := os.ReadFile(filepath.Join("..", "..", "internal", "inside", "release_"+arch+".go"))
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(code), "//go:build release && windows && "+arch+"\n") && !strings.Contains(string(code), "//go:build release && windows && "+arch+"\r\n") {
			t.Errorf("the code for %s is not taken in by the script's tag", arch)
		}
		if !strings.Contains(string(code), "//go:embed server/ecran-server-"+arch+".exe") {
			t.Errorf("the code for %s takes in another file than the script puts there", arch)
		}
	}
	// What the script puts there is in no commit.
	ignored, err := os.ReadFile(filepath.Join("..", "..", "internal", "inside", "server", ".gitignore"))
	if err != nil || !strings.Contains(string(ignored), "*.exe") {
		t.Errorf("git would see the release's programs put there: %v", err)
	}
}
