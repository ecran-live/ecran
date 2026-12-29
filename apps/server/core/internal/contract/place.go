package contract

// Place is where a film or an episode stands for a profile, as a device
// says it and as a device is told it: left at a second of its length,
// watched, or forgotten. It carries ids and numbers, and no name of
// anything.
type Place struct {
	// Title is the film, or the series and one of its episodes.
	Title Title `json:"title"`
	// State is "left", "watched" or "forgotten".
	State string `json:"state"`
	// Position is where it stands, in seconds, where it was left.
	Position float64 `json:"position,omitzero"`
	// Duration is how long it is, in seconds: said where it was left, and
	// where it was watched if the device knows.
	Duration float64 `json:"duration,omitzero"`
	// Ago is how long ago it was so, in seconds. It is always said: a
	// place without it is not one. No moment of any clock is said: a
	// server writes when it was by its own, and a device by its own.
	Ago *int64 `json:"ago"`
	// Here is said by a device alone, of a place its own play left: it
	// plays the film itself. A server makes a line of the profile's history
	// of it, and never says it. It is said where it is so and not at all
	// otherwise: one that says it is not so is no place.
	Here *bool `json:"here,omitzero"`
}

// PlacesTold is a device saying where films and episodes stand for a
// profile.
type PlacesTold struct {
	Places []Place `json:"places"`
}

// Places is what a device is told of a profile's places: those that changed
// since the mark it said, the first changed first, and the mark to say next
// time.
type Places struct {
	Places []Place `json:"places"`
	// Mark is the server's own word for where the device now stands: the
	// device says it back as it came.
	Mark string `json:"mark"`
	// Whole: the mark the device said was none this server knows, and
	// these are all the places there are. The device says back what it has
	// that is later.
	Whole bool `json:"whole,omitzero"`
}
