package standin

import (
	"bytes"
	"context"
	"hash/fnv"
	"image"
	"image/color"
	"image/png"
	"strconv"
	"strings"
	"time"

	"ecran.live/server/internal/domain"
)

// Catalogue stands in for the catalogue's source: every id is a title, with
// made-up words and pictures that are drawn here, the same for the same id
// every time; every shelf has a few of them, and a search finds the ones it
// knows by name. It asks nobody, and takes every key but
// CatalogueKeyRefused.
//
// The films it knows by name are the stand-in plugin's row, which are out of
// copyright; any other id is "A film" or "A series" by its number.
//
// Every series was shown long ago but one, SeriesGoingOn, whose second
// season is being shown: an episode yesterday, one today and one tomorrow,
// where the stand-in is. Without it nothing a stage plays could have a new
// episode, or an episode that is still to come.
type Catalogue struct {
	// Now is the moment the days of SeriesGoingOn are counted from; nil, the
	// machine's clock.
	Now func() time.Time
}

// SeriesGoingOn is the one series whose episodes are not all shown: "A
// series that goes on".
const SeriesGoingOn = "tt0000902"

// CatalogueKeyRefused is the one key the stand-in does not take.
const CatalogueKeyRefused = "a-key-the-stand-in-refuses"

var _ domain.CatalogueSource = Catalogue{}

var standinFilms = map[string]struct {
	name string
	year int
}{
	"tt0013442": {"Nosferatu", 1922},
	"tt0017925": {"The General", 1926},
	"tt0017136": {"Metropolis", 1927},
	"tt0063350": {"Night of the Living Dead", 1968},
}

// standinSeries are the ids the stand-in knows as series: the stage's own,
// and every id that ends in 2.
func isSeries(imdb string) bool {
	return imdb == standinSeries || strings.HasSuffix(imdb, "2") && standinFilms[imdb].name == ""
}

func (Catalogue) Name() string { return "TMDB" }

func (Catalogue) Answers(_ context.Context, key string) error {
	if key == CatalogueKeyRefused {
		return domain.ErrCatalogueKeyRefused
	}
	return nil
}

func (c Catalogue) Found(ctx context.Context, key, imdb string) (domain.CatalogueFound, error) {
	if err := c.Answers(ctx, key); err != nil {
		return domain.CatalogueFound{}, err
	}
	found := domain.CatalogueFound{Title: domain.Title{Kind: domain.Movie, IMDb: imdb}, Source: "standin/" + imdb,
		Name: "A film, " + imdb, Year: 1950, Poster: "poster/" + imdb, Wide: "wide/" + imdb}
	if film, known := standinFilms[imdb]; known {
		found.Name, found.Year = film.name, film.year
	} else if isSeries(imdb) {
		found.Kind, found.Name, found.Year = domain.Series, "A series, "+imdb, 1954
		if imdb == standinSeries {
			found.Name = "Sherlock Holmes"
		}
		if imdb == SeriesGoingOn {
			found.Name = "A series that goes on"
		}
	}
	return domain.ReadCatalogueFound(found)
}

func (c Catalogue) Title(ctx context.Context, key string, found domain.CatalogueFound, language string) (domain.CatalogueTitle, error) {
	if err := c.Answers(ctx, key); err != nil {
		return domain.CatalogueTitle{}, err
	}
	words := "Made-up words about " + found.Name + ", which a stand-in catalogue says of every title."
	if language == "ro" {
		words = "Cuvinte inventate despre " + found.Name + ", pe care un catalog de probă le spune despre orice titlu."
	}
	title := domain.CatalogueTitle{CatalogueFound: found, Words: words, Minutes: 96, Rating: 7.6, Votes: 1200,
		Genres: []string{"Drama", "Mystery"}, Cast: []string{"A Person", "Another Person"}, Directors: []string{"A Director"}, Writers: []string{"A Writer"},
		Released: strconv.Itoa(max(found.Year, 1900)) + "-10-01", Countries: []string{"A Country"}, Logo: "logo/" + found.IMDb}
	if found.Kind == domain.Series {
		title.Minutes = 27
		for season := 1; season <= 2; season++ {
			one := domain.CatalogueSeason{Number: season}
			for episode := 1; episode <= 3; episode++ {
				aired := strconv.Itoa(max(found.Year, 1900)+season-1) + "-10-0" + strconv.Itoa(episode)
				if found.IMDb == SeriesGoingOn && season == 2 {
					// Yesterday, today, tomorrow.
					aired = c.now().AddDate(0, 0, episode-2).Format("2006-01-02")
				}
				one.Episodes = append(one.Episodes, domain.CatalogueEpisode{Number: episode, Name: "Episode " + strconv.Itoa(episode),
					Words: "Made-up words about an episode.", Aired: aired, Minutes: 27,
					Still: "still/" + found.IMDb + "/" + strconv.Itoa(season) + "/" + strconv.Itoa(episode)})
			}
			title.Seasons = append(title.Seasons, one)
		}
	}
	return domain.ReadCatalogueTitle(title)
}

// standinSeries is the stage's own series.
const standinSeries = "tt0046642"

func (c Catalogue) now() time.Time {
	if c.Now != nil {
		return c.Now()
	}
	return time.Now()
}

// listed is a title as the stand-in lists it: what Found says of it, by the
// stand-in's own word and by no id of IMDb's.
func (c Catalogue) listed(ctx context.Context, key, imdb, language string) (domain.CatalogueListed, bool) {
	found, err := c.Found(ctx, key, imdb)
	if err != nil {
		return domain.CatalogueListed{}, false
	}
	words := "Made-up words about " + found.Name + "."
	if language == "ro" {
		words = "Cuvinte inventate despre " + found.Name + "."
	}
	return domain.ReadCatalogueListed(domain.CatalogueListed{Kind: found.Kind, Source: found.Source, Name: found.Name, Year: found.Year,
		Poster: found.Poster, Wide: found.Wide, Words: words, Rating: 7.6, Votes: 1200})
}

// Shelf lists made-up titles for a shelf, the same for the same shelf every
// time: the titles the stage plays first, then a few that the shelf's id
// chooses, one of them with too few votes for its rating to be told, and
// one that has no id of IMDb's and is so left out by whoever asks.
func (c Catalogue) Shelf(ctx context.Context, key string, shelf domain.CatalogueShelf, language string) ([]domain.CatalogueListed, error) {
	if err := c.Answers(ctx, key); err != nil {
		return nil, err
	}
	hash := fnv.New32a()
	hash.Write([]byte(shelf.ID))
	seed := hash.Sum32()
	var ids []string
	last := "1"
	if shelf.Kind == domain.Series {
		ids, last = []string{standinSeries}, "2"
	} else {
		ids = []string{"tt0063350", "tt0017136", "tt0017925", "tt0013442"}
		// Which film leads is the shelf's own.
		for range seed % 4 {
			ids = append(ids[1:], ids[0])
		}
	}
	for i := range uint32(4) {
		ids = append(ids, "tt09"+strconv.FormatUint(uint64(10000+(seed+i*37)%80000), 10)+last)
	}
	var listed []domain.CatalogueListed
	for i, imdb := range ids {
		one, is := c.listed(ctx, key, imdb, language)
		if !is {
			continue
		}
		if i == len(ids)-1 {
			one.Votes = 12
		}
		listed = append(listed, one)
	}
	listed = append(listed, domain.CatalogueListed{Kind: shelf.Kind, Source: "standin/no-id-of-imdbs", Name: "A title with no id of IMDb's", Year: 1950})
	return listed, nil
}

// Search finds the titles the stand-in knows by name whose name holds what
// was typed, whatever its capitals.
func (c Catalogue) Search(ctx context.Context, key string, kind domain.TitleKind, words, language string) ([]domain.CatalogueListed, error) {
	if err := c.Answers(ctx, key); err != nil {
		return nil, err
	}
	ids := []string{"tt0013442", "tt0017925", "tt0017136", "tt0063350"}
	if kind == domain.Series {
		ids = []string{standinSeries}
	}
	var listed []domain.CatalogueListed
	for _, imdb := range ids {
		if one, is := c.listed(ctx, key, imdb, language); is && strings.Contains(strings.ToLower(one.Name), strings.ToLower(words)) {
			listed = append(listed, one)
		}
	}
	return listed, nil
}

// IMDb is the id of IMDb's in the stand-in's own word for a title.
func (c Catalogue) IMDb(ctx context.Context, key, source string) (string, error) {
	if err := c.Answers(ctx, key); err != nil {
		return "", err
	}
	imdb, cut := strings.CutPrefix(source, "standin/")
	if _, err := domain.ReadTitle(string(domain.Movie), imdb); !cut || err != nil {
		return "", domain.ErrNoSuchTitle
	}
	return imdb, nil
}

// Picture draws a picture for a word of this stand-in's: a ground of two
// colours that the word chooses, in the shape of what was asked for.
func (Catalogue) Picture(_ context.Context, reference string) ([]byte, error) {
	kind, _, _ := strings.Cut(reference, "/")
	width, height := 0, 0
	switch kind {
	case "poster":
		width, height = 200, 300
	case "wide":
		width, height = 320, 180
	case "logo":
		width, height = 240, 80
	case "still":
		width, height = 240, 135
	default:
		return nil, domain.ErrNoSuchPicture
	}
	hash := fnv.New32a()
	hash.Write([]byte(reference))
	seed := hash.Sum32()
	top := color.RGBA{uint8(60 + seed%120), uint8(60 + (seed>>8)%120), uint8(60 + (seed>>16)%120), 255}
	drawn := image.NewRGBA(image.Rect(0, 0, width, height))
	for y := range height {
		shade := 255 - 160*y/height
		line := color.RGBA{uint8(int(top.R) * shade / 255), uint8(int(top.G) * shade / 255), uint8(int(top.B) * shade / 255), 255}
		for x := range width {
			drawn.SetRGBA(x, y, line)
		}
	}
	var out bytes.Buffer
	if err := png.Encode(&out, drawn); err != nil {
		return nil, domain.ErrNoSuchPicture
	}
	return out.Bytes(), nil
}
