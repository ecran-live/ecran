package doubles

import (
	"context"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// PluginsOn are the plugins turned on, kept in memory.
func (r *Records) PluginsOn() []domain.PluginOn {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.plugins)
}

// TurnOn keeps one, or what it is asked.
func (r *Records) TurnOn(on domain.PluginOn) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if at := slices.IndexFunc(r.plugins, func(p domain.PluginOn) bool { return p.Name == on.Name }); at >= 0 {
		r.plugins[at] = on
		return nil
	}
	r.plugins = append(r.plugins, on)
	return nil
}

// TurnOff takes one out.
func (r *Records) TurnOff(name string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.plugins, func(p domain.PluginOn) bool { return p.Name == name })
	if at < 0 {
		return domain.ErrNoSuchPlugin
	}
	r.plugins = slices.Delete(r.plugins, at, at+1)
	for i := range r.guests {
		r.guests[i].Plugins = slices.DeleteFunc(slices.Clone(r.guests[i].Plugins), func(p string) bool { return p == name })
	}
	return nil
}

// Secret is the server's secret.
func (r *Records) Secret() ([]byte, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.secret, r.secret != nil
}

// KeepSecret keeps the first one.
func (r *Records) KeepSecret(secret []byte, _ time.Time) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.secret != nil {
		return domain.ErrSecretExists
	}
	r.secret = slices.Clone(secret)
	return nil
}

// Call is one question a plugin was asked, as the stand-in for the calls
// heard it.
type Call struct {
	Plugin string
	Kind   domain.Kind
	Asker  domain.Asker
	Asked  domain.Asked
	Path   string
}

// PluginCalls stands in for the plugins, by their names: what each says it
// is, what each answers, and what goes wrong with each.
type PluginCalls struct {
	mu      sync.Mutex
	about   map[string]domain.About
	offers  map[string][]domain.Offer
	skips   map[string]domain.Skip
	rows    map[string][]domain.Row
	failing map[string]error
	calls   []Call
}

// NewPluginCalls is plugins that answer nothing yet.
func NewPluginCalls() *PluginCalls {
	return &PluginCalls{about: map[string]domain.About{}, offers: map[string][]domain.Offer{}, skips: map[string]domain.Skip{},
		rows: map[string][]domain.Row{}, failing: map[string]error{}}
}

// Say is what a plugin says it is.
func (p *PluginCalls) Say(name string, about domain.About) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.about[name] = about
}

// Give is what a plugin answers to versions; GiveSkip, to skip; GiveRows, to
// rows.
func (p *PluginCalls) Give(name string, offers ...domain.Offer) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.offers[name] = offers
}

func (p *PluginCalls) GiveSkip(name string, skip domain.Skip) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.skips[name] = skip
}

func (p *PluginCalls) GiveRows(name string, rows ...domain.Row) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.rows[name] = rows
}

// Fail makes a plugin fail with err from now on; nil makes it answer again.
func (p *PluginCalls) Fail(name string, err error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.failing[name] = err
}

// Calls are the questions asked, the first first.
func (p *PluginCalls) Calls() []Call {
	p.mu.Lock()
	defer p.mu.Unlock()
	return slices.Clone(p.calls)
}

func (p *PluginCalls) heard(call Call) error {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.calls = append(p.calls, call)
	return p.failing[call.Plugin]
}

func (p *PluginCalls) About(_ context.Context, plugin domain.NamedPlugin) (domain.About, error) {
	if err := p.heard(Call{Plugin: plugin.Name}); err != nil {
		return domain.About{}, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.about[plugin.Name], nil
}

func (p *PluginCalls) Versions(_ context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked) ([]domain.Offer, error) {
	if err := p.heard(Call{Plugin: plugin.Name, Kind: domain.KindVersions, Asker: asker, Asked: asked}); err != nil {
		return nil, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	return slices.Clone(p.offers[plugin.Name]), nil
}

func (p *PluginCalls) Skip(_ context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked, path string) (domain.Skip, error) {
	if err := p.heard(Call{Plugin: plugin.Name, Kind: domain.KindSkip, Asker: asker, Asked: asked, Path: path}); err != nil {
		return domain.Skip{}, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.skips[plugin.Name], nil
}

func (p *PluginCalls) Started(_ context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked, path string) error {
	return p.heard(Call{Plugin: plugin.Name, Kind: domain.KindStarted, Asker: asker, Asked: asked, Path: path})
}

func (p *PluginCalls) Rows(_ context.Context, plugin domain.NamedPlugin, asker domain.Asker) ([]domain.Row, error) {
	if err := p.heard(Call{Plugin: plugin.Name, Kind: domain.KindRows, Asker: asker}); err != nil {
		return nil, err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	return slices.Clone(p.rows[plugin.Name]), nil
}

// NoPlays are plugins asked for a play that play nothing: for a test of
// what is played without them.
type NoPlays struct{}

// Play answers that no plugin answered.
func (NoPlays) Play(context.Context, domain.NamedPlugin, domain.Asker, string, string, string) (domain.PlayAnswer, error) {
	return domain.PlayAnswer{}, domain.ErrUnavailable
}
