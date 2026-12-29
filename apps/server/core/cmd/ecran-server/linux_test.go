package main

import (
	"regexp"
	"runtime"
	"strings"
	"testing"

	"ecran.live/server/internal/linux"
)

// What starts the server on a Linux machine tells it where its records are,
// and nothing else: the unit of the package, and the image of a container.
// Each is held here to what the server reads, so that neither names a
// variable the server would refuse, or none.
func TestTheUnitTellsTheServerItsRecordsAndNothingElse(t *testing.T) {
	told := map[string]string{}
	for _, line := range strings.Split(string(linux.UnitText()), "\n") {
		if set, ok := strings.CutPrefix(strings.TrimSpace(line), "Environment="); ok {
			name, value, _ := strings.Cut(set, "=")
			// systemd's own word for where a service's state is kept.
			told[name] = strings.ReplaceAll(value, "%S", "/var/lib")
		}
	}
	cfg, err := readConfig(func(name string) string { return told[name] })
	if err != nil {
		t.Fatalf("the server refuses what the unit tells it: %v", err)
	}
	if len(told) != 1 || cfg.dataDir != "/var/lib/ecran-server" {
		t.Fatalf("the unit tells the server %v, and its records are then in %q", told, cfg.dataDir)
	}
	// The folder systemd makes for the service is the one the server is
	// told: the server makes none itself.
	if !strings.Contains(string(linux.UnitText()), "\nStateDirectory=ecran-server\n") {
		t.Fatal("the unit has systemd make another folder than the one the server is told")
	}
}

// The package's script says a first start's words to whoever installs it,
// out of what the server wrote. It knows the server's lines by three
// sentences, which are held here to the files of what the server writes
// (testdata/said): a sentence that changes there changes the script.
func TestWhatTheInstallReadsOfTheServerIsWhatTheServerWrites(t *testing.T) {
	script := string(linux.Script("postinst"))
	const begins, ends, started = "This server has no owner yet", "The word is taken", "listens on"
	for _, phrase := range []string{`*"` + begins + `"*`, `sed -n '/` + begins + `/,/` + ends + `/p'`, `*"` + started + `"*`} {
		if !strings.Contains(script, phrase) {
			t.Fatalf("the script no longer says %q: this test holds what it reads to the server's lines", phrase)
		}
	}
	if !strings.Contains(said(t, "listens.txt"), " "+started+" ") {
		t.Fatalf("the server does not say %q when it listens: the script waits for it", started)
	}
	// What the script prints: from the line that begins a first start's
	// words to the line that ends them, as its `sed` takes them.
	var printed []string
	in := false
	for _, line := range strings.Split(said(t, "first-start.txt"), "\n") {
		in = in || strings.Contains(line, begins)
		if in {
			printed = append(printed, line)
		}
		if in && strings.Contains(line, ends) {
			break
		}
	}
	whole := strings.Join(printed, "\n")
	if !regexp.MustCompile(`\n\s+[A-Z2-7]{4}(-[A-Z2-7]{4}){7}\n`).MatchString(whole) || !strings.Contains(whole, "http://localhost:32726/") || !strings.Contains(whole, ends) {
		t.Fatalf("of a first start's words the script would print:\n%s", whole)
	}
}

// A container made from the image is told its records' folder, and a home
// that is none: the owner's list of the machine's folders begins at the
// drives and the root.
func TestTheImageTellsTheServerItsRecordsAndNoHome(t *testing.T) {
	told := map[string]string{"ECRAN_DATA_DIR": linux.Records, "HOME": "/nonexistent"}
	cfg, err := readConfig(func(name string) string { return told[name] })
	if err != nil || cfg.dataDir != "/records" {
		t.Fatalf("the server refuses what the image tells it, or keeps its records in %q: %v", cfg.dataDir, err)
	}
	if runtime.GOOS != "windows" && cfg.home != "/nonexistent" {
		t.Fatalf("the home the server is told is %q", cfg.home)
	}
}
