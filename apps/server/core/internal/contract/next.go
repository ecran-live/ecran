package contract

// What a paired device asks of what a press does, and what it is answered:
// what a profile has to go on with, what plays next, what it has finished.
// The server says what, and an app words it.

// Continuing is the contract's "continuing": what a profile has to go on
// with, in the order it is drawn in.
type Continuing struct {
	Lines []ContinuingLine `json:"lines"`
}

// ContinuingLine is one film or episode to go on with.
type ContinuingLine struct {
	// Title is what plays: a film, or a series and one of its episodes.
	Title Title `json:"title"`
	// Name and Year are the film's, or the series', as the catalogue says
	// them; absent where it says nothing of the title.
	Name string `json:"name,omitzero"`
	Year int    `json:"year,omitzero"`
	// Pictures are the pictures the catalogue has of the film or the
	// series: "poster", "wide", "logo".
	Pictures []string `json:"pictures"`
	// Picture: the catalogue has a picture of the episode itself. Said
	// where it is so.
	Picture bool `json:"picture,omitzero"`
	// Why is "left", "next" or "new".
	Why string `json:"why"`
	// Position and Duration are where it was left and how long it is, in
	// seconds, where Why is "left".
	Position float64 `json:"position,omitzero"`
	Duration float64 `json:"duration,omitzero"`
}

// NextAsk is the contract's "next-ask": a title, to be told what its Play
// means; with After, what follows an episode of it.
type NextAsk struct {
	Title    Title      `json:"title"`
	After    *NextAfter `json:"after,omitzero"`
	Language string     `json:"language,omitzero"`
}

// NextAfter is the episode that is asked after.
type NextAfter struct {
	Season  *int `json:"season"`
	Episode *int `json:"episode"`
}

// Next is the contract's "next": what plays, and why; no member at all
// where nothing plays.
type Next struct {
	// Why is "left", "next", "first" or "again".
	Why string `json:"why,omitzero"`
	// Season and Episode are the episode's, of a series.
	Season  *int `json:"season,omitzero"`
	Episode *int `json:"episode,omitzero"`
	// Position and Duration are where it was left and how long it is, in
	// seconds, where Why is "left".
	Position float64 `json:"position,omitzero"`
	Duration float64 `json:"duration,omitzero"`
}

// Watched is the contract's "watched": the films and series a profile has
// finished, the one finished last first.
type Watched struct {
	Titles []WatchedTitle `json:"titles"`
}

// WatchedTitle is one of them: its ids, and a name and pictures to draw it
// by.
type WatchedTitle struct {
	Kind string `json:"kind"`
	IDs  IDs    `json:"ids"`
	Name string `json:"name,omitzero"`
	Year int    `json:"year,omitzero"`
	// Pictures are the pictures the catalogue has of it.
	Pictures []string `json:"pictures"`
}
