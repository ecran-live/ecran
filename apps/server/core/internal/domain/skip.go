package domain

import "math"

// Where the parts of a version's file are that can be gone past, and where
// its credits begin: seconds from the file's beginning.

// PartKind is which part.
type PartKind string

// The parts.
const (
	Intro   PartKind = "intro"
	Recap   PartKind = "recap"
	Credits PartKind = "credits"
)

// PartKinds are every part, in the order a file has them.
var PartKinds = []PartKind{Intro, Recap, Credits}

// ReadPartKind is a part's word, and whether it is one.
func ReadPartKind(given string) (PartKind, bool) {
	for _, kind := range PartKinds {
		if string(kind) == given {
			return kind, true
		}
	}
	return "", false
}

// maxFileSeconds is the latest a part may be: a day into a file.
const maxFileSeconds = 24 * 60 * 60

// Overs are what a file's credits may be drawn over: black, from there to
// the end; or a last scene that goes on under them.
var Overs = []string{"black", "scene"}

// Part is one part of a file.
type Part struct {
	Kind PartKind
	// Start is where it begins. End is where it ends, where it is not the
	// file's end: an intro and a recap have one, the credits may not.
	Start float64
	End   *float64
	// Own: the times were found in this very file. Otherwise they are the
	// episode's, from elsewhere, and another cut of it may be off.
	Own bool
	// Agreed is how many other episodes of the season put it at the same
	// place, where that is how it was found.
	Agreed *int
	// Over is what the credits are drawn over, where it is said.
	Over string
}

// Skip is what is known of a file's parts now.
type Skip struct {
	// Parts are those found, one of each kind at the most.
	Parts []Part
	// Pending are the kinds still being looked for: asked again, they may
	// be known. A kind in neither list is not in the file.
	Pending []PartKind
}

// ReadSeconds is a moment in a file, and whether it is one.
func ReadSeconds(given float64) bool {
	return !math.IsNaN(given) && !math.IsInf(given, 0) && given >= 0 && given <= maxFileSeconds
}

// ReadOver is what credits are drawn over, and whether it is a word of it.
func ReadOver(given string) (string, bool) {
	for _, over := range Overs {
		if given == over {
			return over, true
		}
	}
	return "", false
}

// MaxAgreed bounds how many other episodes may agree.
const MaxAgreed = 1000
