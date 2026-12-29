// Package tmdb is the catalogue's source: TMDB (The Movie Database), asked
// with the key the server's owner got there. It is the one place of the
// server that names TMDB's hosts, its paths and the shapes of its answers.
//
// It asks through the port for the internet, and so through everything a
// fetch is held to. The key is handed to that port for one host, the API's,
// and is in no address; the pictures' host is asked without it. What TMDB
// says is somebody else's text: every answer is copied member by member
// into the domain's types, through the domain's bounds, and nothing of an
// answer leaves this package otherwise. What goes wrong is said in one of
// the domain's sentences: no error here carries a byte of TMDB's.
package tmdb

import (
	"cmp"
	"context"
	"encoding/json"
	"errors"
	"slices"
	"strconv"
	"strings"
	"sync"

	"ecran.live/server/internal/domain"
)

const (
	// apiHost answers the words, with the key; pictureHost the pictures,
	// without one.
	apiHost     = "api.themoviedb.org"
	pictureHost = "image.tmdb.org"

	// The size each picture is asked at: one a kind, so that a picture is
	// kept once.
	posterSize = "w500"
	wideSize   = "w1280"
	logoSize   = "w500"
	stillSize  = "w300"

	// seasonsAtOnce is how many of a series' seasons are asked for at once.
	seasonsAtOnce = 4
)

// Source is TMDB behind the catalogue's seam.
type Source struct {
	internet domain.KeyedInternet
}

// The source is the domain's port for where the catalogue comes from.
var _ domain.CatalogueSource = (*Source)(nil)

// New is TMDB, asked through this internet.
func New(internet domain.KeyedInternet) *Source { return &Source{internet: internet} }

// Name is what TMDB asks to be called.
func (s *Source) Name() string { return "TMDB" }

// Hosts are the two hosts the source asks, for the docs' and a test's sake.
func Hosts() []string { return []string{apiHost, pictureHost} }

// ask is one question of the API's, with the key, read as JSON into answer.
func (s *Source) ask(ctx context.Context, key, path string, answer any) error {
	fetched, err := s.internet.FetchWithKey(ctx, []string{apiHost}, "https://"+apiHost+path, key)
	if err != nil {
		return domain.ErrCatalogueSilent
	}
	switch fetched.Status {
	case 200:
	case 401, 403:
		return domain.ErrCatalogueKeyRefused
	case 404:
		return domain.ErrNoSuchTitle
	default:
		return domain.ErrCatalogueSilent
	}
	if json.Unmarshal(fetched.Body, answer) != nil {
		return domain.ErrCatalogueSilent
	}
	return nil
}

// Answers asks for the API's configuration, which every key may read.
func (s *Source) Answers(ctx context.Context, key string) error {
	var configuration struct {
		Images struct {
			Base string `json:"secure_base_url"`
		} `json:"images"`
	}
	if err := s.ask(ctx, key, "/3/configuration", &configuration); err != nil {
		if errors.Is(err, domain.ErrNoSuchTitle) {
			return domain.ErrCatalogueSilent
		}
		return err
	}
	return nil
}

// found is one line of what "find" answers.
type found struct {
	ID       int64  `json:"id"`
	Title    string `json:"title"`
	Name     string `json:"name"`
	Released string `json:"release_date"`
	FirstAir string `json:"first_air_date"`
	Poster   string `json:"poster_path"`
	Backdrop string `json:"backdrop_path"`
}

// Found is a title by IMDb's id. An id TMDB knows as a film and as a series
// is the film.
func (s *Source) Found(ctx context.Context, key, imdb string) (domain.CatalogueFound, error) {
	if _, err := domain.ReadTitle(string(domain.Movie), imdb); err != nil {
		return domain.CatalogueFound{}, domain.ErrNoSuchTitle
	}
	var answer struct {
		Movies []found `json:"movie_results"`
		Series []found `json:"tv_results"`
	}
	if err := s.ask(ctx, key, "/3/find/"+imdb+"?external_source=imdb_id", &answer); err != nil {
		return domain.CatalogueFound{}, err
	}
	switch {
	case len(answer.Movies) > 0 && answer.Movies[0].ID > 0:
		one := answer.Movies[0]
		_, year := domain.ReadCatalogueDay(one.Released)
		return domain.ReadCatalogueFound(domain.CatalogueFound{Title: domain.Title{Kind: domain.Movie, IMDb: imdb},
			Source: "movie/" + strconv.FormatInt(one.ID, 10), Name: one.Title, Year: year,
			Poster: picture(posterSize, one.Poster), Wide: picture(wideSize, one.Backdrop)})
	case len(answer.Series) > 0 && answer.Series[0].ID > 0:
		one := answer.Series[0]
		_, year := domain.ReadCatalogueDay(one.FirstAir)
		return domain.ReadCatalogueFound(domain.CatalogueFound{Title: domain.Title{Kind: domain.Series, IMDb: imdb},
			Source: "tv/" + strconv.FormatInt(one.ID, 10), Name: one.Name, Year: year,
			Poster: picture(posterSize, one.Poster), Wide: picture(wideSize, one.Backdrop)})
	}
	return domain.CatalogueFound{}, domain.ErrNoSuchTitle
}

// picture is the source's word for a picture: the size it is asked at and
// TMDB's path of its file, where that is a path of a JPEG, a PNG or a WebP
// in the letters TMDB names a file with. Nothing otherwise: a drawing (SVG)
// is no picture a device is handed.
func picture(size, path string) string {
	name, found := strings.CutPrefix(path, "/")
	if !found || len(name) > 96 {
		return ""
	}
	stem, kind, dotted := strings.Cut(name, ".")
	if !dotted || stem == "" || (kind != "jpg" && kind != "jpeg" && kind != "png" && kind != "webp") {
		return ""
	}
	for _, b := range []byte(stem) {
		switch {
		case b >= 'a' && b <= 'z', b >= 'A' && b <= 'Z', b >= '0' && b <= '9', b == '_', b == '-':
		default:
			return ""
		}
	}
	return size + "/" + name
}

// source reads the source's own word for a title back: "movie/550".
func source(word string) (kind string, id int64, ok bool) {
	kind, number, cut := strings.Cut(word, "/")
	id, err := strconv.ParseInt(number, 10, 64)
	return kind, id, cut && err == nil && id > 0 && (kind == "movie" || kind == "tv")
}

// named is a thing with a name, as TMDB lists genres and countries.
type named struct {
	Name string `json:"name"`
}

func names(list []named) []string {
	said := make([]string, 0, len(list))
	for _, one := range list {
		said = append(said, one.Name)
	}
	return said
}

// cast is one of a title's cast, and where TMDB lists them.
type cast struct {
	Name  string `json:"name"`
	Order int    `json:"order"`
}

// details is what TMDB says of a film or of a series, with its credits and
// its images appended.
type details struct {
	Title     string  `json:"title"`
	Name      string  `json:"name"`
	Overview  string  `json:"overview"`
	Runtime   int     `json:"runtime"`
	Runtimes  []int   `json:"episode_run_time"`
	Rating    float64 `json:"vote_average"`
	Votes     int     `json:"vote_count"`
	Genres    []named `json:"genres"`
	Countries []named `json:"production_countries"`
	Released  string  `json:"release_date"`
	FirstAir  string  `json:"first_air_date"`
	LastAir   string  `json:"last_air_date"`
	Going     bool    `json:"in_production"`
	Creators  []named `json:"created_by"`
	Seasons   []struct {
		Number int `json:"season_number"`
	} `json:"seasons"`
	Credits struct {
		Cast []cast `json:"cast"`
		Crew []struct {
			Name       string `json:"name"`
			Job        string `json:"job"`
			Department string `json:"department"`
		} `json:"crew"`
	} `json:"credits"`
	Images struct {
		Logos []struct {
			Language string  `json:"iso_639_1"`
			Path     string  `json:"file_path"`
			Rating   float64 `json:"vote_average"`
		} `json:"logos"`
	} `json:"images"`
}

// Title is everything TMDB says of a title it found, in a language.
func (s *Source) Title(ctx context.Context, key string, title domain.CatalogueFound, language string) (domain.CatalogueTitle, error) {
	kind, id, ok := source(title.Source)
	language, err := domain.ReadAppLanguage(language)
	if !ok || err != nil {
		return domain.CatalogueTitle{}, domain.ErrNoSuchTitle
	}
	path := "/3/" + kind + "/" + strconv.FormatInt(id, 10)
	var said details
	// The images are asked for in the language, in English and with no
	// language: a name drawn as artwork is in one of them or in none.
	if err := s.ask(ctx, key, path+"?language="+language+"&append_to_response=credits,images&include_image_language="+language+",en,null", &said); err != nil {
		return domain.CatalogueTitle{}, err
	}
	if said.Overview == "" && language != "en" {
		// TMDB has no words of it in that language: its English ones.
		var english struct {
			Overview string `json:"overview"`
		}
		if err := s.ask(ctx, key, path+"?language=en", &english); err == nil {
			said.Overview = english.Overview
		}
	}
	whole := domain.CatalogueTitle{CatalogueFound: title, Words: said.Overview, Minutes: said.Runtime,
		Rating: said.Rating, Votes: said.Votes, Genres: names(said.Genres), Countries: names(said.Countries),
		Released: cmp.Or(said.Released, said.FirstAir), Logo: logo(said, language)}
	// Its name in the language asked for, where TMDB says one that is a
	// name: what it was found by is its name otherwise.
	if name, is := domain.ReadLine(cmp.Or(said.Title, said.Name), domain.CatalogueNameMost); is {
		whole.Name = name
	}
	slices.SortStableFunc(said.Credits.Cast, func(a, b cast) int { return cmp.Compare(a.Order, b.Order) })
	for _, one := range said.Credits.Cast {
		whole.Cast = append(whole.Cast, one.Name)
	}
	for _, one := range said.Credits.Crew {
		switch {
		case one.Job == "Director":
			whole.Directors = append(whole.Directors, one.Name)
		case one.Department == "Writing":
			whole.Writers = append(whole.Writers, one.Name)
		}
	}
	if kind == "tv" {
		whole.Writers = append(names(said.Creators), whole.Writers...)
		if len(said.Runtimes) > 0 {
			whole.Minutes = said.Runtimes[0]
		}
		if !said.Going {
			_, whole.Until = domain.ReadCatalogueDay(said.LastAir)
		}
		numbers := make([]int, 0, len(said.Seasons))
		for _, season := range said.Seasons {
			if season.Number >= 0 && season.Number <= domain.MaxSeason && !slices.Contains(numbers, season.Number) && len(numbers) < domain.CatalogueSeasonsMost {
				numbers = append(numbers, season.Number)
			}
		}
		slices.Sort(numbers)
		if whole.Seasons, err = s.seasons(ctx, key, path, language, numbers); err != nil {
			return domain.CatalogueTitle{}, err
		}
	}
	return domain.ReadCatalogueTitle(whole)
}

// logo is the title's name as artwork: the best TMDB has in the language,
// else in English, else in none.
func logo(said details, language string) string {
	best, rank := "", -1
	for _, one := range said.Images.Logos {
		path := picture(logoSize, one.Path)
		if path == "" {
			continue
		}
		score := 0
		switch one.Language {
		case language:
			score = 3000
		case "en":
			score = 2000
		case "":
			score = 1000
		}
		if score += int(one.Rating * 10); score > rank {
			best, rank = path, score
		}
	}
	return best
}

// seasons asks for each season of a series, a few at once. A season TMDB
// does not answer for fails the whole: half a series' episodes kept for a
// day would say that the others are not.
func (s *Source) seasons(ctx context.Context, key, path, language string, numbers []int) ([]domain.CatalogueSeason, error) {
	seasons := make([]domain.CatalogueSeason, len(numbers))
	failures := make([]error, len(numbers))
	var group sync.WaitGroup
	room := make(chan struct{}, seasonsAtOnce)
	for i, number := range numbers {
		group.Add(1)
		go func() {
			defer group.Done()
			room <- struct{}{}
			defer func() { <-room }()
			var said struct {
				Episodes []struct {
					Number   int    `json:"episode_number"`
					Name     string `json:"name"`
					Overview string `json:"overview"`
					Aired    string `json:"air_date"`
					Runtime  int    `json:"runtime"`
					Still    string `json:"still_path"`
				} `json:"episodes"`
			}
			if failures[i] = s.ask(ctx, key, path+"/season/"+strconv.Itoa(number)+"?language="+language, &said); failures[i] != nil {
				return
			}
			season := domain.CatalogueSeason{Number: number}
			for _, one := range said.Episodes {
				season.Episodes = append(season.Episodes, domain.CatalogueEpisode{Number: one.Number, Name: one.Name, Words: one.Overview,
					Aired: one.Aired, Minutes: one.Runtime, Still: picture(stillSize, one.Still)})
			}
			slices.SortStableFunc(season.Episodes, func(a, b domain.CatalogueEpisode) int { return cmp.Compare(a.Number, b.Number) })
			seasons[i] = season
		}()
	}
	group.Wait()
	for _, failure := range failures {
		if failure != nil {
			if errors.Is(failure, domain.ErrNoSuchTitle) {
				return nil, domain.ErrCatalogueSilent
			}
			return nil, failure
		}
	}
	return seasons, nil
}

// Picture is a picture's bytes, by the word this package made for it: a
// size and a file's name, and nothing else is asked of the pictures' host.
func (s *Source) Picture(ctx context.Context, reference string) ([]byte, error) {
	size, name, cut := strings.Cut(reference, "/")
	if !cut || picture(size, "/"+name) != reference || !slices.Contains([]string{posterSize, wideSize, logoSize, stillSize}, size) {
		return nil, domain.ErrNoSuchPicture
	}
	fetched, err := s.internet.Fetch(ctx, []string{pictureHost}, "https://"+pictureHost+"/t/p/"+reference)
	if err != nil {
		return nil, domain.ErrCatalogueSilent
	}
	switch fetched.Status {
	case 200:
	case 404:
		return nil, domain.ErrNoSuchPicture
	default:
		return nil, domain.ErrCatalogueSilent
	}
	if _, is := domain.PictureType(fetched.Body); !is {
		return nil, domain.ErrNoSuchPicture
	}
	return fetched.Body, nil
}
