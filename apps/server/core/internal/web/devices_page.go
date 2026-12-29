package web

import (
	"net/http"
	"slices"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's pages for the devices: the list, taking one back, and typing
// the code a device shows.

func (s *Server) devicesPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawDevices(w, http.StatusOK, c, "")
}

func (s *Server) drawDevices(w http.ResponseWriter, status int, c *call, problem string) {
	devices, err := s.devices.All(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	guests, names := s.guestsFor(c)
	playing, _ := s.devices.Playing(c.token)
	s.draw(w, c, status, "devices", view{Title: "Devices", Error: problem, Devices: devices, GuestNames: names, Groups: groupsOf(devices, guests, playing)})
}

// deviceRow is a device as its row is drawn, and whether it plays now.
type deviceRow struct {
	domain.Device
	Playing bool
}

// deviceGroup is the devices of one person: the owner's, a guest's, or
// nobody's, where a device's guest is not there. Such a device is never
// drawn among the owner's.
type deviceGroup struct {
	Guest   *guestView
	Nobodys bool
	Devices []deviceRow
}

// groupsOf puts the devices under whose they are: the owner's first, then
// each guest's in the guests' order, then nobody's. A group with no device
// is not drawn.
func groupsOf(devices []domain.Device, guests []guestView, playing []acts.NowPlaying) []deviceGroup {
	plays := map[string]bool{}
	for _, play := range playing {
		plays[play.Device.ID] = true
	}
	groups := make([]deviceGroup, len(guests)+2)
	at := map[string]int{"": 0}
	for i := range guests {
		groups[i+1].Guest = &guests[i]
		at[guests[i].ID] = i + 1
	}
	groups[len(guests)+1].Nobodys = true
	for _, device := range devices {
		group, known := at[device.Guest]
		if !known {
			group = len(guests) + 1
		}
		groups[group].Devices = append(groups[group].Devices, deviceRow{Device: device, Playing: plays[device.ID]})
	}
	return slices.DeleteFunc(groups, func(group deviceGroup) bool { return len(group.Devices) == 0 })
}

// guestsFor are the guests, for a page that chooses among them or says whose
// a device is: each, and each one's name by their id.
func (s *Server) guestsFor(c *call) ([]guestView, map[string]string) {
	guests, _ := s.guests.All(c.token)
	names := make(map[string]string, len(guests))
	views := make([]guestView, 0, len(guests))
	for _, guest := range guests {
		names[guest.ID] = guest.Name
		views = append(views, s.viewOf(guest, nil))
	}
	return views, names
}

func (s *Server) takeBackForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.devices.TakeBack(c.token, r.PostForm.Get("id")); err != nil {
		status, text := s.explain(w, err)
		s.drawDevices(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/devices", http.StatusSeeOther)
}

// pairRefreshSeconds is how often the page asks again while a code stands.
const pairRefreshSeconds = 2

func (s *Server) pairPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawPair(w, http.StatusOK, c, "")
}

func (s *Server) drawPair(w http.ResponseWriter, status int, c *call, problem string) {
	v := view{Title: "Pair a device", Error: problem}
	v.Guests, v.GuestNames = s.guestsFor(c)
	v.AnyGuest = slices.ContainsFunc(v.Guests, func(g guestView) bool { return !g.Over })
	// Where what was just typed was refused, the page says that, and not
	// what came of the code before it.
	if state, paired := s.pairing.State(); problem == "" {
		switch state {
		case acts.CodeStands:
			v.Pairing, v.Refresh = "stands", pairRefreshSeconds
		case acts.CodePaired:
			v.Pairing, v.Paired = "paired", paired
		case acts.CodeUnanswered:
			v.Pairing = "unanswered"
		}
	}
	s.draw(w, c, status, "pair", v)
}

func (s *Server) pairForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.pairing.Type(c.token, r.PostForm.Get("code"), r.PostForm.Get("guest"), c.from); err != nil {
		status, text := s.explain(w, err)
		s.drawPair(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/devices/pair", http.StatusSeeOther)
}
