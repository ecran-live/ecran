package acts

import (
	"context"
	"errors"
	"slices"
	"sync"

	"ecran.live/server/internal/domain"
)

// A device's questions, asked of the plugins that are on for their kind. A
// plugin is told the question, the device's mark for it, the address the
// request came from and the device's player, and nothing else.

// Placed is a version as a device is told it: what its plugin said, and the
// reference the server sealed for it.
type Placed struct {
	domain.Offer
	Play []byte
}

// asking are the named plugins that are on for a kind, in the operator's
// order; of a guest's question, those the guest is answered from.
func (p *Plugins) asking(kind domain.Kind, guest *domain.Guest) []domain.NamedPlugin {
	on := p.records.PluginsOn()
	var asked []domain.NamedPlugin
	for _, named := range p.named {
		if sees(guest, named.Name) && slices.ContainsFunc(on, func(o domain.PluginOn) bool { return o.Name == named.Name && o.Asks(kind) }) {
			asked = append(asked, named)
		}
	}
	return asked
}

// asker is what a plugin is told of a device. A guest's question starts no
// download; that it is a guest's is not told.
func (p *Plugins) asker(plugin string, device domain.Device, address string) (domain.Asker, error) {
	mark, err := p.secrets.Mark(plugin, device.ID)
	if err != nil {
		return domain.Asker{}, err
	}
	return domain.Asker{Mark: mark, Address: address, Player: device.Platform, MayDownload: device.Guest == ""}, nil
}

// Versions are the collection's files of what a device asked for, then what
// every plugin that is on for versions says there is to play, asked all at
// once; each version's reference sealed for this device. partial: a plugin
// did not answer. Where none did and the collection holds nothing of it,
// ErrUnavailable. Nothing of the answers is kept.
func (p *Plugins) Versions(ctx context.Context, device domain.Device, address string, asked domain.Asked) ([]Placed, bool, error) {
	guest, err := p.guests.held(device)
	if err != nil {
		return nil, false, err
	}
	answered, err := p.guests.ask(guest, domain.KindVersions)
	if err != nil {
		return nil, false, err
	}
	defer answered()
	ends := p.clock.Now().Add(domain.ReferenceLife)
	var placed []Placed
	var offers []domain.Offer
	if sees(guest, domain.CollectionName) {
		offers = p.collection.Offers(asked)
	}
	for _, offer := range offers {
		sealed, err := p.secrets.Seal(domain.Reference{Plugin: domain.CollectionName, Path: offer.Path, Asked: asked, Device: device.ID, Ends: ends})
		if err != nil {
			return nil, false, err
		}
		placed = append(placed, Placed{Offer: offer, Play: sealed})
	}
	plugins := p.asking(domain.KindVersions, guest)
	answers := make([][]domain.Offer, len(plugins))
	failures := make([]error, len(plugins))
	var wait sync.WaitGroup
	for i, plugin := range plugins {
		wait.Go(func() {
			asker, err := p.asker(plugin.Name, device, address)
			if err == nil {
				answers[i], err = p.calls.Versions(ctx, plugin, asker, asked)
			}
			failures[i] = err
		})
	}
	wait.Wait()
	heard := 0
	for i, plugin := range plugins {
		p.heard(plugin.Name, failures[i])
		if failures[i] != nil {
			continue
		}
		heard++
		for _, offer := range answers[i] {
			sealed, err := p.secrets.Seal(domain.Reference{Plugin: plugin.Name, Path: offer.Path, Asked: asked, Device: device.ID, Ends: ends})
			if err != nil {
				return nil, false, err
			}
			placed = append(placed, Placed{Offer: offer, Play: sealed})
		}
	}
	if len(plugins) > 0 && heard == 0 && len(placed) == 0 {
		return nil, false, domain.ErrUnavailable
	}
	return placed, heard < len(plugins), nil
}

// reference opens a version's reference that a device handed back: one this
// server sealed for this very device, still within its day, of a plugin that
// is named and on, and, for a guest's device, that the guest still sees.
func (p *Plugins) reference(device domain.Device, sealed []byte) (domain.Reference, domain.NamedPlugin, domain.PluginOn, error) {
	ref, err := p.secrets.Open(sealed)
	if err != nil {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrNotAReference
	}
	if ref.Device != device.ID {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrNotAReference
	}
	if !p.clock.Now().Before(ref.Ends) {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrReferenceEnded
	}
	guest, err := p.guests.held(device)
	if err != nil {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, err
	}
	if !sees(guest, ref.Plugin) {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrReferenceEnded
	}
	// The collection's: it is on while folders are named, and is asked no
	// kind but versions, rows and play.
	if ref.Plugin == domain.CollectionName {
		if !p.collection.Named() {
			return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrReferenceEnded
		}
		return ref, domain.NamedPlugin{Name: domain.CollectionName}, domain.PluginOn{Name: domain.CollectionName}, nil
	}
	at := slices.IndexFunc(p.named, func(n domain.NamedPlugin) bool { return n.Name == ref.Plugin })
	on := p.records.PluginsOn()
	which := slices.IndexFunc(on, func(o domain.PluginOn) bool { return o.Name == ref.Plugin })
	if at < 0 || which < 0 {
		return domain.Reference{}, domain.NamedPlugin{}, domain.PluginOn{}, domain.ErrReferenceEnded
	}
	return ref, p.named[at], on[which], nil
}

// counted counts a question of a device's, where it is a guest's.
func (p *Plugins) counted(device domain.Device, kind domain.Kind) (func(), error) {
	guest, err := p.guests.held(device)
	if err != nil {
		return nil, err
	}
	return p.guests.ask(guest, kind)
}

// Skip asks the plugin a version is of where its file's parts are. A plugin
// that is not on for skip knows nothing of them.
func (p *Plugins) Skip(ctx context.Context, device domain.Device, address string, sealed []byte) (domain.Skip, error) {
	ref, plugin, on, err := p.reference(device, sealed)
	if err != nil {
		return domain.Skip{}, err
	}
	if !on.Asks(domain.KindSkip) {
		return domain.Skip{}, nil
	}
	answered, err := p.counted(device, domain.KindSkip)
	if err != nil {
		return domain.Skip{}, err
	}
	defer answered()
	asker, err := p.asker(plugin.Name, device, address)
	if err != nil {
		return domain.Skip{}, err
	}
	skip, err := p.calls.Skip(ctx, plugin, asker, ref.Asked, ref.Path)
	p.heard(plugin.Name, err)
	if err != nil {
		return domain.Skip{}, errors.Join(domain.ErrUnavailable, err)
	}
	return skip, nil
}

// Started tells the plugin a version is of that it began to play, and no
// other plugin: none is told of a play it had no part in. Nothing of it is
// kept.
func (p *Plugins) Started(ctx context.Context, device domain.Device, address string, sealed []byte) error {
	ref, plugin, on, err := p.reference(device, sealed)
	if err != nil {
		return err
	}
	if !on.Asks(domain.KindStarted) {
		return nil
	}
	answered, err := p.counted(device, domain.KindStarted)
	if err != nil {
		return err
	}
	defer answered()
	asker, err := p.asker(plugin.Name, device, address)
	if err != nil {
		return err
	}
	err = p.calls.Started(ctx, plugin, asker, ref.Asked, ref.Path)
	p.heard(plugin.Name, err)
	if err != nil {
		return errors.Join(domain.ErrUnavailable, err)
	}
	return nil
}

// Rows are the collection's row, then every plugin's that is on for rows,
// asked all at once, then the rows the file plugins last answered: no file
// is asked for a device's question. A row's id is told after its plugin's
// name (or the collection's), so two plugins' rows never share one.
func (p *Plugins) Rows(ctx context.Context, device domain.Device, address string) ([]domain.Row, bool, error) {
	guest, err := p.guests.held(device)
	if err != nil {
		return nil, false, err
	}
	answered, err := p.guests.ask(guest, domain.KindRows)
	if err != nil {
		return nil, false, err
	}
	defer answered()
	var rows []domain.Row
	if row, ok := p.collection.Row(); ok && sees(guest, domain.CollectionName) {
		row.ID = domain.CollectionName + "/" + row.ID
		rows = append(rows, row)
	}
	plugins := p.asking(domain.KindRows, guest)
	answers := make([][]domain.Row, len(plugins))
	failures := make([]error, len(plugins))
	var wait sync.WaitGroup
	for i, plugin := range plugins {
		wait.Go(func() {
			asker, err := p.asker(plugin.Name, device, address)
			if err == nil {
				answers[i], err = p.calls.Rows(ctx, plugin, asker)
			}
			failures[i] = err
		})
	}
	wait.Wait()
	heard := 0
	for i, plugin := range plugins {
		p.heard(plugin.Name, failures[i])
		if failures[i] != nil {
			continue
		}
		heard++
		for _, row := range answers[i] {
			row.ID = plugin.Name + "/" + row.ID
			rows = append(rows, row)
		}
	}
	rows = append(rows, p.files.Rows(guest)...)
	if len(plugins) > 0 && heard == 0 && len(rows) == 0 {
		return nil, false, domain.ErrUnavailable
	}
	return rows, heard < len(plugins), nil
}
