package acts

import (
	"context"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Playing is the count of plays, in memory: nothing of a play is kept.
//
// A play is one version of one device with bytes flowing: its reference
// with a connection open, or one that closed within PlayHold, since a
// player asks for one range after another. A device of the owner's has at
// most PlaysAtOnce, and a guest over all of their devices; a play has at
// most PlayConnectionsMost connections. A play with nothing flowing gives
// its place to the next, so that an app that tries another version, or
// fetches the next episode, gets in.
//
// A device or a guest taken back, or a plugin taken out, has its plays cut
// at once: every connection of theirs ends.
type Playing struct {
	clock domain.Clock

	mu    sync.Mutex
	plays map[string]*play
	// quiet is the moment a connection of a play last closed, or where none
	// did, the moment the count was made, which is the server's start:
	// since when nothing has played, while nothing does.
	quiet time.Time
}

// play is one version of one device, while it is counted.
type play struct {
	device, guest, plugin string
	open                  int
	closed                time.Time
	ctx                   context.Context
	cut                   context.CancelCauseFunc
}

// NewPlaying is the count, empty.
func NewPlaying(clock domain.Clock) *Playing {
	return &Playing{clock: clock, plays: map[string]*play{}, quiet: clock.Now()}
}

// flowing says whether a play is still playing at a moment.
func (p *play) flowing(now time.Time) bool {
	return p.open > 0 || now.Sub(p.closed) < domain.PlayHold
}

// sameCount says whether a play counts among a device's own: a guest's plays
// are counted together, whichever of their devices each is on.
func (p *play) sameCount(device domain.Device) bool {
	if device.Guest != "" {
		return p.guest == device.Guest
	}
	return p.device == device.ID
}

// Begin counts one connection of a play: its reference (by which it is
// told from the others), its device and its plugin. The context it gives
// ends when the play is cut, with ErrPlayCut; the func is called once the
// connection has ended. ErrBusy: the device, or the guest whose it is, has
// PlaysAtOnce other plays
// flowing, or this one has PlayConnectionsMost connections.
func (g *Playing) Begin(reference string, device domain.Device, plugin string) (context.Context, func(), error) {
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	flowing := 0
	for key, other := range g.plays {
		switch {
		case !other.flowing(now):
			other.cut(nil)
			delete(g.plays, key)
		case key != reference && other.sameCount(device):
			flowing++
		}
	}
	this, has := g.plays[reference]
	if !has {
		if flowing >= domain.PlaysAtOnce {
			return nil, nil, domain.ErrBusy
		}
		ctx, cut := context.WithCancelCause(context.Background())
		this = &play{device: device.ID, guest: device.Guest, plugin: plugin, ctx: ctx, cut: cut}
		g.plays[reference] = this
	}
	if this.open >= domain.PlayConnectionsMost {
		return nil, nil, domain.ErrBusy
	}
	this.open++
	var once sync.Once
	return this.ctx, func() {
		once.Do(func() {
			g.mu.Lock()
			defer g.mu.Unlock()
			this.open--
			this.closed = g.clock.Now()
			if this.closed.After(g.quiet) {
				g.quiet = this.closed
			}
		})
	}, nil
}

// EndDevice cuts every play of a device.
func (g *Playing) EndDevice(device string) {
	g.end(func(p *play) bool { return p.device == device })
}

// EndGuest cuts the plays of a guest, on every device of theirs, that are of
// one of the plugins which says.
func (g *Playing) EndGuest(guest string, which func(plugin string) bool) {
	g.end(func(p *play) bool { return p.guest == guest && which(p.plugin) })
}

// EndPlugin cuts every play of a plugin.
func (g *Playing) EndPlugin(plugin string) {
	g.end(func(p *play) bool { return p.plugin == plugin })
}

func (g *Playing) end(whose func(*play) bool) {
	g.mu.Lock()
	defer g.mu.Unlock()
	for key, p := range g.plays {
		if whose(p) {
			p.cut(domain.ErrPlayCut)
			delete(g.plays, key)
		}
	}
}

// Quiet is how the server stands with its plays now: whether one flows, and
// since when none has. A film that is paused flows for as long as its
// connection stays open, which is PlayStall after its last byte: the count
// knows bytes and no pause. It is in memory as the count is, and is of no
// device: nothing of it is kept, and a server that starts knows of no play
// before its start.
func (g *Playing) Quiet() domain.Quiet {
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	for _, p := range g.plays {
		if p.flowing(now) {
			return domain.Quiet{Plays: true}
		}
	}
	return domain.Quiet{Since: g.quiet}
}

// Flow is one play that flows: the device it is on and the plugin its bytes
// come from. What it plays is not here: the count knows a play by its
// reference alone.
type Flow struct {
	Device, Plugin string
}

// Flows are the plays that flow now.
func (g *Playing) Flows() []Flow {
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	var flows []Flow
	for _, p := range g.plays {
		if p.flowing(now) {
			flows = append(flows, Flow{Device: p.device, Plugin: p.plugin})
		}
	}
	return flows
}

// Flowing is how many plays a device has flowing now.
func (g *Playing) Flowing(device string) int {
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	n := 0
	for _, p := range g.plays {
		if p.device == device && p.flowing(now) {
			n++
		}
	}
	return n
}
