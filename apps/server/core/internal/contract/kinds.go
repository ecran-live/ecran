package contract

// What a paired device asks about what there is to play, and what it is
// answered. Every answer here is the server's own: what a plugin said is
// copied into it member by member, and nothing else is.

// Title names a film or a series by its ids. In a question about something
// to play, a series names one of its episodes too.
type Title struct {
	// Kind is "movie" or "series".
	Kind string `json:"kind"`
	IDs  IDs    `json:"ids"`
	// Season and Episode are an episode's, in the catalogue's numbering.
	Season  *int `json:"season,omitzero"`
	Episode *int `json:"episode,omitzero"`
}

// IDs are the ids a title is known by. Version 1 knows IMDb's.
type IDs struct {
	IMDb string `json:"imdb"`
}

// VersionsAsk is a device asking what there is to play of a title.
type VersionsAsk struct {
	Title Title `json:"title"`
}

// Versions is what there is to play: every plugin's that answered, in the
// order the operator named the plugins.
type Versions struct {
	Versions []Version `json:"versions"`
	// Partial: a plugin that was asked did not answer, and what it would
	// have said is not here.
	Partial bool `json:"partial"`
}

// Version is one thing there is to play.
type Version struct {
	// Play is the version's reference, which the server sealed: the device
	// hands it back to ask about this version, and nothing in it is for the
	// device to read.
	Play    Bytes    `json:"play"`
	Label   string   `json:"label"`
	Source  string   `json:"source,omitzero"`
	File    *File    `json:"file,omitzero"`
	Video   *Video   `json:"video,omitzero"`
	Audio   []string `json:"audio,omitzero"`
	Dubbed  bool     `json:"dubbed"`
	Holders *int     `json:"holders,omitzero"`
}

// File is a version's file.
type File struct {
	Name  string `json:"name,omitzero"`
	Bytes int64  `json:"bytes,omitzero"`
}

// Video is a version's picture.
type Video struct {
	Height int    `json:"height,omitzero"`
	HDR    string `json:"hdr,omitzero"`
}

// Reference names one version: what a device sends to ask where its parts
// are, and to say that it began to play.
type Reference struct {
	Play Bytes `json:"play"`
}

// Skip is what is known now of the parts of a version's file.
type Skip struct {
	Parts   []Part   `json:"parts"`
	Pending []string `json:"pending"`
}

// Part is one part of a file, in seconds from its beginning.
type Part struct {
	// Kind is "intro", "recap" or "credits".
	Kind   string   `json:"kind"`
	Start  float64  `json:"start"`
	End    *float64 `json:"end,omitzero"`
	Own    bool     `json:"own"`
	Agreed *int     `json:"agreed,omitzero"`
	// Over is what credits are drawn over: "black" or "scene".
	Over string `json:"over,omitzero"`
}

// Rows are lists of titles for an app's first screen.
type Rows struct {
	Rows    []Row `json:"rows"`
	Partial bool  `json:"partial"`
}

// Row is one list.
type Row struct {
	ID     string     `json:"id"`
	Name   string     `json:"name"`
	Titles []RowTitle `json:"titles"`
}

// RowTitle is one title of a row: its ids, and words to draw it by.
type RowTitle struct {
	Kind string `json:"kind"`
	IDs  IDs    `json:"ids"`
	Name string `json:"name,omitzero"`
	Year int    `json:"year,omitzero"`
	Here *bool  `json:"here,omitzero"`
}
