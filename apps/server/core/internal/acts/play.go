package acts

import (
	"context"
	"errors"
	"io"

	"ecran.live/server/internal/domain"
)

// Plays are the act a play is: a version's bytes, asked of the plugin it is
// of for whoever hands back its reference in a play's address.
//
// No credential is read. The reference is the server's own, sealed for one
// device, and it is looked up at every request: its device still paired,
// its day not over, its plugin named and on, and where the device is a
// guest's, the guest let in still and shown that plugin. A play is counted
// while its bytes flow, two a device or a guest, and cut at once when its
// device or guest is taken back or its plugin taken out. Nothing of it is
// kept.
type Plays struct {
	plugins *Plugins
	devices domain.DeviceRecords
	calls   domain.PlayCalls
	playing *Playing
}

// NewPlays puts the act together.
func NewPlays(plugins *Plugins, devices domain.DeviceRecords, calls domain.PlayCalls, playing *Playing) *Plays {
	return &Plays{plugins: plugins, devices: devices, calls: calls, playing: playing}
}

// Played is a play's answer, as the device is sent it.
type Played struct {
	domain.PlayAnswer
	// Done is called once the device's connection is done with it: the
	// plugin's side is ended, and the play no longer counts it.
	Done func()
}

// Play asks a version's plugin for its bytes: the whole, or the one range a
// device asks for. ctx is the device's request: when the device leaves, the
// plugin's side ends.
func (p *Plays) Play(ctx context.Context, sealed []byte, address, method, byteRange string) (Played, error) {
	asked, ok := domain.ReadRange(byteRange)
	if !ok {
		return Played{}, domain.ErrNotARange
	}
	device, ref, plugin, err := p.named(sealed)
	if err != nil {
		return Played{}, err
	}
	cutWith, finish, err := p.playing.Begin(string(sealed), device, plugin.Name)
	if err != nil {
		return Played{}, err
	}
	// Looked up again now that it is counted: what was taken back between
	// the two was cut before there was this play to cut.
	if _, _, _, err := p.named(sealed); err != nil {
		finish()
		return Played{}, err
	}
	var played Played
	if plugin.Name == domain.CollectionName {
		played, err = p.file(ctx, cutWith, finish, ref, method, asked)
	} else {
		played, err = p.bytes(ctx, cutWith, finish, device, ref, plugin, address, method, asked)
	}
	if err == nil && played.Body != nil && device.Guest != "" {
		played.Body = &guestBody{ReadCloser: played.Body, guests: p.plugins.guests, device: device}
	}
	return played, err
}

// named is what a reference names now: its device, looked up at every play,
// the version and its plugin. A device taken back is no device: the
// reference is then no device's, and refused.
func (p *Plays) named(sealed []byte) (domain.Device, domain.Reference, domain.NamedPlugin, error) {
	opened, err := p.plugins.secrets.Open(sealed)
	if err != nil {
		return domain.Device{}, domain.Reference{}, domain.NamedPlugin{}, domain.ErrNotAReference
	}
	device, _ := p.devices.Device(opened.Device)
	ref, plugin, _, err := p.plugins.reference(device, sealed)
	return device, ref, plugin, err
}

// bytes is a play of a plugin's version.
func (p *Plays) bytes(ctx, cutWith context.Context, finish func(), device domain.Device, ref domain.Reference,
	plugin domain.NamedPlugin, address, method, asked string) (Played, error) {
	asker, err := p.plugins.asker(plugin.Name, device, address)
	if err != nil {
		finish()
		return Played{}, err
	}
	// The plugin's side ends when the device leaves, and when the play is
	// cut, with the reason.
	playCtx, stop := context.WithCancelCause(ctx)
	unhook := context.AfterFunc(cutWith, func() { stop(context.Cause(cutWith)) })
	done := func() {
		unhook()
		stop(nil)
		finish()
	}

	answer, err := p.calls.Play(playCtx, plugin, asker, method, ref.Path, asked)
	if err != nil {
		done()
		switch {
		case errors.Is(err, domain.ErrPlayCut), errors.Is(err, context.Canceled):
		case errors.Is(err, domain.ErrNotYet), errors.Is(err, domain.ErrVersionGone), errors.Is(err, domain.ErrPlayRefused):
			// The plugin answered: what it said is its own to say.
			p.plugins.heard(plugin.Name, nil)
		default:
			p.plugins.heard(plugin.Name, err)
			err = errors.Join(domain.ErrUnavailable, err)
		}
		return Played{}, err
	}
	p.plugins.heard(plugin.Name, nil)
	if answer.Body != nil {
		answer.Body = &heardBody{ReadCloser: answer.Body, plugins: p.plugins, plugin: plugin.Name}
	}
	return Played{PlayAnswer: answer, Done: func() {
		if answer.Body != nil {
			answer.Body.Close()
		}
		done()
	}}, nil
}

// file is a play of a file of the collection: counted as any play, and cut
// with them.
func (p *Plays) file(ctx, cutWith context.Context, finish func(), ref domain.Reference, method, asked string) (Played, error) {
	// The play hangs from its cut, which then holds at the file's very next
	// read: a file is read faster than word of a cut comes by another way.
	// The device's leaving is told it.
	playCtx, stop := context.WithCancelCause(cutWith)
	unhook := context.AfterFunc(ctx, func() { stop(context.Cause(ctx)) })
	done := func() {
		unhook()
		stop(nil)
		finish()
	}
	answer, err := p.plugins.collection.Play(playCtx, ref.Path, method, asked)
	if err != nil {
		done()
		if errors.Is(err, domain.ErrNotAFilm) {
			p.plugins.report("the collection: %v", err)
			err = errors.Join(domain.ErrUnavailable, err)
		}
		return Played{}, err
	}
	return Played{PlayAnswer: answer, Done: func() {
		if answer.Body != nil {
			answer.Body.Close()
		}
		done()
	}}, nil
}

// guestBody is a play of a guest's: it ends with their last day, though its
// bytes flow.
type guestBody struct {
	io.ReadCloser
	guests *Guests
	device domain.Device
}

func (b *guestBody) Read(p []byte) (int, error) {
	if _, err := b.guests.held(b.device); err != nil {
		return 0, domain.ErrPlayCut
	}
	return b.ReadCloser.Read(p)
}

// heardBody notes what went wrong with a play's bytes on the plugin's side:
// a plugin that ended short of its length, stopped, or was cut. A device
// that left, and a play that was cut, are nobody's failure.
type heardBody struct {
	io.ReadCloser
	plugins *Plugins
	plugin  string
}

func (b *heardBody) Read(p []byte) (int, error) {
	n, err := b.ReadCloser.Read(p)
	if err != nil && !errors.Is(err, io.EOF) && !errors.Is(err, domain.ErrPlayCut) && !errors.Is(err, context.Canceled) {
		b.plugins.heard(b.plugin, err)
	}
	return n, err
}
