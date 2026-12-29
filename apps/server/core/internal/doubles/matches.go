package doubles

import (
	"slices"

	"ecran.live/server/internal/domain"
)

// Matches are the ids the owner typed, the first typed first.
func (r *Records) Matches() []domain.Match {
	r.mu.Lock()
	defer r.mu.Unlock()
	return slices.Clone(r.matches)
}

// KeepMatch keeps one, in the place of one for the same folder and path.
func (r *Records) KeepMatch(m domain.Match) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.matches, func(o domain.Match) bool { return o.Folder == m.Folder && o.Path == m.Path })
	if at >= 0 {
		r.matches[at] = m
		return nil
	}
	if len(r.matches) >= domain.MaxMatches {
		return domain.ErrTooManyMatches
	}
	r.matches = append(r.matches, m)
	return nil
}

// ForgetMatch takes one out.
func (r *Records) ForgetMatch(folder, path string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.matches, func(o domain.Match) bool { return o.Folder == folder && o.Path == path })
	if at < 0 {
		return domain.ErrNoSuchMatch
	}
	r.matches = slices.Delete(r.matches, at, at+1)
	return nil
}
