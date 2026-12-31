package records_test

import (
	"errors"
	"os"
	"path/filepath"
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
		"a member nobody wrote":           `{"check": "all", "channel": "stable", "install": true}`,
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
