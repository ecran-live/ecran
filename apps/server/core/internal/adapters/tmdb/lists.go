package tmdb

import (
	"context"
	"errors"
	"net/url"
	"strconv"
	"strings"

	"ecran.live/server/internal/domain"
)

// TMDB's lists: what fills a shelf, and what a search finds. A line of a
// list names a title by TMDB's own number and by no id of IMDb's: that id is
// one further ask a title (IMDb), which whoever asks keeps.
//
// Every list is asked for without what is for adults alone, in so many
// words: TMDB's default is the same, and a default is not relied on. What a
// person typed into a search is in the address of that one ask, escaped, and
// in nothing else: no error here has it.

// originOfAnime is the country whose animation an anime shelf is made of.
const originOfAnime = "JP"

// genreNames are TMDB's own English names for the genres a shelf may be of,
// by the server's words for them. A genre's number is read from TMDB's list
// by this name, so that no number is written here from memory: a name TMDB
// does not list is a shelf that is not there.
var genreNames = map[string]string{
	"action": "Action", "adventure": "Adventure", "animation": "Animation", "comedy": "Comedy", "crime": "Crime",
	"documentary": "Documentary", "drama": "Drama", "family": "Family", "horror": "Horror", "mystery": "Mystery",
	"romance": "Romance", "science-fiction": "Science Fiction", "thriller": "Thriller",
	"action-adventure": "Action & Adventure", "scifi-fantasy": "Sci-Fi & Fantasy",
}

// word is TMDB's word for a kind of title.
func word(kind domain.TitleKind) (string, bool) {
	switch kind {
	case domain.Movie:
		return "movie", true
	case domain.Series:
		return "tv", true
	}
	return "", false
}

// line is one line of a list of TMDB's, a film's or a series'.
type line struct {
	ID       int64   `json:"id"`
	Title    string  `json:"title"`
	Name     string  `json:"name"`
	Released string  `json:"release_date"`
	FirstAir string  `json:"first_air_date"`
	Poster   string  `json:"poster_path"`
	Backdrop string  `json:"backdrop_path"`
	Overview string  `json:"overview"`
	Rating   float64 `json:"vote_average"`
	Votes    int     `json:"vote_count"`
	Adult    bool    `json:"adult"`
}

// list asks for a list at a path and copies its lines, each through the
// domain's bounds: a line that is no title, or is for adults alone, is left
// out.
func (s *Source) list(ctx context.Context, key string, kind domain.TitleKind, path string) ([]domain.CatalogueListed, error) {
	prefix, _ := word(kind)
	var answer struct {
		Results []line `json:"results"`
	}
	if err := s.ask(ctx, key, path, &answer); err != nil {
		if errors.Is(err, domain.ErrNoSuchTitle) {
			// A list is not a title that may be unknown: TMDB did not answer
			// as it should.
			return nil, domain.ErrCatalogueSilent
		}
		return nil, err
	}
	listed := make([]domain.CatalogueListed, 0, min(len(answer.Results), domain.CatalogueListedMost))
	for _, one := range answer.Results {
		if one.Adult || one.ID <= 0 {
			continue
		}
		name, day := one.Title, one.Released
		if kind == domain.Series {
			name, day = one.Name, one.FirstAir
		}
		_, year := domain.ReadCatalogueDay(day)
		held, is := domain.ReadCatalogueListed(domain.CatalogueListed{Kind: kind, Source: prefix + "/" + strconv.FormatInt(one.ID, 10), Name: name, Year: year,
			Poster: picture(posterSize, one.Poster), Wide: picture(wideSize, one.Backdrop), Words: one.Overview, Rating: one.Rating, Votes: one.Votes})
		if !is {
			continue
		}
		if listed = append(listed, held); len(listed) == domain.CatalogueListedMost {
			break
		}
	}
	return listed, nil
}

// Shelf is what TMDB lists for a shelf, in a language: its own lists where
// it has one (what is popular, best rated, trending this week), and what
// "discover" finds otherwise (a year, a genre, animation made in Japan).
func (s *Source) Shelf(ctx context.Context, key string, shelf domain.CatalogueShelf, language string) ([]domain.CatalogueListed, error) {
	kind, known := word(shelf.Kind)
	language, err := domain.ReadAppLanguage(language)
	if !known || err != nil {
		return nil, domain.ErrNoSuchShelf
	}
	plain := shelf.Genre == "" && !shelf.Anime
	switch {
	case shelf.Order == domain.ShelfTrending && plain:
		return s.list(ctx, key, shelf.Kind, "/3/trending/"+kind+"/week?language="+language)
	case shelf.Order == domain.ShelfPopular && plain:
		return s.list(ctx, key, shelf.Kind, "/3/"+kind+"/popular?language="+language)
	case shelf.Order == domain.ShelfTopRated && plain:
		return s.list(ctx, key, shelf.Kind, "/3/"+kind+"/top_rated?language="+language)
	}
	path := "/3/discover/" + kind + "?language=" + language + "&include_adult=false"
	switch shelf.Order {
	case domain.ShelfPopular:
		path += "&sort_by=popularity.desc"
	case domain.ShelfTopRated:
		// The best rated of what enough people voted on: a film three
		// people gave a ten is not the best.
		path += "&sort_by=vote_average.desc&vote_count.gte=" + strconv.Itoa(domain.RatingVotesLeast)
	case domain.ShelfNew:
		if shelf.Year < 1870 || shelf.Year > 2999 {
			return nil, domain.ErrNoSuchShelf
		}
		year := "primary_release_year"
		if shelf.Kind == domain.Series {
			year = "first_air_date_year"
		}
		path += "&sort_by=popularity.desc&" + year + "=" + strconv.Itoa(shelf.Year)
	default:
		return nil, domain.ErrNoSuchShelf
	}
	var genres []string
	if shelf.Anime {
		genres = append(genres, "animation")
		path += "&with_origin_country=" + originOfAnime
	}
	if shelf.Genre != "" && !(shelf.Anime && shelf.Genre == "animation") {
		genres = append(genres, shelf.Genre)
	}
	if len(genres) > 0 {
		numbers, err := s.genres(ctx, key, kind, genres)
		if err != nil {
			return nil, err
		}
		// A comma between two: of both.
		path += "&with_genres=" + strings.Join(numbers, ",")
	}
	return s.list(ctx, key, shelf.Kind, path)
}

// genres are TMDB's numbers for genres, read from its own list of a kind's
// genres by their English names. ErrNoSuchShelf where TMDB lists no such
// genre.
func (s *Source) genres(ctx context.Context, key, kind string, words []string) ([]string, error) {
	var answer struct {
		Genres []struct {
			ID   int64  `json:"id"`
			Name string `json:"name"`
		} `json:"genres"`
	}
	if err := s.ask(ctx, key, "/3/genre/"+kind+"/list?language=en", &answer); err != nil {
		if errors.Is(err, domain.ErrNoSuchTitle) {
			return nil, domain.ErrCatalogueSilent
		}
		return nil, err
	}
	numbers := make([]string, 0, len(words))
	for _, word := range words {
		name, known := genreNames[word]
		number := int64(0)
		for _, genre := range answer.Genres {
			if known && strings.EqualFold(genre.Name, name) && genre.ID > 0 {
				number = genre.ID
				break
			}
		}
		if number == 0 {
			return nil, domain.ErrNoSuchShelf
		}
		numbers = append(numbers, strconv.FormatInt(number, 10))
	}
	return numbers, nil
}

// Search is what TMDB finds of one kind for what was typed, in a language.
func (s *Source) Search(ctx context.Context, key string, kind domain.TitleKind, words, language string) ([]domain.CatalogueListed, error) {
	of, known := word(kind)
	language, err := domain.ReadAppLanguage(language)
	typed, err2 := domain.ReadSearchWords(words)
	if !known || err != nil || err2 != nil {
		return nil, domain.ErrCatalogueSilent
	}
	return s.list(ctx, key, kind, "/3/search/"+of+"?language="+language+"&include_adult=false&query="+url.QueryEscape(typed))
}

// IMDb is IMDb's id of a title TMDB listed, by the word this package made
// for it.
func (s *Source) IMDb(ctx context.Context, key, title string) (string, error) {
	kind, id, ok := source(title)
	if !ok {
		return "", domain.ErrNoSuchTitle
	}
	var ids struct {
		IMDb string `json:"imdb_id"`
	}
	if err := s.ask(ctx, key, "/3/"+kind+"/"+strconv.FormatInt(id, 10)+"/external_ids", &ids); err != nil {
		return "", err
	}
	if _, err := domain.ReadTitle(string(domain.Movie), ids.IMDb); err != nil {
		return "", domain.ErrNoSuchTitle
	}
	return ids.IMDb, nil
}
