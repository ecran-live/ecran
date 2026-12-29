package contract

// What a paired device asks of the catalogue, and what it is answered.
// Every answer here is the server's own: what the catalogue's source said
// is copied into it member by member, through the domain's bounds.

// CatalogueTitle is the contract's "title": everything the catalogue says
// of a film or a series. It holds no address: a picture is asked for by the
// title's id and the picture's word.
type CatalogueTitle struct {
	// Kind is "movie" or "series".
	Kind string `json:"kind"`
	IDs  IDs    `json:"ids"`
	Name string `json:"name"`
	// Year is the year it came out, or began; Until the year a series
	// ended.
	Year  int `json:"year,omitzero"`
	Until int `json:"until,omitzero"`
	// Words is what it is about, one paragraph.
	Words   string `json:"words,omitzero"`
	Minutes int    `json:"minutes,omitzero"`
	// Rating is the source's own, from 0 to 10 with one decimal, told only
	// where enough people voted.
	Rating    *float64 `json:"rating,omitzero"`
	Genres    []string `json:"genres,omitzero"`
	Cast      []string `json:"cast,omitzero"`
	Directors []string `json:"directors,omitzero"`
	Writers   []string `json:"writers,omitzero"`
	// Released is the day it was first shown, as 2006-01-02.
	Released  string   `json:"released,omitzero"`
	Countries []string `json:"countries,omitzero"`
	// Pictures are the pictures the catalogue has of it: "poster", "wide",
	// "logo".
	Pictures []string          `json:"pictures"`
	Seasons  []CatalogueSeason `json:"seasons,omitzero"`
}

// CatalogueSeason is one season of a series; season 0 holds the specials.
type CatalogueSeason struct {
	Number   int                `json:"number"`
	Episodes []CatalogueEpisode `json:"episodes"`
}

// CatalogueEpisode is one episode.
type CatalogueEpisode struct {
	Number  int    `json:"number"`
	Name    string `json:"name,omitzero"`
	Words   string `json:"words,omitzero"`
	Aired   string `json:"aired,omitzero"`
	Minutes int    `json:"minutes,omitzero"`
	// Picture: the catalogue has a picture of the episode.
	Picture bool `json:"picture"`
}

// Shelves is the contract's "shelves": which shelves a page of an app has,
// top to bottom. A shelf is a row of the catalogue's to browse; an app words
// its heading, by what the shelf is.
type Shelves struct {
	Shelves []ShelfNamed `json:"shelves"`
}

// ShelfNamed is one shelf of a page: its id, which its titles are asked for
// by, and what it is.
type ShelfNamed struct {
	ID string `json:"id"`
	// Kind is "movie" or "series": what the shelf's titles are.
	Kind string `json:"kind"`
	// Order is "popular", "top-rated", "new" or "trending".
	Order string `json:"order"`
	// Genre is the server's word for the one genre the shelf is of.
	Genre string `json:"genre,omitzero"`
	// Anime: animation made in Japan alone.
	Anime bool `json:"anime,omitzero"`
	// Year is the year of a shelf of what is new.
	Year int `json:"year,omitzero"`
}

// Shelf is the contract's "shelf": one shelf's titles, in its order.
type Shelf struct {
	ID     string       `json:"id"`
	Titles []ShelfTitle `json:"titles"`
}

// ShelfTitle is one title of a shelf, or of what a search found: its ids,
// and words to draw it by. It holds no address: a picture is asked for by
// the title's id and the picture's word.
type ShelfTitle struct {
	Kind  string `json:"kind"`
	IDs   IDs    `json:"ids"`
	Name  string `json:"name"`
	Year  int    `json:"year,omitzero"`
	Words string `json:"words,omitzero"`
	// Rating is told only where enough people voted.
	Rating *float64 `json:"rating,omitzero"`
	// Pictures are the pictures the catalogue has of it: "poster", "wide".
	Pictures []string `json:"pictures"`
}

// SearchAsk is the contract's "search-ask": what somebody typed, and the
// language the app speaks.
type SearchAsk struct {
	Words    string `json:"words"`
	Language string `json:"language,omitzero"`
}

// Search is the contract's "search": what the catalogue found, the series
// and the films each in the catalogue's order.
type Search struct {
	Series []ShelfTitle `json:"series"`
	Movies []ShelfTitle `json:"movies"`
}
