package records

import (
	"errors"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
)

// profileRecord is a profile as the file has it: one of the home's, or one
// under a guest.
type profileRecord struct {
	ID string `json:"id"`
	// Guest is the id of the guest it is under; without one it is the
	// home's.
	Guest   string    `json:"guest,omitzero"`
	Name    string    `json:"name"`
	Colour  int       `json:"colour"`
	Picture string    `json:"picture,omitzero"`
	Since   time.Time `json:"since"`
}

func (p profileRecord) profile() (domain.Profile, error) {
	profile, err := domain.ReadProfile(p.ID, p.Name, p.Colour, p.Picture)
	if err != nil {
		return domain.Profile{}, errors.New("a profile whose id, name, colour or picture is not what one may be")
	}
	profile.Guest, profile.Since = p.Guest, p.Since
	return profile, nil
}

func profileRecordOf(p domain.Profile) profileRecord {
	return profileRecord{ID: p.ID, Guest: p.Guest, Name: p.Name, Colour: p.Colour, Picture: p.Picture, Since: p.Since.UTC()}
}

// readProfiles holds the profiles of a file that is read to their bounds:
// each as a device may say one, under a guest that is there or the home, no
// more of them than a home or a guest has, and no two of one home or guest
// with one id or one name. A profile of a guest that is gone would be
// somebody's that nobody can take back.
func (doc document) readProfiles() error {
	guests := map[string]bool{"": true}
	for _, guest := range doc.Guests {
		guests[guest.ID] = true
	}
	of := map[string][]domain.Profile{}
	for _, record := range doc.Profiles {
		profile, err := record.profile()
		if err != nil {
			return err
		}
		if !guests[profile.Guest] {
			return errors.New("a profile under a guest there is none of")
		}
		for _, other := range of[profile.Guest] {
			if other.ID == profile.ID || domain.SameProfileName(other.Name, profile.Name) {
				return errors.New("two profiles with one id or one name")
			}
		}
		if of[profile.Guest] = append(of[profile.Guest], profile); len(of[profile.Guest]) > domain.ProfilesMost {
			return errors.New("it has too many profiles")
		}
	}
	return nil
}

// Profiles are those of the home, or those under a guest, the first kept
// first.
func (f *File) Profiles(guest string) []domain.Profile {
	f.mu.Lock()
	defer f.mu.Unlock()
	return f.profilesOf(guest)
}

func (f *File) profilesOf(guest string) []domain.Profile {
	profiles := []domain.Profile{}
	for _, record := range f.doc.Profiles {
		if record.Guest == guest {
			profile, _ := record.profile()
			profiles = append(profiles, profile)
		}
	}
	return profiles
}

// AllProfiles are everybody's, the home's first, then each guest's in the
// order they were kept.
func (f *File) AllProfiles() []domain.Profile {
	f.mu.Lock()
	defer f.mu.Unlock()
	profiles := make([]domain.Profile, 0, len(f.doc.Profiles))
	for _, record := range f.doc.Profiles {
		profile, _ := record.profile()
		profiles = append(profiles, profile)
	}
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

// KeepProfile keeps a profile, in the place of the one with its id among
// those of the same home or guest, or as one more.
func (f *File) KeepProfile(profile domain.Profile) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if profile.Guest != "" && f.guestAt(profile.Guest) < 0 {
		return domain.ErrNoSuchGuest
	}
	at, others := -1, 0
	for i, record := range f.doc.Profiles {
		if record.Guest != profile.Guest {
			continue
		}
		if record.ID == profile.ID {
			at = i
			continue
		}
		if others++; domain.SameProfileName(record.Name, profile.Name) {
			return domain.ErrProfileNameTaken
		}
	}
	if at < 0 && others >= domain.ProfilesMost {
		return domain.ErrTooManyProfiles
	}
	record := profileRecordOf(profile)
	if at >= 0 {
		// What it is called and how it is drawn changes; when it was first
		// kept does not.
		record.Since = f.doc.Profiles[at].Since
		if record == f.doc.Profiles[at] {
			return nil
		}
	}
	return f.change(func(doc *document) {
		doc.Profiles = slices.Clone(doc.Profiles)
		if at >= 0 {
			doc.Profiles[at] = record
		} else {
			doc.Profiles = append(doc.Profiles, record)
		}
	})
}

// RemoveProfile takes one out, and says whether there was one.
func (f *File) RemoveProfile(guest, id string) (bool, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	at := slices.IndexFunc(f.doc.Profiles, func(p profileRecord) bool { return p.Guest == guest && p.ID == id })
	if at < 0 {
		return false, nil
	}
	return true, f.change(func(doc *document) {
		doc.Profiles = slices.Delete(slices.Clone(doc.Profiles), at, at+1)
	})
}

// RemoveProfilesOf takes out every profile under a guest, in one step.
func (f *File) RemoveProfilesOf(guest string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	if !slices.ContainsFunc(f.doc.Profiles, func(p profileRecord) bool { return p.Guest == guest }) {
		return nil
	}
	return f.change(func(doc *document) {
		doc.Profiles = slices.DeleteFunc(slices.Clone(doc.Profiles), func(p profileRecord) bool { return p.Guest == guest })
	})
}
