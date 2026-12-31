package main

import (
	"context"
	"io"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/signed"
)

func TestTheServerIsToldWhetherItAsksForANewerVersion(t *testing.T) {
	told := func(given string) (config, error) {
		return readConfig(env(map[string]string{"ECRAN_DATA_DIR": "/srv/ecran", "ECRAN_UPDATES": given}))
	}
	if cfg, err := told(""); err != nil || !cfg.updates {
		t.Fatalf("told nothing: %v, %v", cfg.updates, err)
	}
	if cfg, err := told("off"); err != nil || cfg.updates {
		t.Fatalf("switched off: %v, %v", cfg.updates, err)
	}
	for _, given := range []string{"on", "0", "Off", "no", " off"} {
		if _, err := told(given); err == nil || !strings.Contains(err.Error(), "ECRAN_UPDATES") {
			t.Errorf("ECRAN_UPDATES=%q: %v", given, err)
		}
	}
	// What it was told is what the asking is made with.
	signer := doubles.NewSigner()
	for given, asks := range map[string]bool{"": true, "off": false} {
		cfg, _ := told(given)
		if got := updatesOf(cfg, "0.1.0", signer.Keys(), &doubles.Records{}, &doubles.Internet{}, doubles.NewClock(), nil).Asks(); got != asks {
			t.Errorf("ECRAN_UPDATES=%q: a release asks: %v", given, got)
		}
	}
	// And the program does not start on such a word. (Were it to start, it
	// would end at once, on its own machine and unannounced.)
	ended, end := context.WithCancel(context.Background())
	end()
	err := run(ended, env(map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_ANNOUNCE": "off", "ECRAN_UPDATES": "yes"}), io.Discard, nil)
	if err == nil || !strings.Contains(err.Error(), "ECRAN_UPDATES") {
		t.Errorf("a server told a word it does not take started: %v", err)
	}
}

// The program asks on its own clock, and a server that asks nobody has no
// clock for it: the internet here is the test's own.
func TestTheProgramAsksForANewerVersionOnItsClock(t *testing.T) {
	signer, internet, clock := doubles.NewSigner(), &doubles.Internet{}, doubles.NewClock()
	internet.Answer = func([]string, string) (domain.Fetched, error) {
		return domain.Fetched{Status: 200, Body: signer.Newest(domain.ReleaseNamespace, "0.2.0")}, nil
	}
	ctx, end := context.WithCancel(context.Background())
	defer end()

	updates := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, clock, nil)
	clock.Advance(domain.UpdatesFirst)
	done := make(chan struct{})
	go func() {
		defer close(done)
		askUpdates(ctx, updates, time.Millisecond)
	}()
	for waited := 0; !updates.State().Newer(); waited++ {
		if waited > 5000 {
			t.Fatal("the program did not ask")
		}
		time.Sleep(time.Millisecond)
	}
	end()
	select {
	case <-done:
	case <-time.After(5 * time.Second):
		t.Fatal("the asking outlived the server")
	}

	// A press at the page is asked for at once, not at the clock's next
	// look, which here is a day away.
	pressed := acts.NewUpdates(true, "0.1.0", signer.Keys(), &doubles.Records{}, internet, clock, nil)
	waiting, stop := context.WithCancel(context.Background())
	defer stop()
	go askUpdates(waiting, pressed, 24*time.Hour)
	pressed.AskNow()
	for waited := 0; pressed.State().Asked.IsZero(); waited++ {
		if waited > 5000 {
			t.Fatal("a press was not asked for until the clock's next look")
		}
		time.Sleep(time.Millisecond)
	}
	stop()

	// Switched off, or no release: the function is over at once, and
	// nobody was asked.
	before := len(internet.Fetched())
	for _, nobody := range []*acts.Updates{
		acts.NewUpdates(false, "0.1.0", signer.Keys(), &doubles.Records{}, internet, clock, nil),
		acts.NewUpdates(true, "0.0.0", signer.Keys(), &doubles.Records{}, internet, clock, nil),
	} {
		clock.Advance(domain.UpdatesEvery)
		over := make(chan struct{})
		go func() {
			defer close(over)
			askUpdates(context.Background(), nobody, time.Millisecond)
		}()
		select {
		case <-over:
		case <-time.After(5 * time.Second):
			t.Fatal("a server that asks nobody keeps a clock for it")
		}
	}
	if len(internet.Fetched()) != before {
		t.Fatalf("asked: %+v", internet.Fetched()[before:])
	}
}

// A server built from the repository is no release, and no test's server
// asks the internet: its version is that of no release.
func TestAServerBuiltFromTheSourceAsksNobody(t *testing.T) {
	version, ok := domain.ReadReleaseVersion(domain.Version)
	if !ok || !version.IsNone() {
		t.Fatalf("the version a build from the source carries is %q", domain.Version)
	}
	if acts.NewUpdates(true, domain.Version, signed.Keys(), &doubles.Records{}, &doubles.Internet{}, doubles.NewClock(), nil).Asks() {
		t.Fatal("a server built from the source asks")
	}
}
