package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device says and asks about a profile's list ("My List") and
// about what a profile chose, of a profile of whose it is: the contract's
// list and choices. A device tells what was done on it, and asks what
// changed since it last asked.

func (s *Server) listSince(w http.ResponseWriter, r *http.Request, c *call) {
	since, err := s.watched.ListSince(c.device, r.PathValue("profile"), r.URL.Query().Get("since"))
	if err != nil {
		s.chosenAsked(w, err)
		return
	}
	answer := contract.List{Lines: make([]contract.ListLine, 0, len(since.Changed)), Mark: since.Mark, Whole: since.Whole}
	for _, line := range since.Changed {
		ago := line.Ago(since.Now)
		answer.Lines = append(answer.Lines, contract.ListLine{
			Title: contract.Title{Kind: string(line.Kind), IDs: contract.IDs{IMDb: line.IMDb}}, State: string(line.State), Ago: &ago,
		})
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) listTold(w http.ResponseWriter, r *http.Request, c *call) {
	var told contract.ListTold
	if !s.message(w, r, &told) {
		return
	}
	said := make([]acts.ListSaid, 0, len(told.Lines))
	for _, line := range told.Lines {
		// A list holds a film or a series whole, never an episode.
		if line.Title.Season != nil || line.Title.Episode != nil {
			writeFailure(w, http.StatusBadRequest, contract.Refused)
			return
		}
		said = append(said, acts.ListSaid{Kind: line.Title.Kind, IMDb: line.Title.IDs.IMDb, State: line.State, Ago: line.Ago})
	}
	if err := s.watched.TellList(c.device, r.PathValue("profile"), said); err != nil {
		s.chosenAsked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (s *Server) choicesSince(w http.ResponseWriter, r *http.Request, c *call) {
	since, err := s.watched.ChoicesSince(c.device, r.PathValue("profile"), r.URL.Query().Get("since"))
	if err != nil {
		s.chosenAsked(w, err)
		return
	}
	changed := since.Changed
	answer := contract.Choices{Tracks: make([]contract.TrackChoice, 0, len(changed.Tracks)), Mark: since.Mark, Whole: since.Whole}
	ago := func(chosen domain.Chosen) *int64 {
		seconds := chosen.Ago(since.Now)
		return &seconds
	}
	so := true
	if one := changed.Subtitles; one != nil {
		answer.Subtitles = &contract.SubtitlesChoice{Ago: ago(one.Chosen)}
		if one.Off {
			answer.Subtitles.Off = &so
		} else {
			answer.Subtitles.Language = &one.Language
		}
	}
	if one := changed.Look; one != nil {
		answer.Look = &contract.LookChoice{Size: string(one.Size), Background: &one.Background, Ago: ago(one.Chosen)}
	}
	if one := changed.Intros; one != nil {
		answer.Intros = &contract.IntrosChoice{Skip: &one.Skip, Ago: ago(one.Chosen)}
	}
	if one := changed.Cleared; one != nil {
		answer.Cleared = &contract.Cleared{Ago: ago(*one)}
	}
	for _, track := range changed.Tracks {
		answer.Tracks = append(answer.Tracks, contract.TrackChoice{
			IDs: contract.IDs{IMDb: track.IMDb}, Audio: wishTold(track.Audio), Subtitles: wishTold(track.Subtitles), Ago: ago(track.Chosen),
		})
	}
	writeJSON(w, http.StatusOK, answer)
}

// wishTold is a track somebody chose as a device is told it: each member
// where there is something to say.
func wishTold(wish *domain.TrackWish) *contract.TrackWish {
	if wish == nil {
		return nil
	}
	so := true
	told := &contract.TrackWish{}
	if wish.Language != "" {
		told.Language = &wish.Language
	}
	if wish.Name != "" {
		told.Name = &wish.Name
	}
	if wish.Channels != 0 {
		told.Channels = &wish.Channels
	}
	if wish.Forced {
		told.Forced = &so
	}
	if wish.Sounds {
		told.Sounds = &so
	}
	if wish.Off {
		told.Off = &so
	}
	return told
}

// wishSaid is a track as a device said it wishes for one, member by member.
func wishSaid(wish *contract.TrackWish) *domain.WishSaid {
	if wish == nil {
		return nil
	}
	return &domain.WishSaid{Language: wish.Language, Name: wish.Name, Channels: wish.Channels, Forced: wish.Forced, Sounds: wish.Sounds, Off: wish.Off}
}

func (s *Server) choicesTold(w http.ResponseWriter, r *http.Request, c *call) {
	var told contract.ChoicesTold
	if !s.message(w, r, &told) {
		return
	}
	var said acts.ChoicesSaid
	if one := told.Subtitles; one != nil {
		said.Subtitles = &acts.SubtitlesSaid{Language: one.Language, Off: one.Off, Ago: one.Ago}
	}
	if one := told.Look; one != nil {
		said.Look = &acts.LookSaid{Size: one.Size, Background: one.Background, Ago: one.Ago}
	}
	if one := told.Intros; one != nil {
		said.Intros = &acts.IntrosSaid{Skip: one.Skip, Ago: one.Ago}
	}
	if one := told.Cleared; one != nil {
		said.Cleared = &acts.ClearedSaid{Ago: one.Ago}
	}
	if told.Tracks != nil {
		said.Tracks = make([]acts.TracksSaid, 0, len(told.Tracks))
		for _, track := range told.Tracks {
			said.Tracks = append(said.Tracks, acts.TracksSaid{IMDb: track.IDs.IMDb, Audio: wishSaid(track.Audio), Subtitles: wishSaid(track.Subtitles), Ago: track.Ago})
		}
	}
	if err := s.watched.TellChoices(c.device, r.PathValue("profile"), said); err != nil {
		s.chosenAsked(w, err)
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

// chosenAsked writes why a device's list or choices were not told or taken.
func (s *Server) chosenAsked(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotAListLine), errors.Is(err, domain.ErrNotAChoice):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	default:
		s.placesAsked(w, err)
	}
}
