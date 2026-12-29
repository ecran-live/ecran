package web

import (
	"errors"
	"net/http"
	"strconv"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device asks about what there is to play. Each answer is the
// server's own, made from what the plugins said; a plugin's failure is a
// word of the contract's, never the plugin's text.

// waitLonger gives a question that a plugin answers the time a plugin is
// given, beyond the server's own limit for an answer: Go would otherwise
// end the connection under the plugin's answer. (The limit for reading a
// request needs nothing: Go lifts it once the request's body is read.)
func (s *Server) waitLonger(w http.ResponseWriter) {
	http.NewResponseController(w).SetWriteDeadline(time.Now().Add(s.limits.Asking))
}

// asked writes what came of a question a plugin answers, where it is not
// the answer.
func (s *Server) asked(w http.ResponseWriter, err error) {
	var tooMany *domain.TooMany
	switch {
	case errors.As(err, &tooMany):
		w.Header().Set("Retry-After", strconv.Itoa(max(1, int((tooMany.Wait+time.Second-1)/time.Second))))
		writeFailure(w, http.StatusTooManyRequests, contract.Busy)
	case errors.Is(err, domain.ErrNotPaired):
		writeFailure(w, http.StatusUnauthorized, contract.NotPaired)
	case errors.Is(err, domain.ErrGuestOver):
		writeFailure(w, http.StatusForbidden, contract.GuestOver)
	case errors.Is(err, domain.ErrNotATitle), errors.Is(err, domain.ErrNotAReference):
		writeFailure(w, http.StatusForbidden, contract.Refused)
	case errors.Is(err, domain.ErrReferenceEnded):
		writeFailure(w, http.StatusGone, contract.Ended)
	case errors.Is(err, domain.ErrUnavailable):
		writeFailure(w, http.StatusServiceUnavailable, contract.Unavailable)
	default:
		s.report("answering a device: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	}
}

func (s *Server) versions(w http.ResponseWriter, r *http.Request, c *call) {
	var ask contract.VersionsAsk
	if !s.message(w, r, &ask) {
		return
	}
	asked, err := domain.ReadAsked(ask.Title.Kind, ask.Title.IDs.IMDb, ask.Title.Season, ask.Title.Episode)
	if err != nil {
		writeFailure(w, http.StatusBadRequest, contract.Refused)
		return
	}
	s.waitLonger(w)
	placed, partial, err := s.plugins.Versions(r.Context(), c.device, c.from.String(), asked)
	if err != nil {
		s.asked(w, err)
		return
	}
	answer := contract.Versions{Versions: make([]contract.Version, 0, len(placed)), Partial: partial}
	for _, version := range placed {
		answer.Versions = append(answer.Versions, versionOf(version))
	}
	writeJSON(w, http.StatusOK, answer)
}

func versionOf(placed acts.Placed) contract.Version {
	version := contract.Version{
		Play: placed.Play, Label: placed.Label, Source: placed.Source, Audio: placed.Audio,
		Dubbed: placed.Dubbed, Holders: placed.Holders,
	}
	if placed.FileName != "" || placed.FileBytes != 0 {
		version.File = &contract.File{Name: placed.FileName, Bytes: placed.FileBytes}
	}
	if placed.Height != 0 || placed.HDR != "" {
		version.Video = &contract.Video{Height: placed.Height, HDR: placed.HDR}
	}
	return version
}

func (s *Server) skip(w http.ResponseWriter, r *http.Request, c *call) {
	var ref contract.Reference
	if !s.message(w, r, &ref) {
		return
	}
	s.waitLonger(w)
	skip, err := s.plugins.Skip(r.Context(), c.device, c.from.String(), ref.Play)
	if err != nil {
		s.asked(w, err)
		return
	}
	answer := contract.Skip{Parts: []contract.Part{}, Pending: []string{}}
	for _, part := range skip.Parts {
		answer.Parts = append(answer.Parts, contract.Part{
			Kind: string(part.Kind), Start: part.Start, End: part.End, Own: part.Own, Agreed: part.Agreed, Over: part.Over,
		})
	}
	for _, kind := range skip.Pending {
		answer.Pending = append(answer.Pending, string(kind))
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) started(w http.ResponseWriter, r *http.Request, c *call) {
	var ref contract.Reference
	if !s.message(w, r, &ref) {
		return
	}
	s.waitLonger(w)
	if err := s.plugins.Started(r.Context(), c.device, c.from.String(), ref.Play); err != nil {
		s.asked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (s *Server) rows(w http.ResponseWriter, r *http.Request, c *call) {
	s.waitLonger(w)
	rows, partial, err := s.plugins.Rows(r.Context(), c.device, c.from.String())
	if err != nil {
		s.asked(w, err)
		return
	}
	answer := contract.Rows{Rows: make([]contract.Row, 0, len(rows)), Partial: partial}
	for _, row := range rows {
		titles := make([]contract.RowTitle, 0, len(row.Titles))
		for _, title := range row.Titles {
			titles = append(titles, contract.RowTitle{
				Kind: string(title.Kind), IDs: contract.IDs{IMDb: title.IMDb}, Name: title.Name, Year: title.Year, Here: title.Here,
			})
		}
		answer.Rows = append(answer.Rows, contract.Row{ID: row.ID, Name: row.Name, Titles: titles})
	}
	writeJSON(w, http.StatusOK, answer)
}
