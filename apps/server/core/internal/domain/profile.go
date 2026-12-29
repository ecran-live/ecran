package domain

import (
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// A profile is somebody who watches: one of the home's people, or one under
// a guest. A device makes it, and every device of the same home, or of the
// same guest, is shown it. The server keeps of it what a device needs to
// draw it and nothing a device did not say: an id of the device's own
// making, a name, which colour and which picture.

const (
	// ProfilesMost is how many profiles the home has, and how many each
	// guest has under them: a row of cards that fits a television's screen.
	ProfilesMost = 6
	// ProfileNameMaxCharacters is the most a profile's name has. An app
	// keeps a name to half as many as a person counts them: a letter with
	// its marks, or a picture made of several parts, is more than one here.
	ProfileNameMaxCharacters = 40
	// ProfileColours is how many colours a profile's picture may have: a
	// colour is said by its number, from 0.
	ProfileColours = 6
	// profileIDMaxBytes is the most an id of a device's making has. The
	// first profile of every device has the same one, and any other a
	// random one written in 36 characters.
	profileIDMaxBytes = 36
	// profilePictureMaxBytes is the most the name of a picture has.
	profilePictureMaxBytes = 32

	// ProfileChanges is how many changes to their profiles a guest's devices
	// may make in a row, and ProfileChangeEvery how soon each of them is
	// given back: every change is a write of the records, and a guest
	// without a bound would have the server write without end.
	ProfileChanges     = 30
	ProfileChangeEvery = 20 * time.Second

	// KeptAfterLastDay is how long what is kept of a guest stays once their
	// last day has ended: the owner may give them another day, and they
	// find what they left. Past it, it goes by itself.
	KeptAfterLastDay = 30 * 24 * time.Hour
	// KeptLookedAtEvery is how often the server looks for what has stayed
	// its time.
	KeptLookedAtEvery = time.Hour
)

// Profile is one of them.
type Profile struct {
	// ID is what the profile is known by among those of the same home, or
	// of the same guest. A device made it; it is not secret.
	ID string
	// Guest is the id of the guest it is under, or nothing: the home's.
	Guest string
	// Name is what its people call it.
	Name string
	// Colour is which of an app's colours its picture has, from 0.
	Colour int
	// Picture names which of an app's pictures it has, or nothing: an app
	// that does not know the name draws the name's first letter.
	Picture string
	// Since is when it was first kept.
	Since time.Time
}

// ReadProfileID is the id of a profile as a device says it: a few letters
// and digits of the device's own choosing, and nothing else.
func ReadProfileID(id string) (string, error) {
	if id == "" || len(id) > profileIDMaxBytes || strings.Trim(id, idLetters) != "" {
		return "", ErrNotAProfile
	}
	return id, nil
}

// ReadProfile holds what a device said of a profile to its bounds.
func ReadProfile(id, name string, colour int, picture string) (Profile, error) {
	if _, err := ReadProfileID(id); err != nil {
		return Profile{}, err
	}
	if name != strings.TrimSpace(name) || name == "" || !utf8.ValidString(name) || utf8.RuneCountInString(name) > ProfileNameMaxCharacters {
		return Profile{}, ErrNotAProfile
	}
	for _, r := range name {
		// What joins the parts of a picture into one is in a name that
		// has such a picture, and is drawn as nothing by itself.
		if !unicode.IsPrint(r) && r != joiner {
			return Profile{}, ErrNotAProfile
		}
	}
	if colour < 0 || colour >= ProfileColours {
		return Profile{}, ErrNotAProfile
	}
	if len(picture) > profilePictureMaxBytes {
		return Profile{}, ErrNotAProfile
	}
	for i, r := range picture {
		small := r >= 'a' && r <= 'z'
		if !small && (i == 0 || (r != '-' && (r < '0' || r > '9'))) {
			return Profile{}, ErrNotAProfile
		}
	}
	return Profile{ID: id, Name: name, Colour: colour, Picture: picture}, nil
}

// joiner is the character that joins the parts of a picture written in
// text into one.
const joiner = '\u200d'

// idLetters are what an id is written with.
const idLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

// SameProfileName says whether two names are one to the people who use
// them: capitals are not told apart.
func SameProfileName(a, b string) bool { return strings.EqualFold(a, b) }

// KeptNoLonger says whether what is kept of a guest has stayed its time
// after their last day.
func (g Guest) KeptNoLonger(now time.Time) bool {
	return !now.Before(g.Until.Add(KeptAfterLastDay))
}

// KeptUntil is the day what is kept of a guest goes by itself once their
// last day has ended, where the server is.
func (g Guest) KeptUntil(where *time.Location) string {
	return g.Until.Add(KeptAfterLastDay).In(where).Format(time.DateOnly)
}

// ProfileRecords is where the profiles are kept, beside the guests.
type ProfileRecords interface {
	// Profiles are those of the home, where guest is nothing, or those
	// under a guest, the first kept first.
	Profiles(guest string) []Profile
	// AllProfiles are everybody's, the home's first.
	AllProfiles() []Profile
	// KeepProfile keeps a profile: in the place of the one with its id
	// among those of the same home or guest, whose first moment stays, or
	// as one more. It answers ErrTooManyProfiles at ProfilesMost,
	// ErrProfileNameTaken where another of them has the name, and
	// ErrNoSuchGuest for one under a guest there is none of.
	KeepProfile(Profile) error
	// RemoveProfile takes one out, and says whether there was one.
	RemoveProfile(guest, id string) (bool, error)
	// RemoveProfilesOf takes out every profile under a guest, in one step.
	RemoveProfilesOf(guest string) error
}
