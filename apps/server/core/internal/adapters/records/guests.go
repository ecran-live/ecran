package records

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
)

// guestRecord is a guest as the file has them.
type guestRecord struct {
	ID         string    `json:"id"`
	Name       string    `json:"name"`
	Collection bool      `json:"collection,omitzero"`
	Plugins    []string  `json:"plugins,omitzero"`
	Since      time.Time `json:"since"`
	Until      time.Time `json:"until"`
	// Invitation is the link nobody used yet.
	Invitation *invitationRecord `json:"invitation,omitzero"`
}

type invitationRecord struct {
	// Secret is the SHA-256 of the link's secret, in hex.
	Secret string    `json:"secret"`
	Since  time.Time `json:"since"`
}

func (g guestRecord) guest() (domain.Guest, error) {
	guest := domain.Guest{ID: g.ID, Name: g.Name, Collection: g.Collection, Plugins: slices.Clone(g.Plugins), Since: g.Since, Until: g.Until}
	if g.ID == "" || g.Name == "" || g.Until.IsZero() {
		return guest, errors.New("a guest without an id, a name or a last day")
	}
	if g.Invitation != nil {
		secret, err := hex.DecodeString(g.Invitation.Secret)
		if err != nil || len(secret) != sha256.Size {
			return guest, errors.New("an invitation without its secret's hash")
		}
		guest.Invitation = &domain.Invitation{Secret: [sha256.Size]byte(secret), Since: g.Invitation.Since}
	}
	return guest, nil
}

func guestRecordOf(g domain.Guest) guestRecord {
	record := guestRecord{ID: g.ID, Name: g.Name, Collection: g.Collection, Plugins: slices.Clone(g.Plugins), Since: g.Since.UTC(), Until: g.Until.UTC()}
	if g.Invitation != nil {
		record.Invitation = &invitationRecord{Secret: hex.EncodeToString(g.Invitation.Secret[:]), Since: g.Invitation.Since.UTC()}
	}
	return record
}

// readGuests holds the guests of a file that is read to their bounds, and
// every device to a guest that is there: one of a guest that is gone would
// otherwise be taken for the owner's.
func (doc document) readGuests() error {
	if len(doc.Guests) > domain.MaxGuests {
		return errors.New("it has too many guests")
	}
	guests := map[string]bool{}
	for _, record := range doc.Guests {
		if _, err := record.guest(); err != nil {
			return err
		}
		if guests[record.ID] {
			return errors.New("two guests with one id")
		}
		guests[record.ID] = true
	}
	for _, device := range doc.Devices {
		if device.Guest != "" && !guests[device.Guest] {
			return errors.New("a device of a guest there is none of")
		}
	}
	return nil
}

// Guests are the guests, the first let in first.
func (f *File) Guests() []domain.Guest {
	f.mu.Lock()
	defer f.mu.Unlock()
	guests := make([]domain.Guest, 0, len(f.doc.Guests))
	for _, record := range f.doc.Guests {
		guest, _ := record.guest()
		guests = append(guests, guest)
	}
	return guests
}

// Guest is the one with an id, and whether there is one.
func (f *File) Guest(id string) (domain.Guest, bool) {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.guestAt(id)
	if at < 0 {
		return domain.Guest{}, false
	}
	guest, _ := f.doc.Guests[at].guest()
	return guest, true
}

func (f *File) guestAt(id string) int {
	return slices.IndexFunc(f.doc.Guests, func(g guestRecord) bool { return g.ID == id })
}

// AddGuest keeps one more guest.
func (f *File) AddGuest(guest domain.Guest) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if len(f.doc.Guests) >= domain.MaxGuests {
		return domain.ErrTooManyGuests
	}
	return f.change(func(doc *document) {
		doc.Guests = append(slices.Clone(doc.Guests), guestRecordOf(guest))
	})
}

// ChangeGuest keeps what change makes of a guest, in one step.
func (f *File) ChangeGuest(id string, change func(*domain.Guest)) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.guestAt(id)
	if at < 0 {
		return domain.ErrNoSuchGuest
	}
	guest, _ := f.doc.Guests[at].guest()
	change(&guest)
	return f.change(func(doc *document) {
		doc.Guests = slices.Clone(doc.Guests)
		doc.Guests[at] = guestRecordOf(guest)
	})
}

// RemoveGuest takes a guest out with every device of theirs and every
// profile under them, in one step.
func (f *File) RemoveGuest(id string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := f.guestAt(id)
	if at < 0 {
		return domain.ErrNoSuchGuest
	}
	return f.change(func(doc *document) {
		doc.Guests = slices.Delete(slices.Clone(doc.Guests), at, at+1)
		doc.Devices = slices.DeleteFunc(slices.Clone(doc.Devices), func(d deviceRecord) bool { return d.Guest == id })
		doc.Profiles = slices.DeleteFunc(slices.Clone(doc.Profiles), func(p profileRecord) bool { return p.Guest == id })
	})
}

// AddInvited keeps one more device of the guest whose link has this secret,
// and uses the link up, in one step.
func (f *File) AddInvited(device domain.Device, secret [sha256.Size]byte, now time.Time) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Guests, func(record guestRecord) bool {
		guest, _ := record.guest()
		return guest.InvitedBy(secret, now)
	})
	if at < 0 {
		return domain.ErrInvitationOver
	}
	device.Guest = f.doc.Guests[at].ID
	return f.addDevice(device, func(doc *document) {
		doc.Guests = slices.Clone(doc.Guests)
		doc.Guests[at].Invitation = nil
	})
}
