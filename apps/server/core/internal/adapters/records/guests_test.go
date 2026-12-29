package records_test

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
)

func guest(id string) domain.Guest {
	return domain.Guest{ID: id, Name: "Guest " + id, Collection: true, Plugins: []string{"media", "other"}, Since: since, Until: since.Add(30 * 24 * time.Hour)}
}

// invited is a guest with a link, and the link's secret.
func invited(t *testing.T, id string) (domain.Guest, string) {
	t.Helper()
	secret, kept, err := domain.NewInvitation(system.Random{})
	if err != nil {
		t.Fatal(err)
	}
	g := guest(id)
	g.Invitation = &domain.Invitation{Secret: kept, Since: since}
	return g, secret
}

func TestTheGuestsOutliveTheServer(t *testing.T) {
	dir := t.TempDir()
	f := open(t, dir)
	ana, secret := invited(t, "ana")
	if err := errors.Join(f.AddGuest(ana), f.AddGuest(guest("ion"))); err != nil {
		t.Fatal(err)
	}
	theirs := device("theirs", "Their television")
	theirs.Guest = "ion"
	if err := f.AddDevice(theirs); err != nil {
		t.Fatal(err)
	}
	written, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if strings.Contains(string(written), secret) {
		t.Fatal("the link's secret is in the records")
	}
	f.Close()
	again := open(t, dir)
	if got := again.Guests(); len(got) != 2 || !reflect.DeepEqual(got[0], ana) || !reflect.DeepEqual(got[1], guest("ion")) {
		t.Fatalf("read back: %+v", got)
	}
	if kept, _ := again.Device("theirs"); kept.Guest != "ion" {
		t.Fatalf("the device's guest: %q", kept.Guest)
	}
	// A guest goes with their devices, and nobody else's.
	if err := errors.Join(again.AddDevice(device("the-owners", "The television")), again.RemoveGuest("ion")); err != nil {
		t.Fatal(err)
	}
	if devices := again.Devices(); len(devices) != 1 || devices[0].ID != "the-owners" {
		t.Fatalf("left: %+v", devices)
	}
	if err := again.RemoveGuest("ion"); !errors.Is(err, domain.ErrNoSuchGuest) {
		t.Fatalf("twice: %v", err)
	}
	if err := again.AddDevice(theirs); !errors.Is(err, domain.ErrNoSuchGuest) {
		t.Fatalf("a device of a guest who is gone: %v", err)
	}
}

// Of two that come with one link, one is refused: the link is looked at and
// used up in one step.
func TestALinkIsUsedOnce(t *testing.T) {
	f := open(t, t.TempDir())
	ana, secret := invited(t, "ana")
	if err := f.AddGuest(ana); err != nil {
		t.Fatal(err)
	}
	link, _ := domain.ReadInvitation(secret)
	const many = 8
	answers := make([]error, many)
	var wait sync.WaitGroup
	for i := range many {
		wait.Go(func() { answers[i] = f.AddInvited(device(fmt.Sprint("device-", i), "A device"), link, since) })
	}
	wait.Wait()
	in := 0
	for _, err := range answers {
		switch {
		case err == nil:
			in++
		case !errors.Is(err, domain.ErrInvitationOver):
			t.Errorf("%v", err)
		}
	}
	devices := f.Devices()
	if in != 1 || len(devices) != 1 || devices[0].Guest != "ana" {
		t.Fatalf("%d got in: %+v", in, devices)
	}
	if kept, _ := f.Guest("ana"); kept.Invitation != nil {
		t.Fatal("the link still stands")
	}
}

func TestALinkStandsForItsDaysAndItsGuests(t *testing.T) {
	f := open(t, t.TempDir())
	ana, secret := invited(t, "ana")
	ana.Until = since.Add(24 * time.Hour)
	ion, other := invited(t, "ion")
	if err := errors.Join(f.AddGuest(ana), f.AddGuest(ion)); err != nil {
		t.Fatal(err)
	}
	link, _ := domain.ReadInvitation(secret)
	if err := f.AddInvited(device("one", "A device"), link, ana.Until); !errors.Is(err, domain.ErrInvitationOver) {
		t.Errorf("after the guest's last day: %v", err)
	}
	link, _ = domain.ReadInvitation(other)
	if err := f.AddInvited(device("one", "A device"), link, since.Add(domain.InvitationLife)); !errors.Is(err, domain.ErrInvitationOver) {
		t.Errorf("after the link's life: %v", err)
	}
	if len(f.Devices()) != 0 {
		t.Fatal("a device was kept")
	}
}

func TestAPluginTakenOutIsNoGuests(t *testing.T) {
	f := open(t, t.TempDir())
	media := domain.PluginOn{Name: "media", Kinds: []domain.Kind{domain.KindRows}, Since: since}
	if err := errors.Join(f.AddGuest(guest("ana")), f.TurnOn(media), f.TurnOff("media"), f.TurnOn(media)); err != nil {
		t.Fatal(err)
	}
	if kept, _ := f.Guest("ana"); kept.Sees("media") || !kept.Sees("other") {
		t.Fatalf("sees %v", kept.Plugins)
	}
}

func TestTheServerKeepsAtMostSoManyGuests(t *testing.T) {
	f := open(t, t.TempDir())
	for i := range domain.MaxGuests {
		if err := f.AddGuest(guest(fmt.Sprint("guest-", i))); err != nil {
			t.Fatal(err)
		}
	}
	if err := f.AddGuest(guest("one-more")); !errors.Is(err, domain.ErrTooManyGuests) {
		t.Fatalf("%v", err)
	}
}

// A device of a guest there is none of would be taken for the owner's, or
// for another's: a file that has one is refused whole.
func TestGuestsThatCannotBeAreARefusal(t *testing.T) {
	const device = `{"id":"d","secret":"` + "00000000000000000000000000000000" + "00000000000000000000000000000000" + `","name":"A","since":"2030-01-01T00:00:00Z","guest":"ana"}`
	const ana = `{"id":"ana","name":"Ana","since":"2030-01-01T00:00:00Z","until":"2030-02-01T00:00:00Z"}`
	for name, c := range map[string]struct {
		body string
		good bool
	}{
		"a guest and a device of theirs": {`"devices":[` + device + `],"guests":[` + ana + `]`, true},
		"a device of nobody's":           {`"devices":[` + device + `]`, false},
		"two with one id":                {`"guests":[` + ana + `,` + ana + `]`, false},
		"one without a last day":         {`"guests":[{"id":"ana","name":"Ana","since":"2030-01-01T00:00:00Z"}]`, false},
		"a link without its hash":        {`"guests":[` + strings.Replace(ana, `"id"`, `"invitation":{"secret":"00","since":"2030-01-01T00:00:00Z"},"id"`, 1) + `]`, false},
	} {
		dir := t.TempDir()
		os.WriteFile(filepath.Join(dir, "records.json"), []byte(`{"version":1,`+c.body+`}`), 0o600)
		f, err := records.Open(dir)
		if c.good != (err == nil) || !c.good && !errors.Is(err, records.ErrUnreadable) {
			t.Errorf("%s: %v", name, err)
		}
		if err == nil {
			f.Close()
		}
	}
}
