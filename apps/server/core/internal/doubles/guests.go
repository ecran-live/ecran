package doubles

import (
	"crypto/sha256"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
)

// Guests are the guests.
func (r *Records) Guests() []domain.Guest {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.guests)
}

func (r *Records) guestAt(id string) int {
	return slices.IndexFunc(r.guests, func(g domain.Guest) bool { return g.ID == id })
}

// Guest is the one with an id.
func (r *Records) Guest(id string) (domain.Guest, bool) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if at := r.guestAt(id); at >= 0 {
		return r.guests[at], true
	}
	return domain.Guest{}, false
}

// AddGuest keeps one more.
func (r *Records) AddGuest(guest domain.Guest) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if len(r.guests) >= domain.MaxGuests {
		return domain.ErrTooManyGuests
	}
	r.guests = append(r.guests, guest)
	return nil
}

// ChangeGuest keeps what change makes of one.
func (r *Records) ChangeGuest(id string, change func(*domain.Guest)) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := r.guestAt(id)
	if at < 0 {
		return domain.ErrNoSuchGuest
	}
	guest := r.guests[at]
	change(&guest)
	r.guests[at] = guest
	return nil
}

// RemoveGuest takes one out with their devices and their profiles.
func (r *Records) RemoveGuest(id string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := r.guestAt(id)
	if at < 0 {
		return domain.ErrNoSuchGuest
	}
	r.guests = slices.Delete(r.guests, at, at+1)
	r.devices = slices.DeleteFunc(r.devices, func(d domain.Device) bool { return d.Guest == id })
	r.profiles = slices.DeleteFunc(r.profiles, func(p domain.Profile) bool { return p.Guest == id })
	return nil
}

// AddInvited keeps a device of the guest whose link has this secret.
func (r *Records) AddInvited(device domain.Device, secret [sha256.Size]byte, now time.Time) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.guests, func(g domain.Guest) bool { return g.InvitedBy(secret, now) })
	if at < 0 {
		return domain.ErrInvitationOver
	}
	device.Guest = r.guests[at].ID
	if err := r.addDevice(device); err != nil {
		return err
	}
	r.guests[at].Invitation = nil
	return nil
}
