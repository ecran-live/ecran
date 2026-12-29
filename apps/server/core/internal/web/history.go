package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device asks about the history of a profile of whose it is:
// the contract's history. The lines are made by the server, of what a
// device says it plays itself as it tells where the film stands
// (places.go); here a device reads them, a page at a time, and forgets one
// or all.

func (s *Server) history(w http.ResponseWriter, r *http.Request, c *call) {
	told, err := s.watched.History(c.device, r.PathValue("profile"), r.URL.Query().Get("before"))
	if err != nil {
		s.historyAsked(w, err)
		return
	}
	answer := contract.History{Lines: make([]contract.HistoryLine, 0, len(told.Lines)), More: told.More}
	for _, played := range told.Lines {
		ago := played.Ago(told.Now)
		line := contract.HistoryLine{
			ID:    played.ID,
			Title: contract.Title{Kind: string(played.Kind), IDs: contract.IDs{IMDb: played.IMDb}},
			State: string(played.State), Position: played.Position, Duration: played.Length, Ago: &ago, Here: played.Here,
		}
		if played.Kind == domain.Series {
			line.Title.Season, line.Title.Episode = &played.Season, &played.Episode
		}
		// Of the device a line says its name and what it runs: never its
		// id, which is half of nothing but is no word for another device.
		if played.On != nil {
			line.Device = &contract.HistoryDevice{Name: played.On.Name, Platform: played.On.Platform}
		}
		answer.Lines = append(answer.Lines, line)
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) forgetHistoryLine(w http.ResponseWriter, r *http.Request, c *call) {
	if err := s.watched.ForgetLine(c.device, r.PathValue("profile"), r.PathValue("line")); err != nil {
		s.historyAsked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (s *Server) forgetHistory(w http.ResponseWriter, r *http.Request, c *call) {
	if err := s.watched.ForgetHistory(c.device, r.PathValue("profile")); err != nil {
		s.historyAsked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// historyAsked writes why a profile's history was not told or changed.
func (s *Server) historyAsked(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotALine), errors.Is(err, domain.ErrNotAProfile), errors.Is(err, domain.ErrNotAMark):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrNoSuchProfile):
		// The profile went, or was never the device's: it asks who there
		// is again.
		writeFailure(w, http.StatusNotFound, contract.NotFound)
	default:
		s.asked(w, err)
	}
}
