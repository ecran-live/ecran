package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device asks about the people who watch: the profiles of
// whose it is, the home's or its guest's. A device makes, changes and
// removes among those, and is shown and answered about no others.

func (s *Server) profiles(w http.ResponseWriter, _ *http.Request, c *call) {
	kept, err := s.people.Of(c.device)
	if err != nil {
		s.asked(w, err)
		return
	}
	answer := contract.Profiles{Profiles: make([]contract.Profile, 0, len(kept))}
	for _, profile := range kept {
		answer.Profiles = append(answer.Profiles, contract.Profile{ID: profile.ID, Name: profile.Name, Colour: &profile.Colour, Picture: profile.Picture})
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) keepProfile(w http.ResponseWriter, r *http.Request, c *call) {
	var said contract.Profile
	if !s.message(w, r, &said) {
		return
	}
	// What is said is the profile at the address it is said to, and no
	// other; and a profile says its colour.
	if said.ID != r.PathValue("profile") || said.Colour == nil {
		writeFailure(w, http.StatusBadRequest, contract.Refused)
		return
	}
	s.profileChanged(w, s.people.Keep(c.device, acts.ProfileSaid{ID: said.ID, Name: said.Name, Colour: *said.Colour, Picture: said.Picture}))
}

func (s *Server) removeProfile(w http.ResponseWriter, r *http.Request, c *call) {
	s.profileChanged(w, s.people.Remove(c.device, r.PathValue("profile")))
}

// profileChanged writes what came of a device's change to a profile.
func (s *Server) profileChanged(w http.ResponseWriter, err error) {
	switch {
	case err == nil:
		w.WriteHeader(http.StatusNoContent)
	case errors.Is(err, domain.ErrNotAProfile):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrProfileNameTaken):
		writeFailure(w, http.StatusConflict, contract.Taken)
	case errors.Is(err, domain.ErrTooManyProfiles):
		writeFailure(w, http.StatusConflict, contract.Full)
	case errors.Is(err, domain.ErrNoSuchGuest):
		// The guest went between the look and the change: the device is
		// nobody's.
		writeFailure(w, http.StatusUnauthorized, contract.NotPaired)
	default:
		s.asked(w, err)
	}
}
