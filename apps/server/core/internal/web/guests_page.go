package web

import (
	"net/http"
	"slices"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's pages for the guests: the list, letting somebody in, what a
// guest sees and until when, their link, and taking them back.

// guestView is one guest as a page shows them.
type guestView struct {
	domain.Guest
	// LastDay is the last day they are let in, and Over whether it ended.
	LastDay string
	Over    bool
	// Left is how many days after today their last day is.
	Left int
	// Invited: a link of theirs stands, until InvitedUntil.
	Invited      bool
	InvitedUntil time.Time
	Devices      []domain.Device
}

func (s *Server) viewOf(guest domain.Guest, devices []domain.Device) guestView {
	now := s.clock.Now()
	v := guestView{Guest: guest, LastDay: guest.LastDay(now.Location()), Over: guest.Over(now), Left: guest.DaysLeft(now)}
	if !v.Over && guest.Invitation.Stands(now) {
		v.Invited, v.InvitedUntil = true, guest.Invitation.Since.Add(domain.InvitationLife)
	}
	for _, device := range devices {
		if device.Guest == guest.ID {
			v.Devices = append(v.Devices, device)
		}
	}
	return v
}

// guestForm is the form that says what a guest sees, as it is drawn.
type guestForm struct {
	Name       string
	Collection bool
	Plugins    []guestPlugin
	LastDay    string
	// First and Last are the days that may be chosen.
	First, Last string
}

type guestPlugin struct {
	Name  string
	Given bool
	// File: it is a file plugin that is kept, and no service plugin.
	File bool
}

// formOf is the form with what was given in it, the plugins that are on and
// the file plugins that are kept.
func (s *Server) formOf(c *call, given acts.GuestGiven) (guestForm, error) {
	now := s.clock.Now()
	form := guestForm{Name: given.Name, Collection: given.Collection, LastDay: given.LastDay,
		First: now.Format(time.DateOnly), Last: now.AddDate(0, 0, domain.GuestDaysMost).Format(time.DateOnly)}
	plugins, err := s.plugins.All(c.token)
	if err != nil {
		return form, err
	}
	for _, plugin := range plugins {
		if plugin.On != nil {
			is := guestPlugin{Name: plugin.Name}
			for _, name := range given.Plugins {
				is.Given = is.Given || name == plugin.Name
			}
			form.Plugins = append(form.Plugins, is)
		}
	}
	files, err := s.files.All(c.token)
	if err != nil {
		return form, err
	}
	for _, file := range files {
		// One whose name a service plugin took is seen by nobody.
		if !file.Shadowed {
			form.Plugins = append(form.Plugins, guestPlugin{Name: file.Name, Given: slices.Contains(given.Plugins, file.Name), File: true})
		}
	}
	return form, nil
}

// given is what a form that was sent says.
func given(r *http.Request) acts.GuestGiven {
	return acts.GuestGiven{
		Name:       r.PostForm.Get("name"),
		Collection: r.PostForm.Get("collection") != "",
		Plugins:    r.PostForm["plugin"],
		LastDay:    r.PostForm.Get("until"),
	}
}

func (s *Server) guestsPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawGuests(w, http.StatusOK, c, "")
}

func (s *Server) drawGuests(w http.ResponseWriter, status int, c *call, problem string) {
	v := view{Title: "Guests", Error: problem}
	guests, err := s.guests.All(c.token)
	if err != nil {
		status, v.Error = s.explain(w, err)
	}
	devices, err := s.devices.All(c.token)
	if err != nil {
		status, v.Error = s.explain(w, err)
	}
	for _, guest := range guests {
		v.Guests = append(v.Guests, s.viewOf(guest, devices))
	}
	s.draw(w, c, status, "guests", v)
}

func (s *Server) letInPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawLetIn(w, http.StatusOK, c, acts.GuestGiven{
		Collection: true, LastDay: s.clock.Now().AddDate(0, 0, domain.GuestDays).Format(time.DateOnly),
	}, "")
}

func (s *Server) drawLetIn(w http.ResponseWriter, status int, c *call, said acts.GuestGiven, problem string) {
	form, err := s.formOf(c, said)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	s.draw(w, c, status, "guests-new", view{Title: "Let a guest in", Error: problem, GuestForm: form})
}

func (s *Server) letInForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	id, err := s.guests.LetIn(c.token, given(r))
	if err != nil {
		status, text := s.explain(w, err)
		s.drawLetIn(w, status, c, given(r), text)
		return
	}
	http.Redirect(w, r, "/guests/"+id, http.StatusSeeOther)
}

func (s *Server) guestPage(w http.ResponseWriter, r *http.Request, c *call) {
	s.drawGuest(w, http.StatusOK, c, r.PathValue("guest"), nil, "", nil)
}

// drawGuest draws one guest's page: said is what a form that was refused
// said, and links the addresses of a link that was made this moment.
func (s *Server) drawGuest(w http.ResponseWriter, status int, c *call, id string, said *acts.GuestGiven, problem string, links []string) {
	guest, err := s.guests.One(c.token, id)
	if err != nil {
		status, text := s.explain(w, err)
		s.drawGuests(w, status, c, text)
		return
	}
	devices, err := s.devices.All(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	shown := s.viewOf(guest, devices)
	if said == nil {
		said = &acts.GuestGiven{Name: guest.Name, Collection: guest.Collection, Plugins: guest.Plugins, LastDay: shown.LastDay}
	}
	form, err := s.formOf(c, *said)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	s.draw(w, c, status, "guest", view{Title: guest.Name, Error: problem, Guest: shown, GuestForm: form, Links: links,
		Linkable: len(s.origins.Encrypted()) > 0})
}

func (s *Server) guestForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	id, said := r.PathValue("guest"), given(r)
	if err := s.guests.Change(c.token, id, said); err != nil {
		status, text := s.explain(w, err)
		s.drawGuest(w, status, c, id, &said, text, nil)
		return
	}
	http.Redirect(w, r, "/guests/"+id, http.StatusSeeOther)
}

// linkForm makes a guest's link and draws it, once: the server keeps only
// its hash. Sent again, by a browser that draws the page anew, it makes
// another in its place.
func (s *Server) linkForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	id := r.PathValue("guest")
	names := s.origins.Encrypted()
	if len(names) == 0 {
		status, text := s.explain(w, domain.ErrNoLinkName)
		s.drawGuest(w, status, c, id, nil, text, nil)
		return
	}
	secret, err := s.guests.Invite(c.token, id)
	if err != nil {
		status, text := s.explain(w, err)
		s.drawGuest(w, status, c, id, nil, text, nil)
		return
	}
	var links []string
	for _, name := range names {
		links = append(links, name+invitePath+secret)
	}
	s.drawGuest(w, http.StatusOK, c, id, nil, "", links)
}

func (s *Server) unlinkForm(w http.ResponseWriter, r *http.Request, c *call) {
	s.endForGuest(w, r, c, s.guests.Uninvite)
}

func (s *Server) takeGuestBackForm(w http.ResponseWriter, r *http.Request, c *call) {
	s.endForGuest(w, r, c, s.guests.TakeBack)
}

// endForGuest is a button of the list's that narrows what a guest has.
func (s *Server) endForGuest(w http.ResponseWriter, r *http.Request, c *call, end func(token, id string) error) {
	if !s.form(w, r) {
		return
	}
	if err := end(c.token, r.PostForm.Get("id")); err != nil {
		status, text := s.explain(w, err)
		s.drawGuests(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/guests", http.StatusSeeOther)
}
