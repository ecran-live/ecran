package domain

import (
	"errors"
	"fmt"
	"math"
	"strings"
	"time"
	"unicode/utf8"
)

// A shelf is a row of the catalogue's to browse: what is popular, new, best
// rated or trending, of films or of series, of one genre or of anime. The
// server says which shelves a page of an app has and what each is; an app
// words a shelf's heading and draws it. A shelf's titles are the source's
// list, each known by IMDb's id before a device is told of it: everything
// the server keeps of a title is by that id.
//
// A row is another thing: the server's own, of its collection and of its
// plugins.
//
// A search is what the source finds for what a person typed. What was typed
// is sent to the source, held in memory with its answer for a while, and
// written nowhere.

const (
	// CatalogueListedMost is how many titles of a list of the source's are
	// taken: its first page.
	CatalogueListedMost = 20
	// CatalogueShelfMost is the most titles a shelf holds, as it is kept
	// and as it is read back.
	CatalogueShelfMost = 40
	// CatalogueShelvesMost is the most shelves a page has.
	CatalogueShelvesMost = 40

	// SearchWordsLeast and SearchWordsMost bound what is typed into a
	// search, in characters: fewer are sent to nobody.
	SearchWordsLeast = 2
	SearchWordsMost  = 100
	// CatalogueSearchHeld is how long a search's answer is held in memory,
	// so that the same letters typed again ask the source nothing, and
	// CatalogueSearchesHeld how many answers are held at the most.
	CatalogueSearchHeld   = time.Hour
	CatalogueSearchesHeld = 200
)

var (
	// ErrNoSuchShelf: the catalogue has no shelf by that id, or no page by
	// that name, or its source has nothing to fill it with.
	ErrNoSuchShelf = errors.New("the catalogue has no such shelf")
	// ErrNotSearchWords: what was typed is nothing a search is made of.
	ErrNotSearchWords = fmt.Errorf("a search is one line of %d to %d characters", SearchWordsLeast, SearchWordsMost)
)

// ShelfOrder is how a shelf's titles are ranked.
type ShelfOrder string

// The orders of a shelf.
const (
	// ShelfPopular: what people look at, by the source's own count.
	ShelfPopular ShelfOrder = "popular"
	// ShelfTopRated: the source's best rated.
	ShelfTopRated ShelfOrder = "top-rated"
	// ShelfNew: first shown in the year the server is in.
	ShelfNew ShelfOrder = "new"
	// ShelfTrending: what people looked at this week.
	ShelfTrending ShelfOrder = "trending"
)

// The pages of an app that have shelves.
const (
	PageHome   = "home"
	PageSeries = "series"
	PageMovies = "movies"
	PageAnime  = "anime"
)

// CatalogueShelf is one shelf: its id, which is the server's own word, and
// what it is.
type CatalogueShelf struct {
	ID    string
	Kind  TitleKind
	Order ShelfOrder
	// Genre is one of the server's words for a genre, or nothing.
	Genre string
	// Anime: animation made in Japan alone.
	Anime bool
	// Year is the year of a shelf of what is new; 0 otherwise.
	Year int
}

// The genres a shelf is of, in the server's own words: a film's and a
// series' are not the same, since the source files them apart.
var (
	seriesGenres      = []string{"comedy", "drama", "crime", "scifi-fantasy", "action-adventure", "animation", "mystery", "documentary", "family"}
	movieGenres       = []string{"action", "comedy", "drama", "thriller", "science-fiction", "adventure", "animation", "horror", "romance", "documentary", "family"}
	animeSeriesGenres = []string{"action-adventure", "scifi-fantasy", "comedy", "drama", "mystery"}
)

func shelfOf(kind TitleKind, order ShelfOrder, genre string, anime bool, year int) CatalogueShelf {
	id := "series"
	if kind == Movie {
		id = "movies"
	}
	if anime {
		id = "anime-" + id
	}
	if genre != "" {
		id += "-genre-" + genre
	} else {
		id += "-" + string(order)
	}
	if order != ShelfNew {
		year = 0
	}
	return CatalogueShelf{ID: id, Kind: kind, Order: order, Genre: genre, Anime: anime, Year: year}
}

// CataloguePage is the shelves of a page of an app, top to bottom, in the
// year handed in. ErrNoSuchShelf for a page the server knows none by.
func CataloguePage(page string, year int) ([]CatalogueShelf, error) {
	var shelves []CatalogueShelf
	ranked := func(kind TitleKind, genres []string) {
		shelves = append(shelves, shelfOf(kind, ShelfPopular, "", false, year), shelfOf(kind, ShelfNew, "", false, year), shelfOf(kind, ShelfTopRated, "", false, year))
		for _, genre := range genres {
			shelves = append(shelves, shelfOf(kind, ShelfPopular, genre, false, year))
		}
	}
	switch page {
	case PageHome:
		shelves = []CatalogueShelf{shelfOf(Series, ShelfTrending, "", false, year), shelfOf(Movie, ShelfTrending, "", false, year)}
	case PageSeries:
		ranked(Series, seriesGenres)
	case PageMovies:
		ranked(Movie, movieGenres)
	case PageAnime:
		shelves = []CatalogueShelf{shelfOf(Series, ShelfPopular, "", true, year), shelfOf(Movie, ShelfPopular, "", true, year),
			shelfOf(Series, ShelfTopRated, "", true, year), shelfOf(Movie, ShelfTopRated, "", true, year)}
		for _, genre := range animeSeriesGenres {
			shelves = append(shelves, shelfOf(Series, ShelfPopular, genre, true, year))
		}
	default:
		return nil, ErrNoSuchShelf
	}
	return shelves, nil
}

// CataloguePages are the pages that have shelves.
func CataloguePages() []string { return []string{PageHome, PageSeries, PageMovies, PageAnime} }

// ReadCatalogueShelf is a shelf by the id a device names it by: one of the
// shelves of a page, and nothing else. A device's word is so never a file's
// name nor part of an address: the id that goes on is the server's own.
func ReadCatalogueShelf(id string, year int) (CatalogueShelf, error) {
	for _, page := range CataloguePages() {
		shelves, _ := CataloguePage(page, year)
		for _, shelf := range shelves {
			if shelf.ID == id {
				return shelf, nil
			}
		}
	}
	return CatalogueShelf{}, ErrNoSuchShelf
}

// CatalogueListed is one title of a list of the source's, or of what it
// found for a search: known by the source's own word, and by no id of
// IMDb's yet.
type CatalogueListed struct {
	Kind TitleKind
	// Source is the source's own word for the title.
	Source string
	Name   string
	Year   int
	// Poster and Wide are the source's words for its two pictures.
	Poster, Wide string
	Words        string
	Rating       float64
	Votes        int
}

// ReadCatalogueListed holds a line of a list of the source's to this
// package's bounds; false for one that is no title: no kind, no word of the
// source's, no name.
func ReadCatalogueListed(said CatalogueListed) (CatalogueListed, bool) {
	name, named := ReadLine(said.Name, CatalogueNameMost)
	source := ReadCatalogueReference(said.Source)
	if (said.Kind != Movie && said.Kind != Series) || !named || source == "" {
		return CatalogueListed{}, false
	}
	listed := CatalogueListed{Kind: said.Kind, Source: source, Name: name, Poster: ReadCatalogueReference(said.Poster), Wide: ReadCatalogueReference(said.Wide),
		Words: ReadCatalogueWords(said.Words, CatalogueWordsMost)}
	if said.Year >= 1870 && said.Year <= 2999 {
		listed.Year = said.Year
	}
	if said.Rating > 0 && said.Rating <= 10 && said.Votes > 0 {
		listed.Rating, listed.Votes = said.Rating, said.Votes
	}
	return listed, true
}

// Found is the listed title as one that was found by IMDb's id, once that id
// is known: what its pictures are asked for by.
func (l CatalogueListed) Found(imdb string) (CatalogueFound, error) {
	return ReadCatalogueFound(CatalogueFound{Title: Title{Kind: l.Kind, IMDb: imdb}, Source: l.Source, Name: l.Name, Year: l.Year, Poster: l.Poster, Wide: l.Wide})
}

// ShelfTitle is one title of a shelf, or of a search's answer, as a device
// is told of it: by IMDb's id, with words to draw it by. It holds no word of
// the source's: that there is a picture, and not what the source calls it.
type ShelfTitle struct {
	Title
	Name string
	// Year is the year it came out, or began; 0 where none is said.
	Year  int
	Words string
	// Rating is the source's own, told only where Votes is RatingVotesLeast
	// or more.
	Rating float64
	Votes  int
	// Poster and Wide say that the catalogue has that picture of it.
	Poster, Wide bool
}

// Rated says the rating as it is told, and whether it is: as a title's.
func (t ShelfTitle) Rated() (float64, bool) {
	if t.Votes < RatingVotesLeast || t.Rating <= 0 || t.Rating > 10 {
		return 0, false
	}
	return math.Round(t.Rating*10) / 10, true
}

// ShelfTitleOf is a listed title as a device is told of it, by the id of
// IMDb's it was learnt to have.
func ShelfTitleOf(listed CatalogueListed, imdb string) (ShelfTitle, bool) {
	return ReadShelfTitle(ShelfTitle{Title: Title{Kind: listed.Kind, IMDb: imdb}, Name: listed.Name, Year: listed.Year, Words: listed.Words,
		Rating: listed.Rating, Votes: listed.Votes, Poster: listed.Poster != "", Wide: listed.Wide != ""})
}

// ReadShelfTitle holds a shelf's title to this package's bounds, as it is
// made and again as it is read back from the copy; false for one that is
// none.
func ReadShelfTitle(said ShelfTitle) (ShelfTitle, bool) {
	title, err := ReadTitle(string(said.Kind), said.IMDb)
	name, named := ReadLine(said.Name, CatalogueNameMost)
	if err != nil || !named {
		return ShelfTitle{}, false
	}
	held := ShelfTitle{Title: title, Name: name, Words: ReadCatalogueWords(said.Words, CatalogueWordsMost), Poster: said.Poster, Wide: said.Wide}
	if said.Year >= 1870 && said.Year <= 2999 {
		held.Year = said.Year
	}
	if said.Rating > 0 && said.Rating <= 10 && said.Votes > 0 {
		held.Rating, held.Votes = said.Rating, said.Votes
	}
	return held, true
}

// ReadShelfTitles holds a shelf's titles: each to its bounds, the ones that
// are none left out, a title said twice said once, and no more than most.
func ReadShelfTitles(said []ShelfTitle, most int) []ShelfTitle {
	titles := make([]ShelfTitle, 0, min(len(said), most))
	seen := map[Title]bool{}
	for _, one := range said {
		held, is := ReadShelfTitle(one)
		if !is || seen[held.Title] {
			continue
		}
		seen[held.Title] = true
		if titles = append(titles, held); len(titles) == most {
			break
		}
	}
	return titles
}

// CatalogueSearch is what the catalogue found for what was typed.
type CatalogueSearch struct {
	Series, Movies []ShelfTitle
}

// ReadSearchWords is what a person typed into a search, as it is sent on:
// one line of what is drawn, trimmed, of a length. Longer is refused and not
// cut: half of what was typed is another search.
func ReadSearchWords(given string) (string, error) {
	words, ok := ReadLine(given, SearchWordsMost+1)
	if !ok {
		return "", ErrNotSearchWords
	}
	if count := utf8.RuneCountInString(words); count < SearchWordsLeast || count > SearchWordsMost {
		return "", ErrNotSearchWords
	}
	return words, nil
}

// SearchHeldAs is what a search's answer is held under, in memory: the
// language and what was typed, small letters as capitals, since the source
// finds the same for both.
func SearchHeldAs(words, language string) string {
	return language + "\x00" + strings.ToLower(words)
}
