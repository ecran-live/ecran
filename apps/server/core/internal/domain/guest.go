package domain

import (
	"crypto/sha256"
	"encoding/base64"
	"slices"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// A guest is somebody the owner lets in: a name of the owner's giving, what
// they see, and a day it ends. Their devices are devices like any other,
// each with the guest's id in its record, and everything they ask is held to
// what the guest was given, at every use.

const (
	// MaxGuests is how many guests a server keeps.
	MaxGuests = 32
	// GuestNameMaxCharacters is the most a guest's name has.
	GuestNameMaxCharacters = 64
	// GuestDays is how long a guest is let in for, unless the owner says
	// otherwise, and GuestDaysMost the furthest day the owner may say.
	GuestDays     = 30
	GuestDaysMost = 366
	// guestDayEnds is the hour a guest's last day ends at, the morning
	// after: a film begun that evening is not cut at midnight.
	guestDayEnds = 4

	// InvitationLife is how long a link stands that nobody used.
	InvitationLife = 7 * 24 * time.Hour
	// InvitationCodes is how many codes are typed on one link's page before
	// the link is over: each is a few guesses handed to whoever asks.
	InvitationCodes = 10

	// GuestAsksAtOnce is how many questions a guest's devices have waiting
	// at once. A plugin takes PluginQuestionsAtOnce from everybody together:
	// a guest without a bound of their own would keep the owner's out.
	GuestAsksAtOnce = 4
	// GuestLists is how many lists of versions a guest may ask for in a row,
	// and GuestListEvery how soon each of them is given back.
	GuestLists     = 30
	GuestListEvery = 20 * time.Second

	// OwnersOwn is said in a guest's place of a device of the owner's.
	OwnersOwn = "mine"

	// guestIDBytes is what a guest is looked up by: 128 bits, not secret.
	guestIDBytes = 16
	// invitationBytes is a link's secret: 256 bits.
	invitationBytes = 32
)

// Guest is one person the owner let in.
type Guest struct {
	// ID is what the guest is looked up by. It is not secret.
	ID string
	// Name is what the owner calls them.
	Name string
	// Collection: they see the server's own collection.
	Collection bool
	// Plugins are the plugins they are answered from, by name.
	Plugins []string
	// Since is when the owner let them in, and Until the moment it ends.
	Since time.Time
	Until time.Time
	// Invitation is the link that stands for one more device of theirs, or
	// nil.
	Invitation *Invitation
}

// Invitation is a link that pairs one device of a guest's.
type Invitation struct {
	// Secret is the hash of the link's secret, never the secret.
	Secret [sha256.Size]byte
	Since  time.Time
}

// Over says whether a guest's last day has ended.
func (g Guest) Over(now time.Time) bool { return !now.Before(g.Until) }

// Sees says whether a guest is answered from a plugin, or from the
// collection by its own name. What is not named is not seen: a plugin turned
// on later is no guest's until the owner says so.
func (g Guest) Sees(name string) bool {
	if name == CollectionName {
		return g.Collection
	}
	return slices.Contains(g.Plugins, name)
}

// InvitedBy says whether a link's secret, by its hash, lets one more device
// of this guest's in now.
func (g Guest) InvitedBy(secret [sha256.Size]byte, now time.Time) bool {
	return g.Invitation != nil && g.Invitation.Secret == secret && g.Invitation.Stands(now) && !g.Over(now)
}

// Stands says whether a link nobody used is still within its life.
func (i *Invitation) Stands(now time.Time) bool {
	return i != nil && now.Sub(i.Since) < InvitationLife
}

// LastDay is the last day a guest is let in, where the server is.
func (g Guest) LastDay(where *time.Location) string {
	return g.Until.In(where).AddDate(0, 0, -1).Format(time.DateOnly)
}

// ReadLastDay is the moment a guest's last day ends, from the day as a form
// writes it: the morning after, where the server is. A day that is over, or
// further off than GuestDaysMost, is not one.
func ReadLastDay(given string, now time.Time) (time.Time, error) {
	day, err := time.ParseInLocation(time.DateOnly, given, now.Location())
	if err != nil {
		return time.Time{}, ErrNotALastDay
	}
	until := time.Date(day.Year(), day.Month(), day.Day()+1, guestDayEnds, 0, 0, 0, now.Location())
	if !now.Before(until) || until.After(now.AddDate(0, 0, GuestDaysMost+1)) {
		return time.Time{}, ErrNotALastDay
	}
	return until, nil
}

// ReadGuestName is a guest's name as the owner typed it: one line of text
// with an end, and nothing in it that is not drawn.
func ReadGuestName(given string) (string, error) {
	name := strings.TrimSpace(given)
	if name == "" || !utf8.ValidString(name) || utf8.RuneCountInString(name) > GuestNameMaxCharacters {
		return "", ErrNotAGuestName
	}
	for _, r := range name {
		if !unicode.IsPrint(r) {
			return "", ErrNotAGuestName
		}
	}
	return name, nil
}

// NewGuestID makes what a guest is looked up by.
func NewGuestID(random Random) (string, error) {
	raw, err := random.Bytes(guestIDBytes)
	if err != nil {
		return "", err
	}
	return base64.RawURLEncoding.EncodeToString(raw), nil
}

// NewInvitation makes a link's secret: what the link carries, and the hash
// of it, which is all the server keeps.
func NewInvitation(random Random) (secret string, kept [sha256.Size]byte, err error) {
	raw, err := random.Bytes(invitationBytes)
	if err != nil {
		return "", kept, err
	}
	secret = base64.RawURLEncoding.EncodeToString(raw)
	return secret, sha256.Sum256([]byte(secret)), nil
}

// ReadInvitation is the hash of a secret a link carried, and whether it has
// the shape of one.
func ReadInvitation(secret string) (kept [sha256.Size]byte, ok bool) {
	if len(secret) != base64.RawURLEncoding.EncodedLen(invitationBytes) {
		return kept, false
	}
	return sha256.Sum256([]byte(secret)), true
}

// GuestRecords is where the guests are kept, beside the devices.
type GuestRecords interface {
	// Guests are all of them, the first let in first.
	Guests() []Guest
	// Guest is the one with an id, and whether there is one.
	Guest(id string) (Guest, bool)
	// AddGuest keeps one more. It answers ErrTooManyGuests at MaxGuests.
	AddGuest(Guest) error
	// ChangeGuest keeps what change makes of a guest, read and written in
	// one step: a link used meanwhile does not come back. It answers
	// ErrNoSuchGuest when there is none with that id.
	ChangeGuest(id string, change func(*Guest)) error
	// RemoveGuest takes one out with every device of theirs and every
	// profile under them, in one step.
	RemoveGuest(id string) error
	// AddInvited keeps one more device, of the guest whose link has this
	// secret, and uses the link up, in one step: of two that come with one
	// link, one is refused. It answers ErrInvitationOver when no link
	// stands with it.
	AddInvited(device Device, secret [sha256.Size]byte, now time.Time) error
}
