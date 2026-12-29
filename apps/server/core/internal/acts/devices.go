package acts

import (
	"cmp"
	"slices"
	"strings"

	"ecran.live/server/internal/domain"
)

// Devices are the acts on the devices that were paired.
type Devices struct {
	owner   *Owner
	records domain.DeviceRecords
	guests  *Guests
	clock   domain.Clock
	playing *Playing
}

// NewDevices puts the acts together, with the guests some devices are of and
// the count of plays that a device taken back has cut.
func NewDevices(owner *Owner, records domain.DeviceRecords, guests *Guests, clock domain.Clock, playing *Playing) *Devices {
	return &Devices{owner: owner, records: records, guests: guests, clock: clock, playing: playing}
}

// All are the devices, the first paired first, for the owner.
func (d *Devices) All(token string) ([]domain.Device, error) {
	if err := d.owner.SignedIn(token); err != nil {
		return nil, err
	}
	return d.records.Devices(), nil
}

// NowPlaying is one play of a device at this moment: the device, and the
// plugin its bytes come from, which for the server's own folders is the
// collection's name.
type NowPlaying struct {
	Device domain.Device
	From   string
}

// Playing are the plays that flow now, for the owner: which device, and
// from where, never what. It is what is so at the moment it is asked, read
// from the count of plays, and nothing of it is kept. By the device's name.
func (d *Devices) Playing(token string) ([]NowPlaying, error) {
	if err := d.owner.SignedIn(token); err != nil {
		return nil, err
	}
	devices := map[string]domain.Device{}
	for _, device := range d.records.Devices() {
		devices[device.ID] = device
	}
	var playing []NowPlaying
	for _, flow := range d.playing.Flows() {
		// A device that was taken back has no play: its plays were cut.
		if device, paired := devices[flow.Device]; paired {
			playing = append(playing, NowPlaying{Device: device, From: flow.Plugin})
		}
	}
	slices.SortFunc(playing, func(a, b NowPlaying) int {
		return cmp.Or(strings.Compare(a.Device.Name, b.Device.Name), strings.Compare(a.Device.ID, b.Device.ID), strings.Compare(a.From, b.From))
	})
	return playing, nil
}

// TakeBack ends a device: its record goes, its credential is no device's
// from the next request on, and its plays are cut at once.
func (d *Devices) TakeBack(token, id string) error {
	if err := d.owner.SignedIn(token); err != nil {
		return err
	}
	if err := d.records.RemoveDevice(id); err != nil {
		return err
	}
	d.playing.EndDevice(id)
	return nil
}

// Who is the device a credential stands for. The record is read at every
// use, so a device that was taken back is refused at once. The day is noted
// when it is not the day already noted. A guest's whose last day has ended is
// told so, and nothing else.
func (d *Devices) Who(credential string) (domain.Device, error) {
	id, secret, ok := domain.ReadCredential(credential)
	if !ok {
		return domain.Device{}, domain.ErrNotPaired
	}
	device, has := d.records.Device(id)
	// The secret is compared even where no device has the id, so that the
	// time taken says nothing of which ids there are.
	if holds := device.Holds(secret); !has || !holds {
		return domain.Device{}, domain.ErrNotPaired
	}
	if _, err := d.guests.held(device); err != nil {
		return domain.Device{}, err
	}
	if today := domain.Day(d.clock.Now()); device.Used != today {
		if err := d.records.DeviceUsed(id, today); err != nil {
			return domain.Device{}, err
		}
		device.Used = today
	}
	return device, nil
}
