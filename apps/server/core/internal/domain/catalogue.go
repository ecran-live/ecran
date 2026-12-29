package domain

import (
	"context"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"
)

// The catalogue is what an app shows of a film or a series: its name, what
// it is about, who is in it, a series' episodes, and its pictures. The
// server asks a source on the internet for it, with a key its owner got
// there and typed at the page, keeps a copy, and answers its devices from
// the copy. A device asks nobody but its server.
//
// Everything the source says is somebody else's text: it is held to the
// bounds below before it is kept, and again as it is read back.

const (
	// CatalogueWordsFresh is how long a title's words stand before the
	// source is asked again: a series' new episode is then a day away at the
	// most. The words that are kept are told meanwhile.
	CatalogueWordsFresh = 24 * time.Hour
	// CatalogueKept is how long anything of the source's is kept from the
	// moment it was fetched. The source's terms allow six months; this is
	// half of it, so that a clock that is wrong by weeks stays inside.
	CatalogueKept = 90 * 24 * time.Hour
	// CatalogueMost is the most the copy takes on the disk.
	CatalogueMost = 2 << 30
	// CatalogueAtOnce is how many asks of the source are under way at once,
	// for all the devices together: the source asks not to be burdened.
	CatalogueAtOnce = 6
	// CatalogueWait is the most a device waits for the source, a title's
	// words or a picture.
	CatalogueWait = 30 * time.Second
	// CatalogueAgain is how soon the source is asked again after it did not
	// answer, or refused the key: the devices are told what is kept, or
	// nothing, meanwhile, and no device's asking makes the server ask more.
	CatalogueAgain = time.Minute

	// GuestCatalogueAsks is how many asks of the source a guest's devices may
	// cause in a row, and GuestCatalogueEvery how soon each is given back: a
	// first page of posters is some hundreds, and then a guest who asks
	// without end is answered from the copy alone.
	GuestCatalogueAsks  = 1200
	GuestCatalogueEvery = 3 * time.Second

	// CatalogueKeyMost and CatalogueKeyLeast bound a key as it is typed: the
	// source's token is some hundreds of characters.
	CatalogueKeyMost  = 1024
	CatalogueKeyLeast = 16

	// RatingVotesLeast is how many must have voted for a title's rating to
	// be told: under it a number says little.
	RatingVotesLeast = 200

	// The bounds of what the source says of a title.
	CatalogueNameMost     = 200
	CatalogueWordsMost    = 2000
	CatalogueShortMost    = 80
	CatalogueGenresMost   = 8
	CataloguePeopleMost   = 12
	CatalogueSeasonsMost  = 200
	CatalogueEpisodesMost = 5000
	// CatalogueReferenceMost bounds the source's own word for a picture or
	// for a title.
	CatalogueReferenceMost = 128
	// PictureMost is the most a picture is, as it is fetched and as it is
	// handed to a device.
	PictureMost = FetchedMost
)

var (
	// ErrNoCatalogue: the server has no catalogue to ask: no key was typed,
	// or whoever started it switched the catalogue off.
	ErrNoCatalogue = errors.New("this server has no catalogue: its owner gives it a key at the page Catalogue")
	// ErrCatalogueOff: whoever started the server switched the catalogue off.
	ErrCatalogueOff = errors.New("the catalogue was switched off when the server was started (ECRAN_CATALOGUE=off)")
	// ErrNotACatalogueKey: what was typed is no key the source hands out.
	ErrNotACatalogueKey = fmt.Errorf("a key is one line of %d to %d letters, digits, dots, dashes and underscores: paste the API Read Access Token whole", CatalogueKeyLeast, CatalogueKeyMost)
	// ErrCatalogueKeyRefused: the source does not take the key.
	ErrCatalogueKeyRefused = errors.New("the catalogue's source does not take the key")
	// ErrCatalogueSilent: the source did not answer, or not as it should.
	ErrCatalogueSilent = errors.New("the catalogue's source did not answer as it should")
	// ErrNoSuchTitle: the source knows no title by that id, or none of that
	// kind.
	ErrNoSuchTitle = errors.New("the catalogue knows no such title")
	// ErrNoSuchPicture: the source has no such picture of the title.
	ErrNoSuchPicture = errors.New("the catalogue has no such picture")
	// ErrNotALanguage: not a language as an app names one.
	ErrNotALanguage = errors.New("a language is two small letters")
	// ErrNotAPicture: not a picture a device may ask for, or bytes that are
	// no picture.
	ErrNotAPicture = errors.New("not a picture")
)

// KeyedInternet is the internet asked with a key: one GET as Internet's, the
// key said to that host in a header and in nothing else. A redirect is not
// followed, so no second host is told it.
type KeyedInternet interface {
	Internet
	FetchWithKey(ctx context.Context, approved []string, address, key string) (Fetched, error)
}

// CatalogueSource is where the catalogue comes from: the one seam behind
// which the source is. Everything it answers was held to the bounds of this
// file by the adapter that read it.
type CatalogueSource interface {
	// Name is what the source is called, on the owner's page.
	Name() string
	// Answers asks the source the least there is to ask, to learn whether
	// it takes the key: nil, ErrCatalogueKeyRefused or ErrCatalogueSilent.
	Answers(ctx context.Context, key string) error
	// Found is a title by IMDb's id: what the source knows it as, its name
	// and its two pictures. ErrNoSuchTitle where it knows none.
	Found(ctx context.Context, key, imdb string) (CatalogueFound, error)
	// Title is everything the source says of a title it found, in a
	// language, and in English where it has no words in that one.
	Title(ctx context.Context, key string, found CatalogueFound, language string) (CatalogueTitle, error)
	// Picture is a picture's bytes, by the source's own word for it.
	Picture(ctx context.Context, reference string) ([]byte, error)
	// Shelf is the titles of a shelf as the source lists them, in a
	// language: each by the source's own word, and by no id of IMDb's.
	// ErrNoSuchShelf where the source has nothing such a shelf is made of.
	Shelf(ctx context.Context, key string, shelf CatalogueShelf, language string) ([]CatalogueListed, error)
	// Search is what the source finds of one kind for what was typed, in a
	// language. The words are sent to the source, and are in no error.
	Search(ctx context.Context, key string, kind TitleKind, words, language string) ([]CatalogueListed, error)
	// IMDb is IMDb's id of a title the source listed, by the source's own
	// word for it. ErrNoSuchTitle where the source knows none.
	IMDb(ctx context.Context, key, source string) (string, error)
}

// CatalogueKeyRecords is where the key the owner typed is kept.
type CatalogueKeyRecords interface {
	// CatalogueKey is the key, since when, and whether there is one.
	CatalogueKey() (key string, since time.Time, has bool)
	KeepCatalogueKey(key string, since time.Time) error
	// RemoveCatalogueKey takes it out; nothing where there is none.
	RemoveCatalogueKey() error
}

// CatalogueCopy is what the server keeps of what the source said, beside
// its records. A copy that cannot be read is as one that is not there: the
// source is asked again.
type CatalogueCopy interface {
	Found(imdb string) (CatalogueFound, time.Time, bool)
	KeepFound(found CatalogueFound, at time.Time) error
	Title(title Title, language string) (CatalogueTitle, time.Time, bool)
	KeepTitle(title CatalogueTitle, language string, at time.Time) error
	// Picture is a picture by its name in the copy (PictureAsked.Name).
	Picture(name string) ([]byte, bool)
	KeepPicture(name string, picture []byte, at time.Time) error
	// Shelf is a shelf's titles in a language, and when they were fetched.
	Shelf(id, language string) ([]ShelfTitle, time.Time, bool)
	KeepShelf(id, language string, titles []ShelfTitle, at time.Time) error
	// Known is IMDb's id of what the source calls by a word of its own.
	Known(source string) (imdb string, at time.Time, has bool)
	KeepKnown(source, imdb string, at time.Time) error
	// Size is how much is kept.
	Size() CatalogueSize
	// Sweep takes out what was fetched before a moment, and then the
	// pictures shown longest ago until the copy is within most.
	Sweep(before time.Time, most int64) error
	// Empty throws all of it away.
	Empty() error
}

// CatalogueSize is how much of the catalogue is kept: numbers, and nothing
// of which titles.
type CatalogueSize struct {
	Titles, Pictures, Shelves int
	Bytes                     int64
}

// CatalogueFound is a title as the source knows it by IMDb's id.
type CatalogueFound struct {
	Title
	// Source is the source's own word for the title, said back to it and to
	// nobody else.
	Source string
	Name   string
	// Year is the year it came out, or began; 0 where the source says none.
	Year int
	// Poster and Wide are the source's words for its two pictures, or
	// nothing.
	Poster, Wide string
}

// CatalogueTitle is everything the catalogue says of a title.
type CatalogueTitle struct {
	CatalogueFound
	// Until is the year a series ended; 0 for a film, and for a series
	// that goes on.
	Until int
	Words string
	// Minutes is how long a film is, or an episode of the series usually.
	Minutes int
	// Rating is the source's own, from 0 to 10, told only where Votes is
	// RatingVotesLeast or more.
	Rating float64
	Votes  int
	Genres []string
	Cast   []string
	// Directors and Writers, of a film; of a series, who made it.
	Directors, Writers []string
	// Released is the day it was first shown, "2006-01-02", or nothing.
	Released  string
	Countries []string
	// Logo is the source's word for the title's name as artwork.
	Logo    string
	Seasons []CatalogueSeason
}

// CatalogueSeason is one season of a series; season 0 holds the specials.
type CatalogueSeason struct {
	Number   int
	Episodes []CatalogueEpisode
}

// CatalogueEpisode is one episode, as the catalogue numbers it.
type CatalogueEpisode struct {
	Number  int
	Name    string
	Words   string
	Aired   string
	Minutes int
	// Still is the source's word for the episode's picture.
	Still string
}

// Rated says the rating as it is told, and whether it is: one decimal, where
// enough voted.
func (t CatalogueTitle) Rated() (float64, bool) {
	if t.Votes < RatingVotesLeast || t.Rating <= 0 || t.Rating > 10 {
		return 0, false
	}
	return math.Round(t.Rating*10) / 10, true
}

// Episode is an episode of the title by its numbers, and whether it has one.
func (t CatalogueTitle) Episode(season, number int) (CatalogueEpisode, bool) {
	for _, s := range t.Seasons {
		if s.Number != season {
			continue
		}
		for _, e := range s.Episodes {
			if e.Number == number {
				return e, true
			}
		}
	}
	return CatalogueEpisode{}, false
}

// ReadCatalogueKey is a key as the owner pasted it: trimmed, one line, of
// the characters a token is written with. A key is sent in a header, so it
// holds nothing a header could be broken with.
func ReadCatalogueKey(given string) (string, error) {
	key := strings.TrimSpace(given)
	if len(key) < CatalogueKeyLeast || len(key) > CatalogueKeyMost {
		return "", ErrNotACatalogueKey
	}
	for _, b := range []byte(key) {
		switch {
		case b >= 'a' && b <= 'z', b >= 'A' && b <= 'Z', b >= '0' && b <= '9', b == '.', b == '-', b == '_':
		default:
			return "", ErrNotACatalogueKey
		}
	}
	return key, nil
}

// ReadAppLanguage is a language as an app names the one it speaks: two
// small letters. None is English.
func ReadAppLanguage(given string) (string, error) {
	if given == "" {
		return "en", nil
	}
	if len(given) != 2 || given[0] < 'a' || given[0] > 'z' || given[1] < 'a' || given[1] > 'z' {
		return "", ErrNotALanguage
	}
	return given, nil
}

// The pictures of a title a device may ask for.
const (
	PicturePoster = "poster"
	PictureWide   = "wide"
	PictureLogo   = "logo"
)

// PictureAsked is one picture a device asks for: a title's poster, its wide
// picture or its name as artwork, or the picture of one episode.
type PictureAsked struct {
	IMDb string
	// Which is one of the three, or nothing for an episode's.
	Which           string
	Season, Episode int
}

// ReadPictureAsked is a title's picture as a device names it.
func ReadPictureAsked(imdb, which string) (PictureAsked, error) {
	if !isIMDb(imdb) || (which != PicturePoster && which != PictureWide && which != PictureLogo) {
		return PictureAsked{}, ErrNotAPicture
	}
	return PictureAsked{IMDb: imdb, Which: which}, nil
}

// ReadEpisodePictureAsked is an episode's picture as a device names it.
func ReadEpisodePictureAsked(imdb string, season, episode int) (PictureAsked, error) {
	if !isIMDb(imdb) || season < 0 || season > MaxSeason || episode < 1 || episode > MaxEpisode {
		return PictureAsked{}, ErrNotAPicture
	}
	return PictureAsked{IMDb: imdb, Season: season, Episode: episode}, nil
}

// Name is the picture's name in the copy: the id and what of it, in the
// letters an id and a number are written with, so that it is a file's name
// and nothing else.
func (p PictureAsked) Name() string {
	if p.Which != "" {
		return p.IMDb + "." + p.Which
	}
	return fmt.Sprintf("%s.%d.%d", p.IMDb, p.Season, p.Episode)
}

// PictureType is what a picture's bytes are, by how they begin, and whether
// they are one a device is handed: a JPEG, a PNG or a WebP. Nothing the
// source says of them is taken, and a drawing that could carry a script is
// none of the three.
func PictureType(picture []byte) (string, bool) {
	switch {
	case len(picture) > PictureMost:
		return "", false
	case len(picture) > 3 && picture[0] == 0xff && picture[1] == 0xd8 && picture[2] == 0xff:
		return "image/jpeg", true
	case len(picture) > 8 && string(picture[:8]) == "\x89PNG\r\n\x1a\n":
		return "image/png", true
	case len(picture) > 12 && string(picture[:4]) == "RIFF" && string(picture[8:12]) == "WEBP":
		return "image/webp", true
	}
	return "", false
}

// ReadCatalogueReference is the source's own word for a picture or a title:
// visible ASCII with no space, of a length. Nothing where it is anything
// else: a picture the source names badly is a picture it has not.
func ReadCatalogueReference(given string) string {
	if given == "" || len(given) > CatalogueReferenceMost {
		return ""
	}
	for _, b := range []byte(given) {
		if b <= ' ' || b >= 0x7f {
			return ""
		}
	}
	return given
}

// ReadCatalogueWords is a paragraph of the source's as it is drawn: its
// lines joined, and then held as a line is. Nothing where it is not text.
func ReadCatalogueWords(given string, most int) string {
	joined := strings.Join(strings.FieldsFunc(given, func(r rune) bool { return r == '\n' || r == '\r' || r == '\t' }), " ")
	words, ok := ReadLine(joined, most)
	if !ok {
		return ""
	}
	return words
}

// ReadCatalogueList is a list of the source's short names (a genre, a
// person, a country): each held as a line, the ones that are none left out,
// a name said twice said once, and no more of them than most.
func ReadCatalogueList(given []string, most int) []string {
	var list []string
	for _, one := range given {
		name, ok := ReadLine(one, CatalogueShortMost)
		if !ok || containsString(list, name) {
			continue
		}
		if list = append(list, name); len(list) == most {
			break
		}
	}
	return list
}

func containsString(list []string, one string) bool {
	for _, has := range list {
		if has == one {
			return true
		}
	}
	return false
}

// ReadCatalogueDay is a day as the source writes one, "2006-01-02", and its
// year; nothing where it is no day.
func ReadCatalogueDay(given string) (string, int) {
	day, err := time.Parse("2006-01-02", given)
	if err != nil || day.Year() < 1870 || day.Year() > 2999 {
		return "", 0
	}
	return given, day.Year()
}

// ReadCatalogueFound holds what a source said it found to this file's
// bounds. A title with no name is none.
func ReadCatalogueFound(found CatalogueFound) (CatalogueFound, error) {
	title, err := ReadTitle(string(found.Kind), found.IMDb)
	if err != nil {
		return CatalogueFound{}, ErrNoSuchTitle
	}
	name, ok := ReadLine(found.Name, CatalogueNameMost)
	source := ReadCatalogueReference(found.Source)
	if !ok || source == "" {
		return CatalogueFound{}, ErrNoSuchTitle
	}
	if found.Year < 1870 || found.Year > 2999 {
		found.Year = 0
	}
	return CatalogueFound{Title: title, Source: source, Name: name, Year: found.Year,
		Poster: ReadCatalogueReference(found.Poster), Wide: ReadCatalogueReference(found.Wide)}, nil
}

// ReadCatalogueTitle holds everything a source said of a title to this
// file's bounds: as it was read from the source, and again as it is read
// back from the copy.
func ReadCatalogueTitle(said CatalogueTitle) (CatalogueTitle, error) {
	found, err := ReadCatalogueFound(said.CatalogueFound)
	if err != nil {
		return CatalogueTitle{}, err
	}
	title := CatalogueTitle{CatalogueFound: found,
		Words:     ReadCatalogueWords(said.Words, CatalogueWordsMost),
		Genres:    ReadCatalogueList(said.Genres, CatalogueGenresMost),
		Cast:      ReadCatalogueList(said.Cast, CataloguePeopleMost),
		Directors: ReadCatalogueList(said.Directors, CataloguePeopleMost),
		Writers:   ReadCatalogueList(said.Writers, CataloguePeopleMost),
		Countries: ReadCatalogueList(said.Countries, CatalogueGenresMost),
		Logo:      ReadCatalogueReference(said.Logo),
	}
	title.Released, _ = ReadCatalogueDay(said.Released)
	if said.Until >= 1870 && said.Until <= 2999 && said.Until >= found.Year {
		title.Until = said.Until
	}
	if said.Minutes > 0 && said.Minutes <= 6000 {
		title.Minutes = said.Minutes
	}
	if said.Rating > 0 && said.Rating <= 10 && said.Votes > 0 {
		title.Rating, title.Votes = said.Rating, said.Votes
	}
	if found.Kind != Series {
		return title, nil
	}
	episodes := 0
	for _, season := range said.Seasons {
		if season.Number < 0 || season.Number > MaxSeason || len(title.Seasons) == CatalogueSeasonsMost {
			continue
		}
		held := CatalogueSeason{Number: season.Number}
		for _, episode := range season.Episodes {
			if episode.Number < 1 || episode.Number > MaxEpisode || episodes == CatalogueEpisodesMost {
				continue
			}
			one := CatalogueEpisode{Number: episode.Number, Words: ReadCatalogueWords(episode.Words, CatalogueWordsMost), Still: ReadCatalogueReference(episode.Still)}
			one.Name, _ = ReadLine(episode.Name, CatalogueNameMost)
			one.Aired, _ = ReadCatalogueDay(episode.Aired)
			if episode.Minutes > 0 && episode.Minutes <= 6000 {
				one.Minutes = episode.Minutes
			}
			held.Episodes = append(held.Episodes, one)
			episodes++
		}
		title.Seasons = append(title.Seasons, held)
	}
	return title, nil
}

// Catalogue is how the server stands with its catalogue, for its owner's
// page: numbers and moments, and nothing of which titles.
type Catalogue struct {
	// Source is what the source is called.
	Source string
	// Off: whoever started the server switched the catalogue off.
	Off bool
	// HasKey, and since when.
	HasKey bool
	Since  time.Time
	// Asked is when the source was last asked, Heard when it last answered,
	// and Why what it last failed with, or nil.
	Asked, Heard time.Time
	Why          error
	Kept         CatalogueSize
}

// Asks says that the server asks the source at all.
func (c Catalogue) Asks() bool { return !c.Off && c.HasKey }
