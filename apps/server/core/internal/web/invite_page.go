package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The page a guest's link opens: which server this is and where, and a field
// for the code their device shows. It is the one page of the server's for
// somebody who is not its owner, and nothing on it leads to the others.

// invitePath begins a link's path; the link's secret ends it.
const invitePath = "/invite/"

func (s *Server) invitePage(w http.ResponseWriter, r *http.Request, _ *call) {
	s.drawInvite(w, r, http.StatusOK, "")
}

func (s *Server) inviteForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	secret := r.PathValue("invitation")
	switch err := s.pairing.TypeInvited(secret, r.PostForm.Get("code"), c.from); {
	case err == nil:
		http.Redirect(w, r, invitePath+secret, http.StatusSeeOther)
	case errors.Is(err, domain.ErrTooManyDevices):
		// What the owner would do about it is no guest's to do.
		s.drawInvite(w, r, http.StatusConflict, "This server has no room for another device. Tell whoever invited you.")
	default:
		status, text := s.explain(w, err)
		s.drawInvite(w, r, status, text)
	}
}

// drawInvite draws the page for a link that stands, or one that just paired
// a device. Any other is over, and the page does not say why.
func (s *Server) drawInvite(w http.ResponseWriter, r *http.Request, status int, problem string) {
	secret := r.PathValue("invitation")
	v := view{Title: "You are invited", Error: problem, ServerName: s.self.Name(), Address: s.origins.Own(r)}
	state, paired := s.pairing.StateInvited(secret)
	if state == acts.CodePaired {
		v.Title, v.Pairing, v.Paired = "Your device is paired", "paired", paired
		s.draw(w, nil, status, "invite", v)
		return
	}
	if _, err := s.guests.Invited(secret); err != nil {
		s.draw(w, nil, http.StatusNotFound, "invite-over", view{Title: "This invitation is over"})
		return
	}
	if problem == "" {
		switch state {
		case acts.CodeStands:
			v.Pairing, v.Refresh = "stands", pairRefreshSeconds
		case acts.CodeUnanswered:
			v.Pairing = "unanswered"
		}
	}
	s.draw(w, nil, status, "invite", v)
}
