package acts

import (
	"crypto/sha256"
	"errors"
	"slices"
	"sync"
	"time"

	"ecran.live/server/internal/domain"
)

// Guests are the acts on the guests: the owner's, which let one in, say what
// they see and until when, make their link and take them back; and what
// holds a guest's device to it, looked up at every use.
//
// Every act that lets somebody in, or lets them see more or stay longer,
// wants the password given a moment ago. Taking back wants a sign-in.
type Guests struct {
	owner   *Owner
	records domain.GuestRecords
	plugins domain.PluginRecords
	// files are the file plugins that are kept, which a guest may be let
	// see as a service plugin: nil where the server takes none.
	files  domain.FileRecords
	clock  domain.Clock
	random domain.Random
	// playing is the count of plays, which a guest taken back has cut.
	playing *Playing
	// places is what is kept of a guest beside the records, which a guest
	// taken back takes along: nil where nothing is.
	places *Standings

	// mu holds what each guest asked lately, in memory alone.
	mu    sync.Mutex
	asked map[string]*guestAsked
}

// guestAsked is what a guest asked lately.
type guestAsked struct {
	// waiting is how many of their questions are being answered now.
	waiting int
	// spent is how many lists they asked for that are not given back yet,
	// counted at a moment.
	spent int
	at    time.Time
}

// NewGuests puts the acts together.
func NewGuests(owner *Owner, records domain.GuestRecords, plugins domain.PluginRecords, clock domain.Clock, random domain.Random, playing *Playing) *Guests {
	return &Guests{owner: owner, records: records, plugins: plugins, clock: clock, random: random, playing: playing, asked: map[string]*guestAsked{}}
}

// SeeFiles lets a guest be shown the file plugins that are kept, each by its
// name, where the owner says so.
func (g *Guests) SeeFiles(files domain.FileRecords) { g.files = files }

// TakeAlong names what is kept of a guest beside the records: a guest who
// is taken back takes it along.
func (g *Guests) TakeAlong(places *Standings) { g.places = places }

// GuestGiven is what the owner's form says of a guest.
type GuestGiven struct {
	Name       string
	Collection bool
	Plugins    []string
	// LastDay is the last day they are let in, as a form writes a day.
	LastDay string
}

// read holds what the form said to its bounds.
func (g *Guests) read(given GuestGiven) (domain.Guest, error) {
	name, err := domain.ReadGuestName(given.Name)
	if err != nil {
		return domain.Guest{}, err
	}
	until, err := domain.ReadLastDay(given.LastDay, g.clock.Now())
	if err != nil {
		return domain.Guest{}, err
	}
	guest := domain.Guest{Name: name, Collection: given.Collection, Until: until}
	// In the order they were turned on, each once, and only one that is on.
	for _, on := range g.plugins.PluginsOn() {
		if slices.Contains(given.Plugins, on.Name) {
			guest.Plugins = append(guest.Plugins, on.Name)
		}
	}
	// A file plugin is seen by its name, as a service plugin is.
	if g.files != nil {
		for _, file := range g.files.Files() {
			if slices.Contains(given.Plugins, file.Name) && !slices.Contains(guest.Plugins, file.Name) {
				guest.Plugins = append(guest.Plugins, file.Name)
			}
		}
	}
	for _, named := range given.Plugins {
		if !guest.Sees(named) || named == domain.CollectionName {
			return domain.Guest{}, domain.ErrNoSuchPlugin
		}
	}
	if !guest.Collection && len(guest.Plugins) == 0 {
		return domain.Guest{}, domain.ErrSeesNothing
	}
	return guest, nil
}

// All are the guests, the first let in first, for the owner.
func (g *Guests) All(token string) ([]domain.Guest, error) {
	if err := g.owner.SignedIn(token); err != nil {
		return nil, err
	}
	return g.records.Guests(), nil
}

// One is a guest, for the owner.
func (g *Guests) One(token, id string) (domain.Guest, error) {
	if err := g.owner.SignedIn(token); err != nil {
		return domain.Guest{}, err
	}
	guest, has := g.records.Guest(id)
	if !has {
		return domain.Guest{}, domain.ErrNoSuchGuest
	}
	return guest, nil
}

// LetIn is the owner letting somebody in. They have no device yet: one is
// paired by a link, or by the owner typing the code it shows.
func (g *Guests) LetIn(token string, given GuestGiven) (string, error) {
	if err := g.owner.JustAsked(token); err != nil {
		return "", err
	}
	guest, err := g.read(given)
	if err != nil {
		return "", err
	}
	guest.Since = g.clock.Now()
	if guest.ID, err = domain.NewGuestID(g.random); err != nil {
		return "", err
	}
	return guest.ID, g.records.AddGuest(guest)
}

// Change is the owner saying anew what a guest sees and until when. What
// they no longer see is cut at once, and so is every play where the last day
// is moved nearer: an app goes on with its next request.
func (g *Guests) Change(token, id string, given GuestGiven) error {
	if err := g.owner.JustAsked(token); err != nil {
		return err
	}
	said, err := g.read(given)
	if err != nil {
		return err
	}
	nearer := false
	if err := g.records.ChangeGuest(id, func(guest *domain.Guest) {
		nearer = said.Until.Before(guest.Until)
		guest.Name, guest.Collection, guest.Plugins, guest.Until = said.Name, said.Collection, said.Plugins, said.Until
	}); err != nil {
		return err
	}
	g.playing.EndGuest(id, func(plugin string) bool { return nearer || !said.Sees(plugin) })
	return nil
}

// Invite makes a guest's link, for one more device of theirs, in the place
// of one that nobody used. Its secret is given here and never again.
func (g *Guests) Invite(token, id string) (string, error) {
	if err := g.owner.JustAsked(token); err != nil {
		return "", err
	}
	now := g.clock.Now()
	guest, has := g.records.Guest(id)
	if !has {
		return "", domain.ErrNoSuchGuest
	}
	if guest.Over(now) {
		return "", domain.ErrGuestOver
	}
	secret, kept, err := domain.NewInvitation(g.random)
	if err != nil {
		return "", err
	}
	if err := g.records.ChangeGuest(id, func(guest *domain.Guest) {
		guest.Invitation = &domain.Invitation{Secret: kept, Since: now}
	}); err != nil {
		return "", err
	}
	return secret, nil
}

// Uninvite takes back a link nobody used. The guest and their devices stay.
func (g *Guests) Uninvite(token, id string) error {
	if err := g.owner.SignedIn(token); err != nil {
		return err
	}
	return g.records.ChangeGuest(id, func(guest *domain.Guest) { guest.Invitation = nil })
}

// TakeBack ends a guest: the guest, their link and every device of theirs
// go in one step, and their plays are cut at once.
func (g *Guests) TakeBack(token, id string) error {
	if err := g.owner.SignedIn(token); err != nil {
		return err
	}
	// The guest, their devices and their profiles go in one step of the
	// records, and from it on nobody reaches what is kept of them beside
	// the records; that is taken out right after.
	gone := false
	remove := func() error {
		err := g.records.RemoveGuest(id)
		gone = err == nil
		return err
	}
	var err error
	if g.places != nil {
		err = g.places.withoutUnder(id, remove)
	} else {
		err = remove()
	}
	if !gone {
		return err
	}
	g.playing.EndGuest(id, func(string) bool { return true })
	g.mu.Lock()
	delete(g.asked, id)
	g.mu.Unlock()
	// A failure left is of what is kept beside the records: the guest is
	// gone all the same, and the server's next look takes it out.
	return err
}

// Invited is the guest whose link has this secret, where it stands.
func (g *Guests) Invited(secret string) (domain.Guest, error) {
	kept, ok := domain.ReadInvitation(secret)
	if !ok {
		return domain.Guest{}, domain.ErrInvitationOver
	}
	now := g.clock.Now()
	for _, guest := range g.records.Guests() {
		if guest.InvitedBy(kept, now) {
			return guest, nil
		}
	}
	return domain.Guest{}, domain.ErrInvitationOver
}

// worn ends a link on whose page too many codes were typed, and says so.
func (g *Guests) worn(id string, link [sha256.Size]byte) error {
	err := g.records.ChangeGuest(id, func(guest *domain.Guest) {
		if guest.Invitation != nil && guest.Invitation.Secret == link {
			guest.Invitation = nil
		}
	})
	if err != nil && !errors.Is(err, domain.ErrNoSuchGuest) {
		return err
	}
	return domain.ErrInvitationOver
}

// any says whether there is a guest who is still let in.
func (g *Guests) any() bool {
	now := g.clock.Now()
	return slices.ContainsFunc(g.records.Guests(), func(guest domain.Guest) bool { return !guest.Over(now) })
}

// held is what a device is held to now. Of the owner's, nothing; of a
// guest's, the guest as the record has them at this moment, or why they are
// let in no longer.
func (g *Guests) held(device domain.Device) (*domain.Guest, error) {
	if device.Guest == "" {
		return nil, nil
	}
	guest, has := g.records.Guest(device.Guest)
	if !has {
		return nil, domain.ErrNotPaired
	}
	if guest.Over(g.clock.Now()) {
		return nil, domain.ErrGuestOver
	}
	return &guest, nil
}

// sees says whether a device is answered from a plugin, or the collection.
func sees(guest *domain.Guest, name string) bool { return guest == nil || guest.Sees(name) }

// ask counts one question of a guest's while it is answered: a few at once,
// and lists of versions so many in a row and then one now and again. Of the
// owner's devices nothing is counted. The func is called once the question
// is answered.
func (g *Guests) ask(guest *domain.Guest, kind domain.Kind) (func(), error) {
	if guest == nil {
		return func() {}, nil
	}
	g.mu.Lock()
	defer g.mu.Unlock()
	now := g.clock.Now()
	asked := g.asked[guest.ID]
	if asked == nil {
		asked = &guestAsked{at: now}
		g.asked[guest.ID] = asked
	}
	if asked.waiting >= domain.GuestAsksAtOnce {
		return nil, &domain.TooMany{Wait: domain.PlayRetry}
	}
	if kind == domain.KindVersions {
		// What was given back since it was last counted.
		back := int(now.Sub(asked.at) / domain.GuestListEvery)
		asked.at = asked.at.Add(time.Duration(back) * domain.GuestListEvery)
		if asked.spent = max(0, asked.spent-back); asked.spent == 0 {
			asked.at = now
		}
		if asked.spent >= domain.GuestLists {
			return nil, &domain.TooMany{Wait: asked.at.Add(domain.GuestListEvery).Sub(now)}
		}
		asked.spent++
	}
	asked.waiting++
	var once sync.Once
	return func() {
		once.Do(func() {
			g.mu.Lock()
			defer g.mu.Unlock()
			asked.waiting--
		})
	}, nil
}
