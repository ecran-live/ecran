package main

import (
	"bytes"
	"context"
	"log"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// What starts the server on a machine of somebody's own reads what the
// server writes: a first start's word and where it is opened, that it
// listens, that a newer version is out or one that mends a fault of security
// in this one, and why it did not start. The files
// of testdata/said are those lines as the server writes them, and the tests
// of what reads them (apps/server/macos, apps/server/windows) read the same
// files. A sentence
// that changes here fails this test until the file is changed, and the
// reader's tests then.

func said(t *testing.T, name string) string {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("testdata", "said", name))
	if err != nil {
		t.Fatal(err)
	}
	// A checkout may end a line its own way.
	return strings.ReplaceAll(string(text), "\r\n", "\n")
}

// stamped is a line of the server's log: the day, the time, and what is said.
var stamped = regexp.MustCompile(`^\d{4}/\d\d/\d\d \d\d:\d\d:\d\d (.*)\n$`)

func unstamped(t *testing.T, line string) string {
	t.Helper()
	parts := stamped.FindStringSubmatch(line)
	if parts == nil {
		t.Fatalf("no line of the log: %q", line)
	}
	return parts[1]
}

func TestAFirstStartsWordsAreTheFilesOwn(t *testing.T) {
	written := firstWords("ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723", domain.FirstStartLife, "http://localhost:32726/", nil)
	if kept := said(t, "first-start.txt"); written != kept {
		t.Fatalf("the server writes:\n%q\nand testdata/said/first-start.txt has:\n%q\nChange the file, and then what reads it.", written, kept)
	}
}

func TestThatItListensIsSaidAsTheFileHasIt(t *testing.T) {
	_, out := started(t, t.TempDir())
	var line string
	for _, l := range strings.SplitAfter(out.String(), "\n") {
		// Another line of the log may hold the two words: the one that
		// says it begins with the program's name.
		if strings.Contains(l, " ecran-server ") && strings.Contains(l, " listens on ") {
			line = l
		}
	}
	shape := regexp.MustCompile(`^ecran-server \d+\.\d+\.\d+ listens on \S+:\d+$`)
	if is := unstamped(t, line); !shape.MatchString(is) {
		t.Fatalf("the server writes %q", is)
	}
	if kept := unstamped(t, said(t, "listens.txt")); !shape.MatchString(kept) {
		t.Fatalf("testdata/said/listens.txt has %q", kept)
	}
}

// That a newer version is out, a stable one or a beta, and that one is out
// which mends a fault of security in the one that runs: three sentences,
// each as its file has it.
func TestANewerVersionIsSaidAsTheFileHasIt(t *testing.T) {
	for file, c := range map[string]struct{ own, stable, beta, safe string }{
		"newer.txt":      {"0.1.0", "0.2.0", "", "0.0.1"},
		"newer-beta.txt": {"0.2.0-beta.1", "", "0.2.0-beta.3", "0.0.1"},
		"security.txt":   {"0.2.0", "0.2.1", "", "0.2.1"},
	} {
		signer, internet, clock := doubles.NewSigner(), &doubles.Internet{}, doubles.NewClock()
		internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
			version := c.stable
			if address == domain.UpdatesAddress(domain.ChannelBeta) {
				version = c.beta
			}
			if version == "" {
				return domain.Fetched{Status: 404}, nil
			}
			return domain.Fetched{Status: 200, Body: signer.NewestSafe(domain.ReleaseNamespace, version, c.safe)}, nil
		}
		var out bytes.Buffer
		updates := acts.NewUpdates(true, c.own, signer.Keys(), &doubles.Records{}, internet, clock, log.New(&out, "", log.LstdFlags).Printf)
		clock.Advance(domain.UpdatesFirst)
		updates.Tick(context.Background())
		if is, kept := unstamped(t, out.String()), unstamped(t, said(t, file)); is != kept {
			t.Errorf("the server writes %q and testdata/said/%s has %q", is, file, kept)
		}
	}
}

func TestWhyItDidNotStartIsSaidAsTheFileHasIt(t *testing.T) {
	dir := t.TempDir()
	started(t, dir)
	ctx, end := context.WithTimeout(context.Background(), 10*time.Second)
	defer end()
	err := run(ctx, env(map[string]string{"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_ANNOUNCE": "off"}), &safe{}, nil)
	if err == nil || err != records.ErrInUse && !strings.Contains(err.Error(), records.ErrInUse.Error()) {
		t.Fatalf("a second server on the same records: %v", err)
	}
	if is, kept := refusal(err)+"\n", said(t, "refused.txt"); is != kept {
		t.Fatalf("the server writes %q and testdata/said/refused.txt has %q", is, kept)
	}
}

// That a newer version's file is fetched and can be installed, and that its
// owner asked for it to be installed now: the two sentences that what
// installs a newer version reads, each as its file has it.
func TestAFetchedVersionAndTheWordToInstallAreSaidAsTheFilesHaveThem(t *testing.T) {
	signer, internet, clock := doubles.NewSigner(), &doubles.Internet{}, doubles.NewClock()
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		if address != domain.UpdatesAddress(domain.ChannelStable) {
			return domain.Fetched{Status: 404}, nil
		}
		return domain.Fetched{Status: 200, Body: signer.NewestWithSetups(domain.ReleaseNamespace, "0.2.0", "0.0.1")}, nil
	}
	internet.File = func(string, int64) (int, []byte, error) { return 200, doubles.ASetup("0.2.0", "amd64"), nil }
	var out bytes.Buffer
	updates := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, clock, log.New(&out, "", log.LstdFlags).Printf)
	by, ok := domain.ReadInstalledBy("setup", "windows", "amd64")
	if !ok {
		t.Fatal("no setup installs on Windows")
	}
	updates.Installs(by, internet, &doubles.UpdateFiles{}, nil)
	clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	if err := updates.Install(); err != nil {
		t.Fatal(err)
	}
	lines := strings.SplitAfter(out.String(), "\n")
	if len(lines) != 4 {
		t.Fatalf("the server writes %q", out.String())
	}
	for file, line := range map[string]string{"newer.txt": lines[0], "fetched.txt": lines[1], "install.txt": lines[2]} {
		if is, kept := unstamped(t, line), unstamped(t, said(t, file)); is != kept {
			t.Errorf("the server writes %q and testdata/said/%s has %q", is, file, kept)
		}
	}
}

// The word to install that the server says by itself is the owner's own,
// to the letter: what installs a newer version reads one sentence, whoever
// said it.
func TestTheWordToInstallSaidByItselfIsTheOwnersOwn(t *testing.T) {
	signer, internet, clock, kept := doubles.NewSigner(), &doubles.Internet{}, doubles.NewClock(), &doubles.Records{}
	internet.Answer = func(_ []string, address string) (domain.Fetched, error) {
		if address != domain.UpdatesAddress(domain.ChannelStable) {
			return domain.Fetched{Status: 404}, nil
		}
		return domain.Fetched{Status: 200, Body: signer.NewestWithSetups(domain.ReleaseNamespace, "0.2.0", "0.0.1")}, nil
	}
	internet.File = func(string, int64) (int, []byte, error) { return 200, doubles.ASetup("0.2.0", "amd64"), nil }
	kept.KeepUpdateChoice(domain.UpdateChoice{Check: domain.CheckAll, Channel: domain.ChannelStable, Fetch: domain.FetchItself, Install: domain.InstallItself}, clock.Now())
	var out bytes.Buffer
	updates := acts.NewUpdates(true, "0.1.0", signer.Keys(), kept, internet, clock, log.New(&out, "", log.LstdFlags).Printf)
	by, ok := domain.ReadInstalledBy("setup", "windows", "amd64")
	if !ok {
		t.Fatal("no setup installs on Windows")
	}
	updates.Installs(by, internet, &doubles.UpdateFiles{}, acts.NewPlaying(clock))
	clock.Advance(domain.UpdatesFirst)
	updates.Tick(context.Background())
	clock.Advance(domain.InstallQuiet)
	updates.Tick(context.Background())
	lines := strings.SplitAfter(out.String(), "\n")
	if len(lines) != 4 {
		t.Fatalf("the server writes %q", out.String())
	}
	if is, kept := unstamped(t, lines[2]), unstamped(t, said(t, "install.txt")); is != kept {
		t.Errorf("the server writes %q by itself and testdata/said/install.txt has %q", is, kept)
	}
}
