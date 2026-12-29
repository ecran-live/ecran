package acts

import (
	"context"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Plugins are the acts on the service plugins: the owner's, which turn one
// on and take it out, and a device's questions, which are asked of them.
//
// Whoever runs the server names a plugin, its address and its key; nothing
// at the page points the server at an address. The owner turns a named one
// on, the password just given, and is told then that it cannot be confined.
// A plugin that is on is asked only the kinds it said it answers when it was
// turned on.
type Plugins struct {
	owner   *Owner
	named   []domain.NamedPlugin
	records domain.PluginRecords
	calls   domain.PluginCalls
	secrets domain.Secrets
	clock   domain.Clock
	// report is told what went wrong with a plugin: the server's own words,
	// never the plugin's.
	report func(format string, args ...any)
	// playing is the count of plays, which a plugin taken out has cut.
	playing *Playing
	// collection answers before any plugin, where folders are named.
	collection *Collection
	// guests hold a guest's device to what the guest sees.
	guests *Guests
	// files are the file plugins, whose rows are shown after the service
	// plugins': nil where the server takes none.
	files *Files

	mu     sync.Mutex
	failed map[string]Failed
}

// Failed is what went wrong the last time a plugin was asked, while it has
// not answered since.
type Failed struct {
	At  time.Time
	Why error
}

// NewPlugins puts the acts together over the plugins the operator named, in
// the order named, with the count of plays, the collection, which answers
// before them (nil for none), and the guests.
func NewPlugins(owner *Owner, named []domain.NamedPlugin, records domain.PluginRecords, calls domain.PluginCalls,
	secrets domain.Secrets, clock domain.Clock, report func(format string, args ...any), playing *Playing,
	collection *Collection, guests *Guests) *Plugins {
	return &Plugins{owner: owner, named: slices.Clone(named), records: records, calls: calls, secrets: secrets,
		clock: clock, report: report, playing: playing, collection: collection, guests: guests, failed: map[string]Failed{}}
}

// ShowFiles has a device shown the rows the file plugins last answered,
// after the collection's and the service plugins'.
func (p *Plugins) ShowFiles(files *Files) { p.files = files }

// PluginState is one plugin as the owner's page lists it.
type PluginState struct {
	Name    string
	Address string
	// Named: the operator names it now. One that is on and no longer named
	// is asked nothing, and is listed for the owner to take out.
	Named bool
	// On is what the owner turned on, or nil.
	On *domain.PluginOn
	// Failed is what went wrong the last time it was asked, or nil.
	Failed *Failed
}

// All are the plugins, the named first, in the operator's order.
func (p *Plugins) All(token string) ([]PluginState, error) {
	if err := p.owner.SignedIn(token); err != nil {
		return nil, err
	}
	on := p.records.PluginsOn()
	var states []PluginState
	for _, named := range p.named {
		state := PluginState{Name: named.Name, Address: named.Address, Named: true, Failed: p.lastFailed(named.Name)}
		if at := slices.IndexFunc(on, func(o domain.PluginOn) bool { return o.Name == named.Name }); at >= 0 {
			state.On = &on[at]
		}
		states = append(states, state)
	}
	for i := range on {
		if !slices.ContainsFunc(p.named, func(n domain.NamedPlugin) bool { return n.Name == on[i].Name }) {
			states = append(states, PluginState{Name: on[i].Name, On: &on[i]})
		}
	}
	return states, nil
}

// PluginOffer is a named plugin as the page that turns one on shows it: what
// it says it is, asked now.
type PluginOffer struct {
	Name    string
	Address string
	About   domain.About
	// Err is why it could not be asked, or nil.
	Err error
	// On is what the owner turned on, or nil.
	On *domain.PluginOn
	// Again: it is on, and says now that it answers what it is not asked.
	Again bool
}

// Offered are the named plugins, each asked what it is, for the owner to
// turn on. It widens the server, so the password must have been given a
// moment ago.
func (p *Plugins) Offered(ctx context.Context, token string) ([]PluginOffer, error) {
	if err := p.owner.JustAsked(token); err != nil {
		return nil, err
	}
	on := p.records.PluginsOn()
	offers := make([]PluginOffer, len(p.named))
	var wait sync.WaitGroup
	for i, named := range p.named {
		offers[i] = PluginOffer{Name: named.Name, Address: named.Address}
		if at := slices.IndexFunc(on, func(o domain.PluginOn) bool { return o.Name == named.Name }); at >= 0 {
			offers[i].On = &on[at]
		}
		wait.Go(func() {
			offers[i].About, offers[i].Err = p.calls.About(ctx, named)
			p.heard(named.Name, offers[i].Err)
			if offers[i].On != nil && offers[i].Err == nil {
				for _, kind := range offers[i].About.Kinds {
					offers[i].Again = offers[i].Again || !offers[i].On.Asks(kind)
				}
			}
		})
	}
	wait.Wait()
	return offers, nil
}

// TurnOn is the owner turning on a plugin the operator named: it is asked
// what it is, and from now on it is asked the kinds it says it answers, and
// no other. It widens the server, so the password must have been given a
// moment ago.
func (p *Plugins) TurnOn(ctx context.Context, token, name string) error {
	if err := p.owner.JustAsked(token); err != nil {
		return err
	}
	at := slices.IndexFunc(p.named, func(n domain.NamedPlugin) bool { return n.Name == name })
	if at < 0 {
		return domain.ErrNoSuchPlugin
	}
	// A guest is let see a plugin by its name. While a file plugin of this
	// name is kept, a guest let see the file would see this one in its
	// place, on nobody's word.
	if p.files.keeps(name) {
		return domain.ErrPluginNameKept
	}
	about, err := p.calls.About(ctx, p.named[at])
	p.heard(name, err)
	if err != nil {
		return err
	}
	if len(about.Kinds) == 0 {
		return domain.ErrPluginAnswersNothing
	}
	if err := p.secrets.Ready(); err != nil {
		return err
	}
	return p.records.TurnOn(domain.PluginOn{Name: name, Kinds: about.Kinds, Since: p.clock.Now()})
}

// TakeOut is the owner taking a plugin out: it is asked nothing from now on,
// the versions it gave end, and their plays are cut at once. It narrows the
// server, so a sign-in is enough.
func (p *Plugins) TakeOut(token, name string) error {
	if err := p.owner.SignedIn(token); err != nil {
		return err
	}
	if err := p.records.TurnOff(name); err != nil {
		return err
	}
	p.playing.EndPlugin(name)
	return nil
}

// heard notes how a plugin answered: what went wrong, or that it answered.
func (p *Plugins) heard(name string, err error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if err == nil {
		delete(p.failed, name)
		return
	}
	p.failed[name] = Failed{At: p.clock.Now(), Why: err}
	p.report("the plugin %s: %v", name, err)
}

func (p *Plugins) lastFailed(name string) *Failed {
	p.mu.Lock()
	defer p.mu.Unlock()
	if failed, has := p.failed[name]; has {
		return &failed
	}
	return nil
}
