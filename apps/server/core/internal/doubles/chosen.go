package doubles

import (
	"maps"
	"slices"

	"ecran.live/server/internal/domain"
)

// MyList is a profile's list, as it was last kept.
func (r *Records) MyList(guest, profile string) (domain.MyList, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	if r.brokenLists[of] {
		return domain.MyList{}, domain.ErrListUnreadable
	}
	kept := r.lists[of]
	kept.Lines = slices.Clone(kept.Lines)
	return kept, nil
}

// KeepMyList keeps a profile's list in the place of what was kept.
func (r *Records) KeepMyList(guest, profile string, list domain.MyList) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.lists == nil {
		r.lists = map[domain.StandingsOf]domain.MyList{}
	}
	list.Lines = slices.Clone(list.Lines)
	r.lists[domain.StandingsOf{Guest: guest, Profile: profile}] = list
	return nil
}

// BreakMyList makes what is kept of a profile's list unreadable, for a test.
func (r *Records) BreakMyList(guest, profile string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.brokenLists == nil {
		r.brokenLists = map[domain.StandingsOf]bool{}
	}
	r.brokenLists[domain.StandingsOf{Guest: guest, Profile: profile}] = true
}

// SetMyListAside takes what is kept of a profile's list out of the way.
func (r *Records) SetMyListAside(guest, profile string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	delete(r.brokenLists, of)
	delete(r.lists, of)
	return nil
}

// RemoveMyList takes a profile's list out.
func (r *Records) RemoveMyList(guest, profile string) error {
	return r.SetMyListAside(guest, profile)
}

// Choices are a profile's, as they were last kept.
func (r *Records) Choices(guest, profile string) (domain.Choices, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	if r.brokenChoices[of] {
		return domain.Choices{}, domain.ErrChoicesUnreadable
	}
	kept := r.choices[of]
	kept.Tracks = slices.Clone(kept.Tracks)
	return kept, nil
}

// KeepChoices keeps a profile's choices in the place of what was kept.
func (r *Records) KeepChoices(guest, profile string, choices domain.Choices) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.choices == nil {
		r.choices = map[domain.StandingsOf]domain.Choices{}
	}
	choices.Tracks = slices.Clone(choices.Tracks)
	r.choices[domain.StandingsOf{Guest: guest, Profile: profile}] = choices
	return nil
}

// BreakChoices makes what is kept of a profile's choices unreadable, for a
// test.
func (r *Records) BreakChoices(guest, profile string) {
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.brokenChoices == nil {
		r.brokenChoices = map[domain.StandingsOf]bool{}
	}
	r.brokenChoices[domain.StandingsOf{Guest: guest, Profile: profile}] = true
}

// SetChoicesAside takes what is kept of a profile's choices out of the way.
func (r *Records) SetChoicesAside(guest, profile string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	of := domain.StandingsOf{Guest: guest, Profile: profile}
	delete(r.brokenChoices, of)
	delete(r.choices, of)
	return nil
}

// RemoveChoices takes a profile's choices out.
func (r *Records) RemoveChoices(guest, profile string) error {
	return r.SetChoicesAside(guest, profile)
}

// removeChosenUnder takes out the lists and the choices kept under a guest.
// Whoever calls it holds the records.
func (r *Records) removeChosenUnder(guest string) {
	under := func(of domain.StandingsOf) bool { return of.Guest == guest }
	maps.DeleteFunc(r.lists, func(of domain.StandingsOf, _ domain.MyList) bool { return under(of) })
	maps.DeleteFunc(r.choices, func(of domain.StandingsOf, _ domain.Choices) bool { return under(of) })
	maps.DeleteFunc(r.brokenLists, func(of domain.StandingsOf, _ bool) bool { return under(of) })
	maps.DeleteFunc(r.brokenChoices, func(of domain.StandingsOf, _ bool) bool { return under(of) })
}

// chosenKept names everybody a list or choices are kept of. Whoever calls
// it holds the records.
func (r *Records) chosenKept() []domain.StandingsOf {
	var kept []domain.StandingsOf
	kept = slices.AppendSeq(kept, maps.Keys(r.lists))
	kept = slices.AppendSeq(kept, maps.Keys(r.choices))
	kept = slices.AppendSeq(kept, maps.Keys(r.brokenLists))
	kept = slices.AppendSeq(kept, maps.Keys(r.brokenChoices))
	return kept
}
