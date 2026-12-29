package contract

// HistoryLine is one play of a film or an episode by a profile, as a device
// is told it: what it was, how far it went, how long ago it began, and
// which device it was on. It carries ids and numbers and no name of a
// title.
type HistoryLine struct {
	// ID is the server's own word for the line: said back to have it
	// forgotten.
	ID string `json:"id"`
	// Title is the film, or the series and one of its episodes.
	Title Title `json:"title"`
	// State is "left" or "watched".
	State string `json:"state"`
	// Position is where the play was left, in seconds.
	Position float64 `json:"position,omitzero"`
	// Duration is how long it is, in seconds: said where it was left, and
	// where it was watched if the device knew.
	Duration float64 `json:"duration,omitzero"`
	// Ago is how long ago the play began, in seconds. No moment of any
	// clock is said.
	Ago *int64 `json:"ago"`
	// Device is the device it was on, as it is called today; not said of
	// one that is no longer paired.
	Device *HistoryDevice `json:"device,omitzero"`
	// Here: it was on the device that asks.
	Here bool `json:"here,omitzero"`
}

// HistoryDevice is what a line says of the device it was on.
type HistoryDevice struct {
	// Name is the name the device gave itself.
	Name string `json:"name"`
	// Platform is the word it gave for what it runs.
	Platform string `json:"platform,omitzero"`
}

// History is a page of a profile's history: its plays, the one that began
// last first.
type History struct {
	Lines []HistoryLine `json:"lines"`
	// More is the mark to ask for the lines before these with; not said
	// where these are the last.
	More string `json:"more,omitzero"`
}
