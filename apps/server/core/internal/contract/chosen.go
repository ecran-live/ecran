package contract

// What a paired device says and is told of a profile's list ("My List") and
// of what a profile chose: the contract's kinds "list-line", "list",
// "list-told", "choices" and "choices-told". Each carries ids and no name
// of a title.

// ListLine is one film or series of a profile's list: that it is on the
// list, or was taken off it, and how long ago.
type ListLine struct {
	// Title is the film or the series, whole: it names no episode.
	Title Title `json:"title"`
	// State is "on" or "off".
	State string `json:"state"`
	// Ago is how long ago it was so, in seconds. It is always said, and no
	// moment of any clock is.
	Ago *int64 `json:"ago"`
}

// ListTold is a device saying what was put on a profile's list, or taken
// off it.
type ListTold struct {
	Lines []ListLine `json:"lines"`
}

// List is what a device is told of a profile's list: the lines that changed
// since the mark it said, the first changed first, and the mark to say next
// time.
type List struct {
	Lines []ListLine `json:"lines"`
	// Mark is the server's own word for where the device now stands: the
	// device says it back as it came.
	Mark string `json:"mark"`
	// Whole: the mark the device said was none this server knows, and
	// these are all the lines there are.
	Whole bool `json:"whole,omitzero"`
}

// SubtitlesChoice is which subtitles are on by themselves: those of a
// language, or none.
type SubtitlesChoice struct {
	Language *string `json:"language,omitzero"`
	// Off is said where there are none, and not at all otherwise.
	Off *bool  `json:"off,omitzero"`
	Ago *int64 `json:"ago"`
}

// LookChoice is how the subtitles are drawn.
type LookChoice struct {
	// Size is "small", "medium" or "large".
	Size       string `json:"size"`
	Background *bool  `json:"background"`
	Ago        *int64 `json:"ago"`
}

// IntrosChoice is whether intros are gone past by themselves.
type IntrosChoice struct {
	Skip *bool  `json:"skip"`
	Ago  *int64 `json:"ago"`
}

// Cleared says that what was chosen for a profile's titles was cleared: the
// tracks chosen before then are forgotten. It names no title.
type Cleared struct {
	Ago *int64 `json:"ago"`
}

// TrackWish is a track somebody chose, in words that find its like in
// another file. Each member is said where there is something to say.
type TrackWish struct {
	Language *string `json:"language,omitzero"`
	// Name is the track's own name, as the file says it: somebody else's
	// text.
	Name     *string `json:"name,omitzero"`
	Channels *int    `json:"channels,omitzero"`
	// Forced, Sounds and Off are subtitles', each said where it is so and
	// not at all otherwise.
	Forced *bool `json:"forced,omitzero"`
	Sounds *bool `json:"sounds,omitzero"`
	Off    *bool `json:"off,omitzero"`
}

// TrackChoice is what somebody chose to hear and to read for a film, or for
// a series and so for each of its episodes.
type TrackChoice struct {
	IDs       IDs        `json:"ids"`
	Audio     *TrackWish `json:"audio,omitzero"`
	Subtitles *TrackWish `json:"subtitles,omitzero"`
	Ago       *int64     `json:"ago"`
}

// ChoicesTold is a device saying what somebody chose on it.
type ChoicesTold struct {
	Subtitles *SubtitlesChoice `json:"subtitles,omitzero"`
	Look      *LookChoice      `json:"look,omitzero"`
	Intros    *IntrosChoice    `json:"intros,omitzero"`
	Cleared   *Cleared         `json:"cleared,omitzero"`
	Tracks    []TrackChoice    `json:"tracks,omitzero"`
}

// Choices is what a device is told of what a profile chose: what changed
// since the mark it said, and the mark to say next time.
type Choices struct {
	Subtitles *SubtitlesChoice `json:"subtitles,omitzero"`
	Look      *LookChoice      `json:"look,omitzero"`
	Intros    *IntrosChoice    `json:"intros,omitzero"`
	Cleared   *Cleared         `json:"cleared,omitzero"`
	// Tracks are what was chosen a title, the first changed first: always
	// said, and empty where none changed.
	Tracks []TrackChoice `json:"tracks"`
	Mark   string        `json:"mark"`
	// Whole: the mark the device said was none this server knows, and this
	// is everything there is.
	Whole bool `json:"whole,omitzero"`
}
