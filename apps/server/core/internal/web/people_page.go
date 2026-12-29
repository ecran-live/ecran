package web

import (
	"fmt"
	"net/http"
	"slices"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's page for the people who watch: who is kept, the home's and
// those under each guest, and forgetting one. It names them as their
// devices named them, and says nothing of what anybody watched.

// peopleGroup is the profiles of the home, or those under one guest.
type peopleGroup struct {
	// Guest is whose they are under; nil for the home's.
	Guest *guestView
	// Until is the day what is kept of a guest goes by itself, where their
	// last day is over.
	Until    string
	Profiles []personView
}

// personView is a profile as the page lists it: who it is, how many films
// and episodes the server knows where they stand of, how many plays its
// history has, and how many titles are on its list. Numbers, and never
// which, when or on what; and nothing of what it chose.
type personView struct {
	domain.Profile
	Stands string
	Plays  string
	Listed string
}

// standsSaid says how many films and episodes have a place kept, in a
// person's words; nothing where none has.
func standsSaid(many int) string {
	switch many {
	case 0:
		return ""
	case 1:
		return "1 film or episode left or watched"
	}
	return fmt.Sprintf("%d films and episodes left or watched", many)
}

// playsSaid says how many plays a history has, in a person's words; nothing
// where it has none.
func playsSaid(many int) string {
	switch many {
	case 0:
		return ""
	case 1:
		return "1 play in its history"
	}
	return fmt.Sprintf("%d plays in its history", many)
}

// listedSaid says how many titles are on a list, in a person's words;
// nothing where there is none.
func listedSaid(many int) string {
	switch many {
	case 0:
		return ""
	case 1:
		return "1 title on its list"
	}
	return fmt.Sprintf("%d titles on its list", many)
}

func (s *Server) peoplePage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawPeople(w, http.StatusOK, c, "")
}

func (s *Server) drawPeople(w http.ResponseWriter, status int, c *call, problem string) {
	profiles, err := s.people.All(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	guests, _ := s.guestsFor(c)
	watched, _ := s.watched.HowMany(c.token)
	s.draw(w, c, status, "people", view{Title: "People", Error: problem, People: s.peopleOf(profiles, guests, watched), ProfilesMost: domain.ProfilesMost})
}

// peopleOf puts the profiles under whose they are: the home's first, then
// each guest's in the guests' order. A group with nobody is not drawn.
func (s *Server) peopleOf(profiles []domain.Profile, guests []guestView, watched map[domain.StandingsOf]acts.Watched) []peopleGroup {
	groups := make([]peopleGroup, len(guests)+1)
	at := map[string]int{"": 0}
	for i := range guests {
		groups[i+1].Guest = &guests[i]
		if guests[i].Over {
			groups[i+1].Until = guests[i].KeptUntil(s.clock.Now().Location())
		}
		at[guests[i].ID] = i + 1
	}
	for _, profile := range profiles {
		if group, known := at[profile.Guest]; known {
			kept := watched[domain.StandingsOf{Guest: profile.Guest, Profile: profile.ID}]
			groups[group].Profiles = append(groups[group].Profiles, personView{Profile: profile, Stands: standsSaid(kept.Titles), Plays: playsSaid(kept.Plays), Listed: listedSaid(kept.Listed)})
		}
	}
	return slices.DeleteFunc(groups, func(group peopleGroup) bool { return len(group.Profiles) == 0 })
}

func (s *Server) forgetProfileForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.people.Forget(c.token, r.PostForm.Get("guest"), r.PostForm.Get("id")); err != nil {
		status, text := s.explain(w, err)
		s.drawPeople(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/people", http.StatusSeeOther)
}
