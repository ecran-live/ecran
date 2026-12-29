package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/linux"
)

// The page a person installs the server by (docs/server/installing.md)
// repeats two things that are said whole elsewhere, so that its reader has
// them at the step that needs them. Each is held here to the place it is
// from: a reader who copies a line of the page copies what was run.

// A block of a page, as a reader would copy it: what stands between the
// first fence of the kind after the words given and the fence that closes
// it. Where the block is a step of a list, all of it stands three spaces
// in; and a checkout may end the page's lines in its system's own way.
func blockOf(t *testing.T, page, after, fence string) []string {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "docs", filepath.FromSlash(page)))
	if err != nil {
		t.Fatal(err)
	}
	_, rest, found := strings.Cut(strings.ReplaceAll(string(text), "\r\n", "\n"), after)
	_, rest, opened := strings.Cut(rest, "```"+fence+"\n")
	block, _, closed := strings.Cut(rest, "```")
	if !found || !opened || !closed {
		t.Fatalf("%s has no block of %q after %q", page, fence, after)
	}
	lines := strings.Split(strings.TrimRight(block, " \n"), "\n")
	const step = "   "
	for _, line := range lines {
		if line != "" && !strings.HasPrefix(line, step) {
			return lines
		}
	}
	for i := range lines {
		lines[i] = strings.TrimPrefix(lines[i], step)
	}
	return lines
}

// The file of Docker Compose the page gives to save is the one the spec
// gives its reasons for, line for line.
func TestTheGuidesComposeFileIsTheSpecsOwn(t *testing.T) {
	guide := blockOf(t, "server/installing.md", "## As a container", "yaml")
	spec := blockOf(t, "spec/on-linux.md", "## The container", "yaml")
	if strings.Join(guide, "\n") != strings.Join(spec, "\n") {
		t.Fatalf("the Compose file of docs/server/installing.md is not that of docs/spec/on-linux.md: a change to one is copied to the other\nthe guide's:\n%s\nthe spec's:\n%s", strings.Join(guide, "\n"), strings.Join(spec, "\n"))
	}
	if len(guide) < 10 || guide[0] != "services:" {
		t.Fatalf("that is no file of Docker Compose: %q", guide)
	}
}

// What the page shows as the end of the package's install is what the
// install says: the server's own first words, as the file of its sentences
// has them, without their empty lines, and the script's one line after.
func TestTheGuidesFirstWordsAreTheInstallsOwn(t *testing.T) {
	said, err := os.ReadFile(filepath.Join("testdata", "said", "first-start.txt"))
	if err != nil {
		t.Fatal(err)
	}
	var want []string
	for line := range strings.SplitSeq(strings.ReplaceAll(string(said), "\r\n", "\n"), "\n") {
		if strings.TrimSpace(line) != "" {
			want = append(want, line)
		}
	}
	// The script's own line, out of the script.
	var last string
	for line := range strings.SplitSeq(string(linux.Script("postinst")), "\n") {
		if _, rest, ok := strings.Cut(line, `echo "(`); ok {
			last = "(" + strings.TrimSuffix(rest, `"`)
		}
	}
	if !strings.HasPrefix(last, "(To read this again") {
		t.Fatalf("the install's script has no last line to say: %q", last)
	}
	want = append(want, last)
	got := blockOf(t, "server/installing.md", "The install ends with", "")
	if strings.Join(got, "\n") != strings.Join(want, "\n") {
		t.Fatalf("docs/server/installing.md shows other words than the install says:\n%s\nthe install's:\n%s", strings.Join(got, "\n"), strings.Join(want, "\n"))
	}
}
