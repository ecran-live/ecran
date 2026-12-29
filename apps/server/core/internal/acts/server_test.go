package acts_test

import (
	"errors"
	"net/netip"
	"slices"
	"testing"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

func TestTheServerIsCalledWhatItsOwnerSays(t *testing.T) {
	b, token := owned(t)
	network := &doubles.Announcing{}
	server := acts.NewServer(b.owner, b.records, b.clock, "", "/the/records")
	server.AnnouncedBy(network)
	if server.Name() != domain.ServerName {
		t.Fatalf("before it is named: %q", server.Name())
	}
	if err := server.Rename(token, password, home, "  Ecran upstairs "); err != nil {
		t.Fatal(err)
	}
	if server.Name() != "Ecran upstairs" || !slices.Equal(network.Called(), []string{"Ecran upstairs"}) {
		t.Fatalf("%q, told the network %q", server.Name(), network.Called())
	}
	state, err := server.State(token)
	if err != nil || state.Name != "Ecran upstairs" || state.Ruled || state.Waiting != "" || state.Records != "/the/records" {
		t.Fatalf("%+v %v", state, err)
	}
	// A server started again is called so, with no variable to say it.
	if again := acts.NewServer(b.owner, b.records, b.clock, "", ""); again.Name() != "Ecran upstairs" {
		t.Fatalf("after a start: %q", again.Name())
	}
}

// The name is what every app on the network is shown, and what a guest's
// link says: it is given on the password, in the same form.
func TestTheServerIsNamedOnThePasswordGivenWithTheName(t *testing.T) {
	b, token := owned(t)
	network := &doubles.Announcing{}
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	server.AnnouncedBy(network)
	if err := server.Rename(token, "not the password at all", home, "Theirs"); !errors.Is(err, domain.ErrWrongPassword) {
		t.Fatalf("a wrong password: %v", err)
	}
	if err := server.Rename("no sign-in", password, home, "Theirs"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	b.clock.Advance(domain.ThrottleLongestWait)
	for _, given := range []string{"", "   ", "two\nlines", "a name \u202e turned", string(make([]byte, domain.ServerNameMostBytes+1))} {
		if err := server.Rename(token, password, home, given); !errors.Is(err, domain.ErrNotAServerName) {
			t.Fatalf("%q: %v", given, err)
		}
	}
	if _, kept := b.records.ServerName(); kept || server.Name() != domain.ServerName || len(network.Called()) != 0 {
		t.Fatalf("the server was named: %q, %q", server.Name(), network.Called())
	}
}

// A variable that is set rules: the page gives no name, and one given there
// before waits.
func TestWhereAVariableNamesTheServerThePageDoesNot(t *testing.T) {
	b, token := owned(t)
	if err := acts.NewServer(b.owner, b.records, b.clock, "", "").Rename(token, password, home, "Named at the page"); err != nil {
		t.Fatal(err)
	}
	network := &doubles.Announcing{}
	server := acts.NewServer(b.owner, b.records, b.clock, "Named when started", "")
	server.AnnouncedBy(network)
	if server.Name() != "Named when started" {
		t.Fatalf("%q", server.Name())
	}
	if err := server.Rename(token, password, home, "Another"); !errors.Is(err, domain.ErrNameRuled) {
		t.Fatalf("%v", err)
	}
	if kept, _ := b.records.ServerName(); kept != "Named at the page" || len(network.Called()) != 0 {
		t.Fatalf("kept %q, told the network %q", kept, network.Called())
	}
	if state, _ := server.State(token); !state.Ruled || state.Waiting != "Named at the page" || state.Name != "Named when started" {
		t.Fatalf("%+v", state)
	}
}

func TestHowTheServerIsFoundIsTheOwnersToKnow(t *testing.T) {
	b, token := owned(t)
	server := acts.NewServer(b.owner, b.records, b.clock, "", "")
	if _, err := server.State("no sign-in"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("%v", err)
	}
	// Before anything announces it, it is on its own.
	if state, _ := server.State(token); !state.Finding.Alone || state.Finding.Found() {
		t.Fatalf("%+v", state.Finding)
	}
	network := &doubles.Announcing{Now: domain.Finding{Name: "Ecran (2)", Port: 32726, Networks: []domain.FoundOn{
		{Network: "en0", Addresses: []netip.Addr{netip.MustParseAddr("192.168.0.10")}, Why: domain.NotFoundRefused},
	}}}
	server.AnnouncedBy(network)
	state, _ := server.State(token)
	if state.Finding.Found() || !state.Finding.Refused() || state.Finding.Name != "Ecran (2)" {
		t.Fatalf("%+v", state.Finding)
	}
	network.Now.Networks[0].Announced = true
	if state, _ = server.State(token); !state.Finding.Found() {
		t.Fatalf("what is so now is not said: %+v", state.Finding)
	}
}
