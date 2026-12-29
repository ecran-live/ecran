package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device says and asks about where films and episodes stand
// for a profile of whose it is: the contract's places. A device tells them
// as a play goes, and asks what changed since it last asked.

func (s *Server) placesSince(w http.ResponseWriter, r *http.Request, c *call) {
	since, err := s.watched.Since(c.device, r.PathValue("profile"), r.URL.Query().Get("since"))
	if err != nil {
		s.placesAsked(w, err)
		return
	}
	answer := contract.Places{Places: make([]contract.Place, 0, len(since.Changed)), Mark: since.Mark, Whole: since.Whole}
	for _, standing := range since.Changed {
		ago := standing.Ago(since.Now)
		place := contract.Place{
			Title: contract.Title{Kind: string(standing.Kind), IDs: contract.IDs{IMDb: standing.IMDb}},
			State: string(standing.State), Position: standing.Position, Duration: standing.Length, Ago: &ago,
		}
		if standing.Kind == domain.Series {
			place.Title.Season, place.Title.Episode = &standing.Season, &standing.Episode
		}
		answer.Places = append(answer.Places, place)
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) placesTold(w http.ResponseWriter, r *http.Request, c *call) {
	var told contract.PlacesTold
	if !s.message(w, r, &told) {
		return
	}
	said := make([]acts.StandingSaid, 0, len(told.Places))
	for _, place := range told.Places {
		// "here" is said where it is so, and not at all otherwise.
		if place.Here != nil && !*place.Here {
			writeFailure(w, http.StatusBadRequest, contract.Refused)
			return
		}
		said = append(said, acts.StandingSaid{
			Kind: place.Title.Kind, IMDb: place.Title.IDs.IMDb, Season: place.Title.Season, Episode: place.Title.Episode,
			State: place.State, Position: place.Position, Length: place.Duration, Ago: place.Ago, Here: place.Here != nil,
		})
	}
	if err := s.watched.Tell(c.device, r.PathValue("profile"), said); err != nil {
		s.placesAsked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// placesAsked writes why a device's places were not told or taken.
func (s *Server) placesAsked(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotAStanding), errors.Is(err, domain.ErrNotAProfile), errors.Is(err, domain.ErrNotAMark):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrNoSuchProfile):
		// The profile went, or was never the device's: it asks who there
		// is again.
		writeFailure(w, http.StatusNotFound, contract.NotFound)
	default:
		s.asked(w, err)
	}
}
