package records_test

import (
	"crypto/sha256"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
)

func heldList(t *testing.T, kind domain.UpdateChannel, version, safe string) domain.HeldRelease {
	t.Helper()
	held, ok := domain.ReadHeldRelease(kind, version, safe, time.Date(2030, 1, 31, 0, 0, 0, 0, time.UTC))
	if !ok {
		t.Fatalf("%s %s is no list", version, safe)
	}
	return held
}

// What the owner chose of the updates, and the lists the server held,
// outlive the server; each is kept without undoing the other.
func TestWhatIsKeptOfTheUpdatesOutlivesTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if _, chosen := f.UpdateChoice(); chosen {
		t.Fatal("an empty folder has a choice")
	}
	if stable, beta := f.UpdatesHeld(); !stable.IsNone() || !beta.IsNone() {
		t.Fatal("an empty folder has a held list")
	}
	stable, beta := heldList(t, domain.ChannelStable, "0.2.1", "0.2.1"), heldList(t, domain.ChannelBeta, "0.3.0-beta.2", "0.2.1")
	if err := f.KeepUpdatesHeld(stable, domain.HeldRelease{}); err != nil {
		t.Fatal(err)
	}
	// A list was held and nothing chosen: the owner did not choose.
	if _, chosen := f.UpdateChoice(); chosen {
		t.Fatal("a list that was held is read as a choice")
	}
	choice := domain.UpdateChoice{Check: domain.CheckSecurity, Channel: domain.ChannelBeta}
	if err := f.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	if err := f.KeepUpdatesHeld(stable, beta); err != nil {
		t.Fatal(err)
	}
	f.Close()

	again := open(t, dir)
	if kept, chosen := again.UpdateChoice(); !chosen || kept != choice {
		t.Fatalf("the choice after a start: %+v %v", kept, chosen)
	}
	keptStable, keptBeta := again.UpdatesHeld()
	if keptStable.Version != stable.Version || keptStable.Safe != stable.Safe || !keptStable.Day.Equal(stable.Day) || keptBeta.Version != beta.Version || keptBeta.Safe != beta.Safe {
		t.Fatalf("the lists after a start: %+v %+v", keptStable, keptBeta)
	}
	// A list that is gone leaves none, and the choice stays.
	if err := again.KeepUpdatesHeld(stable, domain.HeldRelease{}); err != nil {
		t.Fatal(err)
	}
	if _, keptBeta := again.UpdatesHeld(); !keptBeta.IsNone() {
		t.Fatalf("%+v", keptBeta)
	}
	if kept, chosen := again.UpdateChoice(); !chosen || kept != choice {
		t.Fatalf("the choice after a list was kept: %+v %v", kept, chosen)
	}
}

// The records are read as strictly as they are written: a choice the page
// does not offer, or a held list that is none of its kind, is a file the
// server does not start on.
func TestUpdatesThatAreNoneAreARefusal(t *testing.T) {
	const day = `"day": "2030-01-31T00:00:00Z"`
	for name, updates := range map[string]string{
		"a check that is none":            `{"check": "sometimes", "channel": "stable", "since": "2030-01-01T12:00:00Z"}`,
		"a channel that is none":          `{"check": "all", "channel": "nightly", "since": "2030-01-01T12:00:00Z"}`,
		"a check with no channel":         `{"check": "all", "since": "2030-01-01T12:00:00Z"}`,
		"a channel with no check":         `{"channel": "beta", "since": "2030-01-01T12:00:00Z"}`,
		"a beta kept as the stable list":  `{"stable": {"version": "0.3.0-beta.2", ` + day + `, "safe": "0.2.1"}}`,
		"a stable one kept as the beta's": `{"beta": {"version": "0.3.0", ` + day + `, "safe": "0.2.1"}}`,
		"a held version that is none":     `{"stable": {"version": "newest", ` + day + `, "safe": "0.2.1"}}`,
		"a lowest safe one above it":      `{"stable": {"version": "0.2.0", ` + day + `, "safe": "0.2.1"}}`,
		"a stable list held to a beta":    `{"stable": {"version": "0.2.0", ` + day + `, "safe": "0.2.0-beta.1"}}`,
		"a member nobody wrote":           `{"check": "all", "channel": "stable", "later": true}`,
		"an installing that is none":      `{"check": "all", "channel": "stable", "install": "always"}`,
		"an installing with no choice":    `{"install": "itself"}`,
		"a try of no version":             `{"tried": {"version": "newest", "at": "2030-01-31T03:00:00Z"}}`,
		"a try of the version of none":    `{"tried": {"version": "0.0.0", "at": "2030-01-31T03:00:00Z"}}`,
		"a try at no moment":              `{"tried": {"version": "0.2.1"}}`,
		"a try with a member more":        `{"tried": {"version": "0.2.1", "at": "2030-01-31T03:00:00Z", "again": true}}`,
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			os.WriteFile(filepath.Join(dir, "records.json"), []byte(`{"version": 1, "updates": `+updates+`}`), 0o600)
			if _, err := records.Open(dir); !errors.Is(err, records.ErrUnreadable) {
				t.Fatalf("%v", err)
			}
		})
	}
	// The same shapes, sound, are read.
	dir := t.TempDir()
	sound := `{"version": 1, "updates": {"check": "off", "channel": "beta", "since": "2030-01-01T12:00:00Z", "stable": {"version": "0.2.1", ` + day + `, "safe": "0.2.1"}, "beta": {"version": "0.3.0-beta.2", ` + day + `, "safe": "0.3.0-beta.1"}}}`
	os.WriteFile(filepath.Join(dir, "records.json"), []byte(sound), 0o600)
	f, err := records.Open(dir)
	if err != nil {
		t.Fatal(err)
	}
	f.Close()
}

// When a file is fetched, and the line of the file a held list names for
// this server, outlive the server with the rest; and a line that no list
// has is a file the server does not start on.
func TestTheFilesLineAndTheFetchingOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	file, ok := domain.ReadHeldFile("ecran-server-0.2.1-windows-amd64-setup.exe", 33586440, "40fef2750000000000000000000000000000000000000000000000000000abcd")
	if !ok {
		t.Fatal("no line")
	}
	stable := heldList(t, domain.ChannelStable, "0.2.1", "0.2.1").With(file)
	beta := heldList(t, domain.ChannelBeta, "0.3.0-beta.2", "0.2.1")
	if err := f.KeepUpdatesHeld(stable, beta); err != nil {
		t.Fatal(err)
	}
	choice := domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchPress}
	if err := f.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	f.Close()
	again := open(t, dir)
	defer again.Close()
	if kept, chosen := again.UpdateChoice(); !chosen || kept != choice {
		t.Fatalf("the choice after a start: %+v %v", kept, chosen)
	}
	keptStable, keptBeta := again.UpdatesHeld()
	if keptStable.File != file || !keptBeta.File.IsNone() {
		t.Fatalf("the lines after a start: %+v %+v", keptStable.File, keptBeta.File)
	}

	const day = `"day": "2030-01-31T00:00:00Z"`
	hash := `"sha256": "40fef2750000000000000000000000000000000000000000000000000000abcd"`
	for name, updates := range map[string]string{
		"a fetching that is none":         `{"check": "all", "channel": "stable", "fetch": "sometimes", "since": "2030-01-01T12:00:00Z"}`,
		"a file's name with a folder":     `{"stable": {"version": "0.2.1", ` + day + `, "safe": "0.2.1", "file": {"name": "../setup.exe", "size": 5, ` + hash + `}}}`,
		"a file with no size":             `{"stable": {"version": "0.2.1", ` + day + `, "safe": "0.2.1", "file": {"name": "setup.exe", "size": 0, ` + hash + `}}}`,
		"a file with a hash that is none": `{"stable": {"version": "0.2.1", ` + day + `, "safe": "0.2.1", "file": {"name": "setup.exe", "size": 5, "sha256": "40fe"}}}`,
		"a file's member nobody wrote":    `{"stable": {"version": "0.2.1", ` + day + `, "safe": "0.2.1", "file": {"name": "setup.exe", "size": 5, ` + hash + `, "run": true}}}`,
	} {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			os.WriteFile(filepath.Join(dir, "records.json"), []byte(`{"version": 1, "updates": `+updates+`}`), 0o600)
			if _, err := records.Open(dir); !errors.Is(err, records.ErrUnreadable) {
				t.Fatalf("%v", err)
			}
		})
	}
}

// The file of a newer version is kept in a folder of its own beside the
// records: written under no name anything is run by, given its name by
// whoever held it, one file at the most.
func TestTheFileOfANewerVersionIsKeptBesideTheRecords(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	defer f.Close()
	files := f.Updates()
	folder := filepath.Join(dir, "updates")
	names := func() []string {
		entries, _ := os.ReadDir(folder)
		var names []string
		for _, entry := range entries {
			names = append(names, entry.Name())
		}
		return names
	}
	// Nothing there, and no folder until a file is written.
	if _, _, there := files.Kept("a-setup.exe"); there {
		t.Fatal("a file is kept in an empty folder")
	}
	if err := files.Empty(); err != nil {
		t.Fatalf("a folder that is not there is emptied: %v", err)
	}
	if _, err := os.Stat(folder); !os.IsNotExist(err) {
		t.Fatalf("the folder is there before a file was written: %v", err)
	}

	bytes := []byte("the bytes of a setup\n")
	size, hash, err := files.Write(func(into io.Writer) error {
		_, err := into.Write(bytes)
		return err
	})
	if err != nil || size != int64(len(bytes)) || hash != fmt.Sprintf("%x", sha256.Sum256(bytes)) {
		t.Fatalf("written: %d %s %v", size, hash, err)
	}
	// It has no name yet: nothing is kept under the name it will have, and
	// what stands in the folder ends in no word a system runs a file by.
	if _, _, there := files.Kept("a-setup.exe"); there {
		t.Fatal("a file that was only written is kept under its name")
	}
	for _, name := range names() {
		if strings.HasSuffix(name, ".exe") || name == "a-setup.exe" {
			t.Fatalf("a file that came is named %q", name)
		}
	}
	if err := files.Keep("a-setup.exe"); err != nil {
		t.Fatal(err)
	}
	if size, hash, there := files.Kept("a-setup.exe"); !there || size != int64(len(bytes)) || hash != fmt.Sprintf("%x", sha256.Sum256(bytes)) {
		t.Fatalf("kept: %d %s %v", size, hash, there)
	}
	// What stands there is read anew: a file that was changed says so.
	os.WriteFile(filepath.Join(folder, "a-setup.exe"), []byte("another file\n"), 0o700)
	if _, hash, there := files.Kept("a-setup.exe"); !there || hash != fmt.Sprintf("%x", sha256.Sum256([]byte("another file\n"))) {
		t.Fatalf("a file that was changed: %s %v", hash, there)
	}

	// A newer one takes its place: one file at the most.
	if _, _, err := files.Write(func(into io.Writer) error { _, err := into.Write([]byte("newer\n")); return err }); err != nil {
		t.Fatal(err)
	}
	if err := files.Keep("a-newer-setup.exe"); err != nil {
		t.Fatal(err)
	}
	if got := names(); len(got) != 1 || got[0] != "a-newer-setup.exe" {
		t.Fatalf("the folder holds %q", got)
	}
	// A write that fails leaves nothing of itself, and the kept file as it
	// was.
	failed := errors.New("the host went away")
	if _, _, err := files.Write(func(into io.Writer) error { into.Write([]byte("half")); return failed }); err != failed {
		t.Fatalf("%v", err)
	}
	if got := names(); len(got) != 1 || got[0] != "a-newer-setup.exe" {
		t.Fatalf("after a write that failed the folder holds %q", got)
	}
	// Nothing came, so nothing is given a name.
	if err := files.Keep("a-third-setup.exe"); err == nil {
		t.Fatal("a name was given to nothing")
	}
	if err := files.Empty(); err != nil {
		t.Fatal(err)
	}
	if got := names(); len(got) != 0 {
		t.Fatalf("emptied, the folder holds %q", got)
	}
}

// No name leads out of the folder, whatever it is: the folder is opened as
// a root. A name is the domain's to write; this holds what is left if one
// is not.
func TestNoNameOfAFileLeadsOutOfItsFolder(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	defer f.Close()
	files := f.Updates()
	outside := filepath.Join(dir, "outside.exe")
	os.WriteFile(outside, []byte("somebody else's\n"), 0o600)
	for _, name := range []string{"../outside.exe", filepath.Join("..", "outside.exe"), outside, "../updates/../outside.exe"} {
		if _, _, err := files.Write(func(into io.Writer) error { _, err := into.Write([]byte("a setup\n")); return err }); err != nil {
			t.Fatal(err)
		}
		if err := files.Keep(name); err == nil {
			t.Errorf("a file was kept as %q", name)
		}
		if _, _, there := files.Kept(name); there {
			t.Errorf("a file is read at %q", name)
		}
	}
	if kept, _ := os.ReadFile(outside); string(kept) != "somebody else's\n" {
		t.Fatalf("a file outside the folder was written over: %q", kept)
	}
	// A link in the folder is no file of it.
	if err := os.Symlink(outside, filepath.Join(dir, "updates", "a-link.exe")); err == nil {
		if _, _, there := files.Kept("a-link.exe"); there {
			t.Fatal("a link out of the folder is read as a file of it")
		}
	}
}

// Whether a fetched version is installed by the server's own word, and the
// one version it tried so, outlive the server: the second is what keeps a
// version from being tried again after the start an install makes. Neither
// is written where it says nothing, so that records whose owner never
// switched it on are as they were before a server installed by itself.
func TestInstallingByItselfAndItsOneTryOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	if try := f.UpdateTried(); !try.IsNone() {
		t.Fatalf("an empty folder has a try: %+v", try)
	}
	choice := domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelBeta, Fetch: domain.FetchItself}
	if err := f.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	written := func() string {
		t.Helper()
		kept, err := os.ReadFile(filepath.Join(dir, "records.json"))
		if err != nil {
			t.Fatal(err)
		}
		return string(kept)
	}
	if kept := written(); strings.Contains(kept, "install") || strings.Contains(kept, "tried") {
		t.Fatalf("written where nothing was said of it:\n%s", kept)
	}
	choice.Install = domain.InstallItself
	if err := f.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	try, ok := domain.ReadInstallTry("0.3.0-beta.2", time.Date(2030, 1, 31, 3, 0, 0, 0, time.UTC))
	if !ok {
		t.Fatal("no try")
	}
	if err := f.KeepUpdateTried(try); err != nil {
		t.Fatal(err)
	}
	// A list that is held, and a choice that is made, each leave the try.
	if err := f.KeepUpdatesHeld(heldList(t, domain.ChannelStable, "0.2.1", "0.2.1"), domain.HeldRelease{}); err != nil {
		t.Fatal(err)
	}
	if err := f.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	f.Close()

	again := open(t, dir)
	defer again.Close()
	if kept, chosen := again.UpdateChoice(); !chosen || kept != choice {
		t.Fatalf("the choice after a start: %+v %v", kept, chosen)
	}
	if kept := again.UpdateTried(); kept.Version != try.Version || !kept.At.Equal(try.At) {
		t.Fatalf("the try after a start: %+v", kept)
	}
	if stable, _ := again.UpdatesHeld(); stable.Version.String() != "0.2.1" {
		t.Fatalf("the list after a try was kept: %+v", stable)
	}
	// Switched off, it is written as it was before there was a switch.
	choice.Install = domain.InstallPress
	if err := again.KeepUpdateChoice(choice, since); err != nil {
		t.Fatal(err)
	}
	if kept := written(); strings.Contains(kept, "install") {
		t.Fatalf("written where it is off:\n%s", kept)
	}
	if err := again.KeepUpdateTried(domain.InstallTry{}); err != nil || !again.UpdateTried().IsNone() || strings.Contains(written(), "tried") {
		t.Fatalf("a try that is none: %v", err)
	}
}
