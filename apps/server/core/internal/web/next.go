package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device asks of what a press does, for a profile of whose it
// is: what there is to go on with, what plays next, what was watched. The
// server says what and why, in numbers and one word; an app words it. A
// title somebody watches is in a body or in the answer, never in an
// address.

func (s *Server) continuing(w http.ResponseWriter, r *http.Request, c *call) {
	s.waitLonger(w)
	lines, err := s.next.Continuing(r.Context(), c.device, r.PathValue("profile"), r.URL.Query().Get("language"))
	if err != nil {
		s.nextAsked(w, err)
		return
	}
	answer := contract.Continuing{Lines: make([]contract.ContinuingLine, 0, len(lines))}
	for _, line := range lines {
		one := contract.ContinuingLine{Title: contract.Title{Kind: string(line.Kind), IDs: contract.IDs{IMDb: line.IMDb}},
			Pictures: picturesOf(line.Of), Why: string(line.Why), Position: line.Position, Duration: line.Length}
		if line.Known {
			one.Name, one.Year = line.Of.Name, line.Of.Year
		}
		if line.Kind == domain.Series {
			one.Title.Season, one.Title.Episode = &line.Season, &line.Episode
			if episode, listed := line.Of.Episode(line.Season, line.Episode); line.Known && listed {
				one.Picture = episode.Still != ""
			}
		}
		answer.Lines = append(answer.Lines, one)
	}
	writeJSON(w, http.StatusOK, answer)
}

// nextPlay is asked with the title in its body, and never in its address:
// an address is what a proxy in front of the server writes down.
func (s *Server) nextPlay(w http.ResponseWriter, r *http.Request, c *call) {
	var ask contract.NextAsk
	if !s.message(w, r, &ask) {
		return
	}
	// The episode asked after is said in "after", and not in the title.
	if ask.Title.Season != nil || ask.Title.Episode != nil {
		writeFailure(w, http.StatusBadRequest, contract.Refused)
		return
	}
	said := acts.NextSaid{Kind: ask.Title.Kind, IMDb: ask.Title.IDs.IMDb, Language: ask.Language}
	if ask.After != nil {
		said.After, said.Season, said.Episode = true, ask.After.Season, ask.After.Episode
	}
	s.waitLonger(w)
	next, err := s.next.Play(r.Context(), c.device, r.PathValue("profile"), said)
	if err != nil {
		s.nextAsked(w, err)
		return
	}
	answer := contract.Next{Why: string(next.Why), Position: next.Position, Duration: next.Length}
	if next.Why != "" && said.Kind == string(domain.Series) {
		answer.Season, answer.Episode = &next.Season, &next.Episode
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) watchedTitles(w http.ResponseWriter, r *http.Request, c *call) {
	s.waitLonger(w)
	titles, err := s.next.Watched(r.Context(), c.device, r.PathValue("profile"), r.URL.Query().Get("language"))
	if err != nil {
		s.nextAsked(w, err)
		return
	}
	answer := contract.Watched{Titles: make([]contract.WatchedTitle, 0, len(titles))}
	for _, title := range titles {
		one := contract.WatchedTitle{Kind: string(title.Kind), IDs: contract.IDs{IMDb: title.IMDb}, Pictures: picturesOf(title.Of)}
		if title.Known {
			one.Name, one.Year = title.Of.Name, title.Of.Year
		}
		answer.Titles = append(answer.Titles, one)
	}
	writeJSON(w, http.StatusOK, answer)
}

// picturesOf says which pictures the catalogue has of a title: that there
// is one, and nothing of what the source calls it. Of a title it says
// nothing of there are none.
func picturesOf(of domain.CatalogueTitle) []string {
	pictures := []string{}
	for _, has := range []struct{ word, reference string }{{domain.PicturePoster, of.Poster}, {domain.PictureWide, of.Wide}, {domain.PictureLogo, of.Logo}} {
		if has.reference != "" {
			pictures = append(pictures, has.word)
		}
	}
	return pictures
}

// nextAsked writes why a device was not told what a press does.
func (s *Server) nextAsked(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotAProfile):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrNoSuchProfile):
		// The profile went, or was never the device's: it asks who there
		// is again.
		writeFailure(w, http.StatusNotFound, contract.NotFound)
	default:
		s.catalogueAsked(w, err)
	}
}
