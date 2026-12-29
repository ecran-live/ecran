package doubles

import (
	"slices"

	"ecran.live/server/internal/domain"
)

// Standings are a profile's, as they were last kept.
func (r *Records) Standings(guest, profile string) (domain.Standings, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	if r.broken[of] {
		return domain.Standings{}, domain.ErrStandingsUnreadable
	}
	kept := r.standings[of]
	kept.All = slices.Clone(kept.All)
	return kept, nil
}

// KeepStandings keeps a profile's in the place of what was kept.
func (r *Records) KeepStandings(guest, profile string, standings domain.Standings) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.standings == nil {
		r.standings = map[domain.StandingsOf]domain.Standings{}
	}
	standings.All = slices.Clone(standings.All)
	r.standings[domain.StandingsOf{Guest: guest, Profile: profile}] = standings
	return nil
}

// BreakStandings makes what is kept of a profile's unreadable, for a test.
func (r *Records) BreakStandings(guest, profile string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.broken == nil {
		r.broken = map[domain.StandingsOf]bool{}
	}
	r.broken[domain.StandingsOf{Guest: guest, Profile: profile}] = true
}

// SetStandingsAside takes what is kept of a profile's out of the way.
func (r *Records) SetStandingsAside(guest, profile string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	delete(r.broken, of)
	delete(r.standings, of)
	return nil
}

// RemoveStandings takes a profile's out.
func (r *Records) RemoveStandings(guest, profile string) error {
	return r.SetStandingsAside(guest, profile)
}

// RemoveStandingsUnder takes out everything kept under a guest.
func (r *Records) RemoveStandingsUnder(guest string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	for of := range r.standings {
		if of.Guest == guest {
			delete(r.standings, of)
		}
	}
	for of := range r.broken {
		if of.Guest == guest {
			delete(r.broken, of)
		}
	}
	for of := range r.histories {
		if of.Guest == guest {
			delete(r.histories, of)
		}
	}
	for of := range r.brokenHistories {
		if of.Guest == guest {
			delete(r.brokenHistories, of)
		}
	}
	r.removeChosenUnder(guest)
	return nil
}

// StandingsKept names everybody something is kept of.
func (r *Records) StandingsKept() ([]domain.StandingsOf, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	var kept []domain.StandingsOf
	for of := range r.standings {
		kept = append(kept, of)
	}
	for _, more := range []map[domain.StandingsOf]bool{r.broken, r.brokenHistories} {
		for of := range more {
			if !slices.Contains(kept, of) {
				kept = append(kept, of)
			}
		}
	}
	for of := range r.histories {
		if !slices.Contains(kept, of) {
			kept = append(kept, of)
		}
	}
	for _, of := range r.chosenKept() {
		if !slices.Contains(kept, of) {
			kept = append(kept, of)
		}
	}
	return kept, nil
}
