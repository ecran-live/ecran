package acts_test

import (
	"context"
	"errors"
	"slices"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

type pluginsBench struct {
	*bench
	token   string
	calls   *doubles.PluginCalls
	plugins *acts.Plugins
}

// withPlugins is a server with its owner, and plugins named in this order.
func withPlugins(t *testing.T, names ...string) *pluginsBench {
	t.Helper()
	b, token := owned(t)
	var named []domain.NamedPlugin
	for _, name := range names {
		named = append(named, domain.NamedPlugin{Name: name, Address: "http://127.0.0.1:7000", Key: "a key long enough to be one, and made up"})
	}
	p := &pluginsBench{bench: b, token: token, calls: doubles.NewPluginCalls()}
	p.plugins = acts.NewPlugins(b.owner, named, b.records, p.calls, secret.New(b.records, system.Random{}, b.clock), b.clock, t.Logf,
		b.playing, nil, b.guests)
	return p
}

// on turns a plugin on, saying the kinds it answers.
func (p *pluginsBench) on(t *testing.T, name string, kinds ...domain.Kind) {
	t.Helper()
	p.calls.Say(name, domain.About{Name: "The plugin " + name, Kinds: kinds})
	if err := p.plugins.TurnOn(context.Background(), p.token, name); err != nil {
		t.Fatalf("turning %s on: %v", name, err)
	}
}

var (
	television = domain.Device{ID: "the-television-id", Platform: "tvos"}
	laptop     = domain.Device{ID: "the-laptop-id", Platform: "macos"}
	film       = domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}}
)

func offer(path string) domain.Offer { return domain.Offer{Path: path, Label: "A version at " + path} }

func (p *pluginsBench) kinds(name string) []domain.Kind {
	var asked []domain.Kind
	for _, call := range p.calls.Calls() {
		if call.Plugin == name && call.Kind != "" {
			asked = append(asked, call.Kind)
		}
	}
	return asked
}

// Adding a plugin widens the server: the password is asked for again.
func TestTurningAPluginOnAsksForThePasswordAgain(t *testing.T) {
	p := withPlugins(t, "media")
	p.calls.Say("media", domain.About{Name: "Media", Kinds: []domain.Kind{domain.KindRows}})
	p.clock.Advance(domain.AskedLife + time.Second)
	if err := p.plugins.TurnOn(context.Background(), p.token, "media"); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("%v", err)
	}
	if _, err := p.plugins.Offered(context.Background(), p.token); !errors.Is(err, domain.ErrAskAgain) {
		t.Fatalf("the page that offers them: %v", err)
	}
	if err := p.plugins.TurnOn(context.Background(), "not a sign-in", "media"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("without a sign-in: %v", err)
	}
	if len(p.records.PluginsOn()) != 0 || len(p.calls.Calls()) != 0 {
		t.Fatal("a plugin was asked, or turned on")
	}
	if _, has := p.records.Secret(); has {
		t.Fatal("a secret was made")
	}
	// Taking one out narrows the server: a sign-in is enough.
	p.records.TurnOn(domain.PluginOn{Name: "media", Kinds: []domain.Kind{domain.KindRows}})
	if err := p.plugins.TakeOut(p.token, "media"); err != nil {
		t.Fatalf("taking it out: %v", err)
	}
	if err := p.plugins.TakeOut("not a sign-in", "media"); !errors.Is(err, domain.ErrNotSignedIn) {
		t.Fatalf("taking out without a sign-in: %v", err)
	}
}

func TestOnlyANamedPluginThatAnswersIsTurnedOn(t *testing.T) {
	p := withPlugins(t, "media", "quiet", "gone")
	ctx := context.Background()
	if err := p.plugins.TurnOn(ctx, p.token, "other"); !errors.Is(err, domain.ErrNoSuchPlugin) {
		t.Fatalf("a plugin nobody named: %v", err)
	}
	p.calls.Say("quiet", domain.About{Name: "Quiet"})
	if err := p.plugins.TurnOn(ctx, p.token, "quiet"); !errors.Is(err, domain.ErrPluginAnswersNothing) {
		t.Fatalf("a plugin that answers nothing: %v", err)
	}
	p.calls.Fail("gone", domain.ErrPluginSilent)
	if err := p.plugins.TurnOn(ctx, p.token, "gone"); !errors.Is(err, domain.ErrPluginSilent) {
		t.Fatalf("a plugin that cannot be reached: %v", err)
	}
	if len(p.records.PluginsOn()) != 0 {
		t.Fatal("a plugin was turned on")
	}
	p.on(t, "media", domain.KindVersions, domain.KindRows)
	if on := p.records.PluginsOn(); len(on) != 1 || on[0].Name != "media" || !on[0].Asks(domain.KindRows) || on[0].Asks(domain.KindSkip) {
		t.Fatalf("%+v", on)
	}
	if _, has := p.records.Secret(); !has {
		t.Fatal("no secret was made when a plugin was turned on")
	}
}

// A plugin is asked only the kinds it said it answers when it was turned
// on: one it says later waits for the owner to turn it on again.
func TestAPluginIsAskedOnlyWhatItSaidWhenItWasTurnedOn(t *testing.T) {
	p := withPlugins(t, "media")
	ctx := context.Background()
	p.on(t, "media", domain.KindRows)
	p.calls.Give("media", offer("/play/1"))
	if versions, partial, err := p.plugins.Versions(ctx, television, "192.0.2.20", film); err != nil || partial || len(versions) != 0 {
		t.Fatalf("%v %v %v", versions, partial, err)
	}
	p.calls.Say("media", domain.About{Name: "Media", Kinds: []domain.Kind{domain.KindRows, domain.KindVersions}})
	p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if asked := p.kinds("media"); slices.Contains(asked, domain.KindVersions) {
		t.Fatal("asked what it was not turned on for")
	}
	offered, err := p.plugins.Offered(ctx, p.token)
	if err != nil || len(offered) != 1 || !offered[0].Again || offered[0].On == nil {
		t.Fatalf("the page that offers it: %+v %v", offered, err)
	}
	if err := p.plugins.TurnOn(ctx, p.token, "media"); err != nil {
		t.Fatal(err)
	}
	if versions, _, err := p.plugins.Versions(ctx, television, "192.0.2.20", film); err != nil || len(versions) != 1 {
		t.Fatalf("turned on again: %v %v", versions, err)
	}
}

func TestVersionsComeInTheOperatorsOrderAndSayWhoWasSilent(t *testing.T) {
	p := withPlugins(t, "second", "first")
	ctx := context.Background()
	if versions, partial, err := p.plugins.Versions(ctx, television, "192.0.2.20", film); err != nil || partial || len(versions) != 0 {
		t.Fatalf("with no plugin on: %v %v %v", versions, partial, err)
	}
	p.on(t, "first", domain.KindVersions)
	p.on(t, "second", domain.KindVersions)
	p.calls.Give("first", offer("/first/1"), offer("/first/2"))
	p.calls.Give("second", offer("/second/1"))
	versions, partial, err := p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if err != nil || partial || len(versions) != 3 || versions[0].Path != "/second/1" || versions[1].Path != "/first/1" {
		t.Fatalf("%+v %v %v", versions, partial, err)
	}
	p.calls.Fail("second", domain.ErrPluginSlow)
	versions, partial, err = p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if err != nil || !partial || len(versions) != 2 || versions[0].Path != "/first/1" {
		t.Fatalf("one silent: %+v %v %v", versions, partial, err)
	}
	states, _ := p.plugins.All(p.token)
	if states[0].Name != "second" || states[0].Failed == nil || !errors.Is(states[0].Failed.Why, domain.ErrPluginSlow) || states[1].Failed != nil {
		t.Fatalf("the page: %+v", states)
	}
	p.calls.Fail("first", domain.ErrPluginWrong)
	if _, _, err := p.plugins.Versions(ctx, television, "192.0.2.20", film); !errors.Is(err, domain.ErrUnavailable) {
		t.Fatalf("both silent: %v", err)
	}
	p.calls.Fail("second", nil)
	p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if states, _ := p.plugins.All(p.token); states[0].Failed != nil {
		t.Fatal("a plugin that answered again is still marked")
	}
}

// T8: a plugin is told the device's mark of its own, the address and the
// player, and that it may start a download: never the device's id.
func TestAPluginIsToldADevicesMarkOfItsOwn(t *testing.T) {
	p := withPlugins(t, "media", "lists")
	ctx := context.Background()
	p.on(t, "media", domain.KindVersions, domain.KindRows)
	p.on(t, "lists", domain.KindRows)
	p.plugins.Versions(ctx, television, "192.0.2.20", film)
	p.plugins.Rows(ctx, television, "192.0.2.20")
	p.plugins.Rows(ctx, laptop, "192.0.2.21")
	marks := map[string]string{}
	for _, call := range p.calls.Calls() {
		if call.Kind == "" {
			continue
		}
		asker := call.Asker
		if asker.Mark == "" || asker.Mark == television.ID || asker.Mark == laptop.ID || !asker.MayDownload {
			t.Fatalf("%+v", asker)
		}
		device := map[string]string{"192.0.2.20": "television", "192.0.2.21": "laptop"}[asker.Address]
		if want := map[string]string{"television": "tvos", "laptop": "macos"}[device]; asker.Player != want {
			t.Fatalf("the player: %+v", asker)
		}
		mark := call.Plugin + " " + device
		if marks[mark] != "" && marks[mark] != asker.Mark {
			t.Fatalf("%s is two marks", mark)
		}
		marks[mark] = asker.Mark
	}
	if marks["media television"] == marks["lists television"] || marks["media television"] == marks["media laptop"] || len(marks) != 4 {
		t.Fatalf("%v", marks)
	}
}

// A version's reference is the device's it was handed to, for a day, while
// its plugin is on.
func TestAReferenceIsTheDevicesItWasHandedToForADay(t *testing.T) {
	p := withPlugins(t, "media")
	ctx := context.Background()
	p.on(t, "media", domain.KindVersions, domain.KindSkip)
	p.calls.Give("media", offer("/play/1"))
	p.calls.GiveSkip("media", domain.Skip{Pending: []domain.PartKind{domain.Intro}})
	versions, _, _ := p.plugins.Versions(ctx, television, "192.0.2.20", film)
	play := versions[0].Play

	skip, err := p.plugins.Skip(ctx, television, "192.0.2.20", play)
	if err != nil || len(skip.Pending) != 1 {
		t.Fatalf("%+v %v", skip, err)
	}
	calls := p.calls.Calls()
	if last := calls[len(calls)-1]; last.Kind != domain.KindSkip || last.Path != "/play/1" || last.Asked != film {
		t.Fatalf("the plugin was asked %+v", last)
	}
	if _, err := p.plugins.Skip(ctx, laptop, "192.0.2.21", play); !errors.Is(err, domain.ErrNotAReference) {
		t.Fatalf("another device's: %v", err)
	}
	if err := p.plugins.Started(ctx, laptop, "192.0.2.21", play); !errors.Is(err, domain.ErrNotAReference) {
		t.Fatalf("another device's: %v", err)
	}
	if _, err := p.plugins.Skip(ctx, television, "192.0.2.20", append([]byte{}, play[:len(play)-1]...)); !errors.Is(err, domain.ErrNotAReference) {
		t.Fatalf("one cut short: %v", err)
	}
	p.clock.Advance(domain.ReferenceLife)
	if _, err := p.plugins.Skip(ctx, television, "192.0.2.20", play); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Fatalf("a day after: %v", err)
	}
	versions, _, _ = p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if err := p.plugins.TakeOut(p.token, "media"); err != nil {
		t.Fatal(err)
	}
	if _, err := p.plugins.Skip(ctx, television, "192.0.2.20", versions[0].Play); !errors.Is(err, domain.ErrReferenceEnded) {
		t.Fatalf("its plugin taken out: %v", err)
	}
}

func TestAPluginNotOnForAKindIsNotAskedIt(t *testing.T) {
	p := withPlugins(t, "media")
	ctx := context.Background()
	p.on(t, "media", domain.KindVersions)
	p.calls.Give("media", offer("/play/1"))
	versions, _, _ := p.plugins.Versions(ctx, television, "192.0.2.20", film)
	skip, err := p.plugins.Skip(ctx, television, "192.0.2.20", versions[0].Play)
	if err != nil || len(skip.Parts) != 0 || len(skip.Pending) != 0 {
		t.Fatalf("%+v %v", skip, err)
	}
	if err := p.plugins.Started(ctx, television, "192.0.2.20", versions[0].Play); err != nil {
		t.Fatal(err)
	}
	if rows, partial, err := p.plugins.Rows(ctx, television, "192.0.2.20"); err != nil || partial || len(rows) != 0 {
		t.Fatalf("rows: %v %v %v", rows, partial, err)
	}
	if asked := p.kinds("media"); !slices.Equal(asked, []domain.Kind{domain.KindVersions}) {
		t.Fatalf("asked %v", asked)
	}
}

// No plugin is told of a play it had no part in.
func TestStartedIsToldToItsPluginAlone(t *testing.T) {
	p := withPlugins(t, "media", "other")
	ctx := context.Background()
	p.on(t, "media", domain.KindVersions, domain.KindStarted)
	p.on(t, "other", domain.KindVersions, domain.KindStarted)
	p.calls.Give("media", offer("/media/1"))
	p.calls.Give("other", offer("/other/1"))
	versions, _, _ := p.plugins.Versions(ctx, television, "192.0.2.20", film)
	if err := p.plugins.Started(ctx, television, "192.0.2.20", versions[0].Play); err != nil {
		t.Fatal(err)
	}
	if slices.Contains(p.kinds("other"), domain.KindStarted) || !slices.Contains(p.kinds("media"), domain.KindStarted) {
		t.Fatalf("media %v, other %v", p.kinds("media"), p.kinds("other"))
	}
	p.calls.Fail("media", domain.ErrPluginSilent)
	if err := p.plugins.Started(ctx, television, "192.0.2.20", versions[0].Play); !errors.Is(err, domain.ErrUnavailable) {
		t.Fatalf("its plugin gone: %v", err)
	}
}

func TestRowsAreNamedByTheirPlugin(t *testing.T) {
	p := withPlugins(t, "media", "lists")
	ctx := context.Background()
	p.on(t, "media", domain.KindRows)
	p.on(t, "lists", domain.KindRows)
	p.calls.GiveRows("media", domain.Row{ID: "new", Name: "New"})
	p.calls.GiveRows("lists", domain.Row{ID: "new", Name: "New elsewhere"}, domain.Row{ID: "watched", Name: "Watched"})
	rows, partial, err := p.plugins.Rows(ctx, television, "192.0.2.20")
	var ids []string
	for _, row := range rows {
		ids = append(ids, row.ID)
	}
	if err != nil || partial || !slices.Equal(ids, []string{"media/new", "lists/new", "lists/watched"}) {
		t.Fatalf("%v %v %v", ids, partial, err)
	}
	p.calls.Fail("media", domain.ErrPluginWrong)
	p.calls.Fail("lists", domain.ErrPluginWrong)
	if _, _, err := p.plugins.Rows(ctx, television, "192.0.2.20"); !errors.Is(err, domain.ErrUnavailable) {
		t.Fatalf("both silent: %v", err)
	}
}

// A plugin that is on and no longer named is asked nothing, and is listed
// for the owner to take out.
func TestAPluginNoLongerNamedIsAskedNothing(t *testing.T) {
	p := withPlugins(t, "media")
	p.records.TurnOn(domain.PluginOn{Name: "retired", Kinds: []domain.Kind{domain.KindVersions, domain.KindRows}})
	p.plugins.Versions(context.Background(), television, "192.0.2.20", film)
	p.plugins.Rows(context.Background(), television, "192.0.2.20")
	if len(p.calls.Calls()) != 0 {
		t.Fatalf("asked %+v", p.calls.Calls())
	}
	states, err := p.plugins.All(p.token)
	if err != nil || len(states) != 2 || states[1].Name != "retired" || states[1].Named || states[1].On == nil {
		t.Fatalf("%+v %v", states, err)
	}
}
