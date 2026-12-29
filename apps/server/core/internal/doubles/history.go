package doubles

import (
	"slices"

	"ecran.live/server/internal/domain"
)

// History is a profile's, as it was last kept.
func (r *Records) History(guest, profile string) (domain.History, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	if r.brokenHistories[of] {
		return domain.History{}, domain.ErrHistoryUnreadable
	}
	return domain.History{Lines: slices.Clone(r.histories[of].Lines)}, nil
}

// KeepHistory keeps a profile's in the place of what was kept.
func (r *Records) KeepHistory(guest, profile string, history domain.History) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.histories == nil {
		r.histories = map[domain.StandingsOf]domain.History{}
	}
	r.histories[domain.StandingsOf{Guest: guest, Profile: profile}] = domain.History{Lines: slices.Clone(history.Lines)}
	r.historyWrites++
	return nil
}

// HistoryWrites is how many times a history was kept, for a test.
func (r *Records) HistoryWrites() int {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.historyWrites
}

// BreakHistory makes what is kept of a profile's history unreadable, for a
// test.
func (r *Records) BreakHistory(guest, profile string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.brokenHistories == nil {
		r.brokenHistories = map[domain.StandingsOf]bool{}
	}
	r.brokenHistories[domain.StandingsOf{Guest: guest, Profile: profile}] = true
}

// SetHistoryAside takes what is kept of a profile's history out of the way.
func (r *Records) SetHistoryAside(guest, profile string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	delete(r.brokenHistories, of)
	delete(r.histories, of)
	return nil
}

// RemoveHistory takes a profile's out.
func (r *Records) RemoveHistory(guest, profile string) error {
	return r.SetHistoryAside(guest, profile)
}
