package acts_test

import (
	"context"
	"errors"
	"io"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// T5: a guest reaches what they were not given, spends the household's
// account, or holds plays without end.

const lastDay = "2030-01-06"

// letIn is a guest, and a device of theirs.
func (b *bench) letIn(t *testing.T, token string, given acts.GuestGiven) (string, domain.Device) {
	t.Helper()
	if given.Name == "" {
		given.Name = "A guest"
	}
	if given.LastDay == "" {
		given.LastDay = lastDay
	}
	id, err := b.guests.LetIn(token, given)
	if err != nil {
		t.Fatal(err)
	}
	return id, b.deviceOf(t, id, "theirs")
}

func (b *bench) deviceOf(t *testing.T, guest, id string) domain.Device {
	t.Helper()
	device := domain.Device{ID: id, Name: "Theirs", Platform: "tvos", Guest: guest}
	if err := b.records.AddDevice(device); err != nil {
		t.Fatal(err)
	}
	return device
}

// past moves the clock past the last day.
func (b *bench) past() { b.clock.Advance(6 * 24 * time.Hour) }

func TestLettingInAsksForThePasswordAgain(t *testing.T) {
	p := withPlugins(t)
	given := acts.GuestGiven{Name: "A guest", Collection: true, LastDay: lastDay}
	id, _ := p.letIn(t, p.token, given)
	p.clock.Advance(domain.AskedLife)
	if _, err := p.guests.LetIn(p.token, given); !errors.Is(err, domain.ErrAskAgain) {
		t.Errorf("letting in: %v", err)
	}
	if err := p.guests.Change(p.token, id, given); !errors.Is(err, domain.ErrAskAgain) {
		t.Errorf("changing: %v", err)
	}
	if _, err := p.guests.Invite(p.token, id); !errors.Is(err, domain.ErrAskAgain) {
		t.Errorf("a link: %v", err)
	}
	for name, act := range map[string]func() error{
		"the list":            func() error { _, err := p.guests.All("made-up"); return err },
		"one":                 func() error { _, err := p.guests.One("made-up", id); return err },
		"a link taken back":   func() error { return p.guests.Uninvite("made-up", id) },
		"a guest taken back":  func() error { return p.guests.TakeBack("made-up", id) },
		"letting somebody in": func() error { _, err := p.guests.LetIn("made-up", given); return err },
	} {
		if err := act(); !errors.Is(err, domain.ErrNotSignedIn) {
			t.Errorf("%s without a sign-in: %v", name, err)
		}
	}
	// Taking back narrows: a sign-in is enough.
	if err := p.guests.TakeBack(p.token, id); err != nil || len(p.records.Guests()) != 0 || len(p.records.Devices()) != 0 {
		t.Fatalf("taking back: %v", err)
	}
}

func TestAGuestIsGivenOnlyWhatThereIs(t *testing.T) {
	p := withPlugins(t, "media", "other")
	p.on(t, "media", domain.KindVersions)
	for name, given := range map[string]acts.GuestGiven{
		"a plugin that is not on":    {Name: "A guest", Plugins: []string{"media", "other"}, LastDay: lastDay},
		"the collection as a plugin": {Name: "A guest", Collection: true, Plugins: []string{"collection"}, LastDay: lastDay},
	} {
		if _, err := p.guests.LetIn(p.token, given); !errors.Is(err, domain.ErrNoSuchPlugin) {
			t.Errorf("%s: %v", name, err)
		}
	}
	if _, err := p.guests.LetIn(p.token, acts.GuestGiven{Name: "A guest", LastDay: lastDay}); !errors.Is(err, domain.ErrSeesNothing) {
		t.Errorf("nothing: %v", err)
	}
	if len(p.records.Guests()) != 0 {
		t.Fatal("somebody was let in")
	}
}

// A guest is answered from what they were given and nothing else, and a
// plugin asked for them may start no download and is not told why.
func TestAGuestIsAnsweredFromWhatTheyWereGiven(t *testing.T) {
	c := withCollection(t, "media", "other")
	c.put(t, "Night of the Living Dead (1968) [imdb-tt0063350].mkv", matroska)
	c.collection.Read()
	for _, name := range []string{"media", "other"} {
		c.on(t, name, domain.Kinds...)
		c.calls.Give(name, offer("/"+name))
		c.calls.GiveRows(name, domain.Row{ID: "new", Name: "New"})
	}
	_, theirs := c.letIn(t, c.token, acts.GuestGiven{Plugins: []string{"media"}})
	placed, partial, err := c.plugins.Versions(context.Background(), theirs, "192.0.2.30", film)
	if err != nil || partial || !slices.Equal(labels(placed), []string{"A version at /media"}) {
		t.Fatalf("versions: %v %v %v", labels(placed), partial, err)
	}
	rows, _, err := c.plugins.Rows(context.Background(), theirs, "192.0.2.30")
	if err != nil || len(rows) != 1 || rows[0].ID != "media/new" {
		t.Fatalf("rows: %v %v", rows, err)
	}
	if asked := c.kinds("other"); len(asked) != 0 {
		t.Fatalf("a plugin that is not theirs was asked %v", asked)
	}
	for _, call := range c.calls.Calls() {
		if call.Kind != "" && (call.Asker.MayDownload || call.Asker.Mark == "" || call.Asker.Player != "tvos" || call.Asker.Address != "192.0.2.30") {
			t.Fatalf("told %+v", call.Asker)
		}
	}
	if placed, _, err := c.plugins.Versions(context.Background(), television, "192.0.2.20", film); err != nil || len(placed) != 3 {
		t.Fatalf("the owner's device: %v %v", labels(placed), err)
	}
	if calls := c.calls.Calls(); !calls[len(calls)-1].Asker.MayDownload {
		t.Fatal("the owner's question may start a download")
	}

	// The collection alone.
	id := c.records.Guests()[0].ID
	if err := c.guests.Change(c.token, id, acts.GuestGiven{Name: "A guest", Collection: true, LastDay: lastDay}); err != nil {
		t.Fatal(err)
	}
	placed, partial, err = c.plugins.Versions(context.Background(), theirs, "192.0.2.30", film)
	if err != nil || partial || len(placed) != 1 || strings.HasPrefix(placed[0].Label, "A version at") {
		t.Fatalf("versions of the collection alone: %v %v %v", labels(placed), partial, err)
	}
	if rows, _, err := c.plugins.Rows(context.Background(), theirs, "192.0.2.30"); err != nil || len(rows) != 1 || rows[0].ID != "collection/new" {
		t.Fatalf("rows of the collection alone: %v %v", rows, err)
	}
}

// What a guest no longer sees is not played by a reference they still have.
func TestAReferenceToWhatAGuestNoLongerSeesHasEnded(t *testing.T) {
	c := withCollection(t, "media", "other")
	c.put(t, "Night of the Living Dead (1968) [imdb-tt0063350].mkv", matroska)
	c.collection.Read()
	for _, name := range []string{"media", "other"} {
		c.on(t, name, domain.Kinds...)
		c.calls.Give(name, offer("/"+name))
	}
	id, theirs := c.letIn(t, c.token, acts.GuestGiven{Collection: true, Plugins: []string{"media", "other"}})
	placed, _, err := c.plugins.Versions(context.Background(), theirs, "", film)
	if err != nil || len(placed) != 3 {
		t.Fatalf("%v %v", labels(placed), err)
	}
	if err := c.guests.Change(c.token, id, acts.GuestGiven{Name: "A guest", Plugins: []string{"other"}, LastDay: lastDay}); err != nil {
		t.Fatal(err)
	}
	for _, version := range placed[:2] {
		if _, err := c.plugins.Skip(context.Background(), theirs, "", version.Play); !errors.Is(err, domain.ErrReferenceEnded) {
			t.Errorf("%s asked about: %v", version.Label, err)
		}
		if _, err := c.plays.Play(context.Background(), version.Play, "", "GET", ""); !errors.Is(err, domain.ErrReferenceEnded) {
			t.Errorf("%s played: %v", version.Label, err)
		}
	}
	if _, err := c.plugins.Skip(context.Background(), theirs, "", placed[2].Play); err != nil {
		t.Errorf("what they still see: %v", err)
	}
	// A plugin taken out and turned on again is no guest's.
	if err := c.plugins.TakeOut(c.token, "other"); err != nil {
		t.Fatal(err)
	}
	c.on(t, "other", domain.Kinds...)
	if _, err := c.plugins.Skip(context.Background(), theirs, "", placed[2].Play); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Errorf("a plugin turned on again: %v", err)
	}
	// And a reference of theirs is no other device's of theirs.
	second := c.deviceOf(t, id, "their second")
	if _, err := c.plugins.Skip(context.Background(), second, "", placed[2].Play); !errors.Is(err, domain.ErrNotAReference) {
		t.Errorf("their other device: %v", err)
	}
}

// A guest's last day ends everything a device of theirs asks, and the film
// that plays; another day gives it back to the same device.
func TestAGuestsLastDayEndsWhatTheyAskAndPlay(t *testing.T) {
	c := withCollection(t)
	c.put(t, "Night of the Living Dead (1968) [imdb-tt0063350].mkv", append(slices.Clone(matroska), make([]byte, 1<<20)...))
	c.collection.Read()
	id, theirs := c.letIn(t, c.token, acts.GuestGiven{Collection: true})
	placed, _, err := c.plugins.Versions(context.Background(), theirs, "", film)
	if err != nil || len(placed) != 1 {
		t.Fatal(err)
	}
	played, err := c.plays.Play(context.Background(), placed[0].Play, "", "GET", "")
	if err != nil {
		t.Fatal(err)
	}
	defer played.Done()
	if _, err := io.ReadFull(played.Body, make([]byte, 1000)); err != nil {
		t.Fatal(err)
	}
	c.past()
	if _, err := played.Body.Read(make([]byte, 1000)); !errors.Is(err, domain.ErrPlayCut) {
		t.Errorf("the film that plays: %v", err)
	}
	if _, _, err := c.plugins.Versions(context.Background(), theirs, "", film); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("a list: %v", err)
	}
	if _, _, err := c.plugins.Rows(context.Background(), theirs, ""); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("rows: %v", err)
	}
	if _, err := c.guests.Invite(c.token, id); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("days later: %v", err)
	}
	if err := c.owner.Confirm(c.token, password, home); err != nil {
		t.Fatal(err)
	}
	if _, err := c.guests.Invite(c.token, id); !errors.Is(err, domain.ErrGuestOver) {
		t.Errorf("a link for one whose day is over: %v", err)
	}
	if err := c.guests.Change(c.token, id, acts.GuestGiven{Name: "A guest", Collection: true, LastDay: "2030-01-10"}); err != nil {
		t.Fatal(err)
	}
	if placed, _, err := c.plugins.Versions(context.Background(), theirs, "", film); err != nil || len(placed) != 1 {
		t.Errorf("given another day: %v", err)
	}
}

// An id of a guest there is none of is never the owner's.
func TestADeviceOfAGuestThatIsGoneIsNobodys(t *testing.T) {
	p := withPlugins(t)
	gone := domain.Device{ID: "theirs", Guest: "gone"}
	if _, _, err := p.plugins.Versions(context.Background(), gone, "", film); !errors.Is(err, domain.ErrNotPaired) {
		t.Fatalf("%v", err)
	}
	if err := p.records.AddDevice(gone); !errors.Is(err, domain.ErrNoSuchGuest) {
		t.Fatalf("kept: %v", err)
	}
}

func TestAGuestsListsAreCounted(t *testing.T) {
	p := withPlugins(t, "media")
	p.on(t, "media", domain.KindVersions, domain.KindRows)
	id, theirs := p.letIn(t, p.token, acts.GuestGiven{Plugins: []string{"media"}})
	second := p.deviceOf(t, id, "their second")
	ask := func(device domain.Device) error {
		_, _, err := p.plugins.Versions(context.Background(), device, "", film)
		return err
	}
	for i := range domain.GuestLists {
		if err := ask([]domain.Device{theirs, second}[i%2]); err != nil {
			t.Fatalf("list %d: %v", i+1, err)
		}
	}
	var tooMany *domain.TooMany
	heard := len(p.calls.Calls())
	if err := ask(theirs); !errors.As(err, &tooMany) || tooMany.Wait != domain.GuestListEvery {
		t.Fatalf("one more: %v", err)
	}
	if len(p.calls.Calls()) != heard {
		t.Fatal("the plugin was asked all the same")
	}
	// The first screen's rows are no list of versions, and the owner's
	// devices are not counted.
	if _, _, err := p.plugins.Rows(context.Background(), theirs, ""); err != nil {
		t.Fatalf("rows: %v", err)
	}
	for range domain.GuestLists * 2 {
		if err := ask(television); err != nil {
			t.Fatalf("the owner's: %v", err)
		}
	}
	// One is given back, and then another.
	for range 3 {
		p.clock.Advance(domain.GuestListEvery)
		if err := ask(second); err != nil {
			t.Fatalf("later: %v", err)
		}
		if err := ask(second); !errors.As(err, &tooMany) {
			t.Fatalf("two later: %v", err)
		}
	}
	// And no more than the first lot, however long it was quiet.
	p.clock.Advance(time.Hour * 10)
	asked := 0
	for ask(theirs) == nil {
		asked++
	}
	if asked != domain.GuestLists {
		t.Fatalf("%d after a quiet night", asked)
	}
}

// heldCalls are plugins that hold: each question of versions waits until it is let go.
type heldCalls struct {
	*doubles.PluginCalls
	asked chan struct{}
	goOn  chan struct{}
}

func (h *heldCalls) Versions(ctx context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked) ([]domain.Offer, error) {
	h.asked <- struct{}{}
	<-h.goOn
	return h.PluginCalls.Versions(ctx, plugin, asker, asked)
}

func TestAGuestHasAFewQuestionsWaiting(t *testing.T) {
	b, token := owned(t)
	calls := &heldCalls{PluginCalls: doubles.NewPluginCalls(), asked: make(chan struct{}), goOn: make(chan struct{})}
	calls.Say("media", domain.About{Name: "Media", Kinds: domain.Kinds})
	named := []domain.NamedPlugin{{Name: "media"}}
	plugins := acts.NewPlugins(b.owner, named, b.records, calls, secret.New(b.records, system.Random{}, b.clock), b.clock, t.Logf, b.playing, nil, b.guests)
	if err := plugins.TurnOn(context.Background(), token, "media"); err != nil {
		t.Fatal(err)
	}
	_, theirs := b.letIn(t, token, acts.GuestGiven{Plugins: []string{"media"}})
	ended := make(chan error)
	for range domain.GuestAsksAtOnce {
		go func() {
			_, _, err := plugins.Versions(context.Background(), theirs, "", film)
			ended <- err
		}()
		<-calls.asked
	}
	var tooMany *domain.TooMany
	if _, _, err := plugins.Rows(context.Background(), theirs, ""); !errors.As(err, &tooMany) {
		t.Errorf("one more while they wait: %v", err)
	}
	if _, _, err := plugins.Rows(context.Background(), television, ""); err != nil {
		t.Errorf("the owner's: %v", err)
	}
	close(calls.goOn)
	for range domain.GuestAsksAtOnce {
		if err := <-ended; err != nil {
			t.Errorf("one that waited: %v", err)
		}
	}
	if _, _, err := plugins.Rows(context.Background(), theirs, ""); err != nil {
		t.Errorf("once they are answered: %v", err)
	}
}

func TestAGuestPlaysTwoVersionsAtOnceOverAllTheirDevices(t *testing.T) {
	g := acts.NewPlaying(doubles.NewClock())
	first, second := domain.Device{ID: "first", Guest: "ana"}, domain.Device{ID: "second", Guest: "ana"}
	for reference, device := range map[string]domain.Device{"one": first, "two": second} {
		if _, _, err := g.Begin(reference, device, "media"); err != nil {
			t.Fatal(err)
		}
	}
	if _, _, err := g.Begin("three", second, "media"); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("a third: %v", err)
	}
	for _, other := range []domain.Device{{ID: "the-television"}, {ID: "third", Guest: "ion"}} {
		if _, _, err := g.Begin("of "+other.ID, other, "media"); err != nil {
			t.Fatalf("somebody else's: %v", err)
		}
	}
}

func TestAGuestTakenBackHasTheirPlaysCut(t *testing.T) {
	p := withPlugins(t, "media", "other")
	p.on(t, "media", domain.KindVersions)
	p.on(t, "other", domain.KindVersions)
	given := acts.GuestGiven{Name: "A guest", Collection: true, Plugins: []string{"media", "other"}, LastDay: lastDay}
	id, theirs := p.letIn(t, p.token, given)
	second := p.deviceOf(t, id, "their second")
	begin := func(reference string, device domain.Device, plugin string) context.Context {
		ctx, _, err := p.playing.Begin(reference, device, plugin)
		if err != nil {
			t.Fatal(err)
		}
		return ctx
	}
	media, other := begin("one", theirs, "media"), begin("two", second, "other")
	owners := begin("three", television, "media")

	// What they no longer see is cut, and no more.
	given.Plugins = []string{"other"}
	if err := p.guests.Change(p.token, id, given); err != nil {
		t.Fatal(err)
	}
	if !errors.Is(context.Cause(media), domain.ErrPlayCut) || other.Err() != nil {
		t.Fatalf("a plugin taken from them: %v, %v", context.Cause(media), other.Err())
	}
	// A nearer last day cuts what plays: the app goes on by asking again.
	given.LastDay = "2030-01-02"
	if err := p.guests.Change(p.token, id, given); err != nil {
		t.Fatal(err)
	}
	if !errors.Is(context.Cause(other), domain.ErrPlayCut) {
		t.Fatalf("a nearer last day: %v", context.Cause(other))
	}
	other = begin("two", second, "other")
	if err := p.guests.TakeBack(p.token, id); err != nil {
		t.Fatal(err)
	}
	if !errors.Is(context.Cause(other), domain.ErrPlayCut) || owners.Err() != nil {
		t.Fatalf("taken back: theirs %v, the owner's %v", context.Cause(other), owners.Err())
	}
	if len(p.records.Devices()) != 0 {
		t.Fatal("a device of theirs was kept")
	}
}

// takenBetween takes something back the moment a play was looked at, before it is counted.
type takenBetween struct {
	*doubles.Records
	then func()
}

func (r *takenBetween) PluginsOn() []domain.PluginOn {
	on := r.Records.PluginsOn()
	if then := r.then; then != nil {
		r.then = nil
		then()
	}
	return on
}

func TestAPlayBegunAsItIsTakenBackIsRefused(t *testing.T) {
	b, token := owned(t)
	calls := doubles.NewPluginCalls()
	calls.Say("media", domain.About{Name: "Media", Kinds: domain.Kinds})
	calls.Give("media", offer("/media"))
	kept := &takenBetween{Records: b.records}
	plugins := acts.NewPlugins(b.owner, []domain.NamedPlugin{{Name: "media"}}, kept, calls, secret.New(b.records, system.Random{}, b.clock), b.clock, t.Logf, b.playing, nil, b.guests)
	if err := plugins.TurnOn(context.Background(), token, "media"); err != nil {
		t.Fatal(err)
	}
	id, theirs := b.letIn(t, token, acts.GuestGiven{Plugins: []string{"media"}})
	placed, _, err := plugins.Versions(context.Background(), theirs, "", film)
	if err != nil {
		t.Fatal(err)
	}
	plays := acts.NewPlays(plugins, b.records, doubles.NoPlays{}, b.playing)
	kept.then = func() {
		if err := b.guests.TakeBack(token, id); err != nil {
			t.Error(err)
		}
	}
	// NoPlays would answer that nothing is available: the plugin is not asked.
	if _, err := plays.Play(context.Background(), placed[0].Play, "", "GET", ""); !errors.Is(err, domain.ErrNotAReference) {
		t.Fatalf("%v", err)
	}
	if kept.then != nil {
		t.Fatal("nothing was taken back meanwhile")
	}
	b.clock.Advance(domain.PlayHold)
	if b.playing.Flowing("theirs") != 0 {
		t.Fatal("it is still counted")
	}
}

// The link.

func (p *pairingBench) invited(t *testing.T) (id, link string) {
	t.Helper()
	id, err := p.guests.LetIn(p.token, acts.GuestGiven{Name: "A guest", Collection: true, LastDay: "2030-01-20"})
	if err != nil {
		t.Fatal(err)
	}
	if link, err = p.guests.Invite(p.token, id); err != nil {
		t.Fatal(err)
	}
	return id, link
}

func TestALinkPairsOneDeviceOfItsGuests(t *testing.T) {
	p := withPairing(t)
	id, link := p.invited(t)
	device := doubles.NewDevice(code)

	// A code mistyped spends nothing of the link.
	if err := p.pairing.TypeInvited(link, "1234", home); !errors.Is(err, domain.ErrNotACode) {
		t.Fatalf("not a code: %v", err)
	}
	if err := p.pairing.TypeInvited(link, otherCode, home); err != nil {
		t.Fatal(err)
	}
	if _, proved := p.ask(t, device); proved {
		t.Fatal("paired by a code it does not show")
	}
	device = doubles.NewDevice(code)
	if err := p.pairing.TypeInvited(link, code, home); err != nil {
		t.Fatal(err)
	}
	if answered, proved := p.ask(t, device); !answered || !proved {
		t.Fatalf("answered %v, proved %v", answered, proved)
	}
	handover, err := p.prove(device, "Their television")
	if err != nil {
		t.Fatal(err)
	}
	kept, err := p.devices.Who(handover.Credential)
	if err != nil || kept.Guest != id {
		t.Fatalf("whose it is: %q %v", kept.Guest, err)
	}
	// The link's page says so; the owner's says nothing of it.
	if state, paired := p.pairing.StateInvited(link); state != acts.CodePaired || paired.Name != "Their television" {
		t.Fatalf("the link's page: %v %v", state, paired)
	}
	if state, _ := p.pairing.State(); state != acts.NoCode {
		t.Fatalf("the owner's page: %v", state)
	}
	// It is used up.
	if err := p.pairing.TypeInvited(link, otherCode, home); !errors.Is(err, domain.ErrInvitationOver) {
		t.Fatalf("a second device: %v", err)
	}
	if guest, _ := p.records.Guest(id); guest.Invitation != nil {
		t.Fatal("the link is still kept")
	}
}

func TestALinkThatIsOverPairsNothing(t *testing.T) {
	for name, end := range map[string]func(p *pairingBench, id string){
		"taken back":           func(p *pairingBench, id string) { p.guests.Uninvite(p.token, id) },
		"replaced":             func(p *pairingBench, id string) { p.guests.Invite(p.token, id) },
		"its guest taken back": func(p *pairingBench, id string) { p.guests.TakeBack(p.token, id) },
	} {
		t.Run(name, func(t *testing.T) {
			p := withPairing(t)
			id, link := p.invited(t)
			device := doubles.NewDevice(code)
			if err := p.pairing.TypeInvited(link, code, home); err != nil {
				t.Fatal(err)
			}
			if _, proved := p.ask(t, device); !proved {
				t.Fatal("not answered")
			}
			// Between the code and the proof.
			end(p, id)
			if _, err := p.prove(device, "Their television"); !errors.Is(err, domain.ErrInvitationOver) {
				t.Errorf("the proof: %v", err)
			}
			if err := p.pairing.TypeInvited(link, otherCode, home); !errors.Is(err, domain.ErrInvitationOver) {
				t.Errorf("another code: %v", err)
			}
			if len(p.records.Devices()) != 0 {
				t.Error("a device was kept")
			}
		})
	}
	p := withPairing(t)
	_, link := p.invited(t)
	for _, other := range []string{"", "made-up", link + "A", link[:len(link)-1], strings.Repeat("A", len(link))} {
		if err := p.pairing.TypeInvited(other, code, home); !errors.Is(err, domain.ErrInvitationOver) {
			t.Errorf("%q: %v", other, err)
		}
	}
	p.clock.Advance(domain.InvitationLife - time.Second)
	if err := p.pairing.TypeInvited(link, code, home); err != nil {
		t.Errorf("its last second: %v", err)
	}
	p.clock.Advance(time.Second)
	if err := p.pairing.TypeInvited(link, code, home); !errors.Is(err, domain.ErrInvitationOver) {
		t.Errorf("after seven days: %v", err)
	}
}

// One code stands at a time, and a guest's takes nobody's place.
func TestTheOwnersCodeWins(t *testing.T) {
	p := withPairing(t)
	_, link := p.invited(t)
	_, other := p.invited(t)
	if err := p.pairing.Type(p.token, code, domain.OwnersOwn, home); err != nil {
		t.Fatal(err)
	}
	if err := p.pairing.TypeInvited(link, otherCode, home); !errors.Is(err, domain.ErrAnotherPairing) {
		t.Fatalf("over the owner's: %v", err)
	}
	if answered, proved := p.ask(t, doubles.NewDevice(code)); !answered || !proved {
		t.Fatal("the owner's code no longer stands")
	}
	p.clock.Advance(domain.TypedCodeLife)
	if err := p.pairing.TypeInvited(link, otherCode, home); err != nil {
		t.Fatalf("a minute later: %v", err)
	}
	if err := p.pairing.TypeInvited(other, code, home); !errors.Is(err, domain.ErrAnotherPairing) {
		t.Fatalf("over another guest's: %v", err)
	}
	if state, _ := p.pairing.StateInvited(other); state != acts.NoCode {
		t.Fatalf("another guest's page says: %v", state)
	}
	if err := p.pairing.Type(p.token, code, domain.OwnersOwn, home); err != nil {
		t.Fatal(err)
	}
	if answered, proved := p.ask(t, doubles.NewDevice(code)); !answered || !proved {
		t.Fatal("the owner's code did not take the guest's place")
	}
}

func TestALinkTakesAFewCodes(t *testing.T) {
	p := withPairing(t)
	id, link := p.invited(t)
	for range domain.InvitationCodes {
		if err := p.pairing.TypeInvited(link, code, home); err != nil {
			t.Fatal(err)
		}
	}
	if err := p.pairing.TypeInvited(link, code, home); !errors.Is(err, domain.ErrInvitationOver) {
		t.Fatalf("one more: %v", err)
	}
	if guest, _ := p.records.Guest(id); guest.Invitation != nil {
		t.Fatal("the link still stands")
	}
}

// At home the owner types the code a guest's device shows.
func TestTheOwnerPairsAGuestsDevice(t *testing.T) {
	p := withPairing(t)
	id, link := p.invited(t)
	device := doubles.NewDevice(code)
	if err := p.pairing.Type(p.token, code, "made-up", home); !errors.Is(err, domain.ErrNoSuchGuest) {
		t.Fatalf("a guest there is none of: %v", err)
	}
	// Not said whose it is, it is not taken for the owner's.
	if err := p.pairing.Type(p.token, code, "", home); !errors.Is(err, domain.ErrNotSaidWhose) {
		t.Fatalf("not said whose it is: %v", err)
	}
	if err := p.pairing.Type(p.token, code, domain.OwnersOwn, home); err != nil {
		t.Fatalf("the owner's own: %v", err)
	}
	if err := p.pairing.Type(p.token, code, id, home); err != nil {
		t.Fatal(err)
	}
	p.ask(t, device)
	handover, err := p.prove(device, "Their television")
	if err != nil {
		t.Fatal(err)
	}
	if kept, err := p.devices.Who(handover.Credential); err != nil || kept.Guest != id {
		t.Fatalf("whose it is: %q %v", kept.Guest, err)
	}
	// Their link is for another device, and stands.
	if _, err := p.guests.Invited(link); err != nil {
		t.Fatalf("their link: %v", err)
	}
	p.clock.Advance(20 * 24 * time.Hour)
	before := p.records.Devices()[0].Used
	if _, err := p.devices.Who(handover.Credential); !errors.Is(err, domain.ErrGuestOver) {
		t.Fatalf("after their last day: %v", err)
	}
	if p.records.Devices()[0].Used != before {
		t.Fatal("the day was noted of a device that was refused")
	}
}
