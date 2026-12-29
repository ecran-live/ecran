package main

import (
	"context"
	"net"
	"net/netip"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
)

func TestWhatTheServerIsCalledOnTheNetwork(t *testing.T) {
	told := func(values map[string]string) (config, error) {
		values["ECRAN_DATA_DIR"] = "/srv/ecran"
		return readConfig(env(values))
	}
	cfg, err := told(map[string]string{})
	if err != nil || !cfg.announce || cfg.name != "" {
		t.Fatalf("told nothing: %q, %v, %v", cfg.name, cfg.announce, err)
	}
	cfg, err = told(map[string]string{"ECRAN_NAME": " Ecran upstairs "})
	if err != nil || !cfg.announce || cfg.name != "Ecran upstairs" {
		t.Fatalf("told a name: %q, %v, %v", cfg.name, cfg.announce, err)
	}
	if cfg, err = told(map[string]string{"ECRAN_ANNOUNCE": "off"}); err != nil || cfg.announce {
		t.Fatalf("turned off: %v, %v", cfg.announce, err)
	}
	for variable, values := range map[string][]string{
		"ECRAN_NAME":     {" ", "two\nlines", strings.Repeat("a", 57), "\xff", "a\u202eb"},
		"ECRAN_ANNOUNCE": {"on", "0", "Off"},
	} {
		for _, given := range values {
			if _, err := told(map[string]string{variable: given}); err == nil || !strings.Contains(err.Error(), variable) {
				t.Errorf("%s=%q: %v", variable, given, err)
			}
		}
	}
	if _, err := told(map[string]string{"ECRAN_NAME": strings.Repeat("a", domain.ServerNameMostBytes)}); err != nil {
		t.Errorf("the longest name: %v", err)
	}
}

// A server that listens on its own machine alone is nobody else's to find,
// and says so in its log; turned off, it says nothing of it.
func TestAServerOnItsOwnMachineIsNotAnnounced(t *testing.T) {
	_, out := started(t, t.TempDir())
	for end := time.Now().Add(10 * time.Second); !strings.Contains(out.String(), "the server is not announced: it listens on 127.0.0.1:"); {
		if time.Now().After(end) {
			t.Fatalf("the log: %s", out.String())
		}
		time.Sleep(10 * time.Millisecond)
	}
	_, out = startedWith(t, map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_ANNOUNCE": "off"})
	time.Sleep(100 * time.Millisecond)
	if strings.Contains(out.String(), "announced") {
		t.Fatalf("turned off: %s", out.String())
	}
}

// What cannot be announced ends at once, so that a server's end waits for
// nothing.
func TestNothingToAnnounceEndsAtOnce(t *testing.T) {
	at := net.TCPAddrFromAddrPort(netip.MustParseAddrPort("203.0.113.9:32726"))
	found, gone := announceServer(context.Background(), true, "Ecran", at, system.Random{}, func(string, ...any) {})
	select {
	case <-gone:
	case <-time.After(5 * time.Second):
		t.Fatal("it goes on")
	}
	// What the owner's page is told of it: on its own, at its port.
	if finding := found.Finding(); !finding.Alone || finding.Off || finding.Found() || finding.Port != 32726 {
		t.Fatalf("%+v", finding)
	}
	off, gone := announceServer(context.Background(), false, "Ecran", at, system.Random{}, func(string, ...any) {})
	select {
	case <-gone:
	case <-time.After(5 * time.Second):
		t.Fatal("switched off, it goes on")
	}
	if finding := off.Finding(); !finding.Off || !finding.Alone || finding.Found() {
		t.Fatalf("%+v", finding)
	}
}
