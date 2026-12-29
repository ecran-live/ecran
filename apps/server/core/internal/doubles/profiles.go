package doubles

import (
	"slices"

	"ecran.live/server/internal/domain"
)

// Profiles are those of the home, or those under a guest.
func (r *Records) Profiles(guest string) []domain.Profile {
	r.mu.Lock()
	defer r.mu.Unlock()
	profiles := []domain.Profile{}
	for _, profile := range r.profiles {
		if profile.Guest == guest {
			profiles = append(profiles, profile)
		}
	}
	return profiles
}

// AllProfiles are everybody's, the home's first.
func (r *Records) AllProfiles() []domain.Profile {
	r.mu.Lock()
	defer r.mu.Unlock()
	profiles := slices.Clone(r.profiles)
	slices.SortStableFunc(profiles, func(a, b domain.Profile) int {
		switch {
		case a.Guest == "" && b.Guest != "":
			return -1
		case a.Guest != "" && b.Guest == "":
			return 1
		}
		return 0
	})
	return profiles
}

// KeepProfile keeps one, in the place of the one with its id or as one more.
func (r *Records) KeepProfile(profile domain.Profile) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	if profile.Guest != "" && r.guestAt(profile.Guest) < 0 {
		return domain.ErrNoSuchGuest
	}
	at, others := -1, 0
	for i, kept := range r.profiles {
		if kept.Guest != profile.Guest {
			continue
		}
		if kept.ID == profile.ID {
			at = i
			continue
		}
		if others++; domain.SameProfileName(kept.Name, profile.Name) {
			return domain.ErrProfileNameTaken
		}
	}
	if at < 0 {
		if others >= domain.ProfilesMost {
			return domain.ErrTooManyProfiles
		}
		r.profiles = append(r.profiles, profile)
		return nil
	}
	profile.Since = r.profiles[at].Since
	r.profiles[at] = profile
	return nil
}

// RemoveProfile takes one out, and says whether there was one.
func (r *Records) RemoveProfile(guest, id string) (bool, error) {
	r.mu.Lock()
	defer r.mu.Unlock()
	at := slices.IndexFunc(r.profiles, func(p domain.Profile) bool { return p.Guest == guest && p.ID == id })
	if at < 0 {
		return false, nil
	}
	r.profiles = slices.Delete(r.profiles, at, at+1)
	return true, nil
}

// RemoveProfilesOf takes out every profile under a guest.
func (r *Records) RemoveProfilesOf(guest string) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.profiles = slices.DeleteFunc(r.profiles, func(p domain.Profile) bool { return p.Guest == guest })
	return nil
}
