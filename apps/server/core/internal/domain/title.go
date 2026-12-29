package domain

import (
	"strings"
)

// TitleKind is a title's kind, as the contract writes it.
type TitleKind string

// The kinds of title.
const (
	Movie  TitleKind = "movie"
	Series TitleKind = "series"
)

const (
	// MaxSeason is the highest season a question names: some series number
	// their seasons by the year.
	MaxSeason = 9999
	// MaxEpisode is the highest episode, for a series numbered from its
	// first episode on.
	MaxEpisode = 99999
)

// Title is a film or a series, by the ids it is known by. Version 1 of the
// contract knows one: IMDb's, which the catalogue the apps read and the
// server share. Another is a member added to the contract, never a meaning
// changed.
type Title struct {
	Kind TitleKind
	// IMDb is "tt" and seven to ten digits.
	IMDb string
}

// Asked is what a question about something to play names: a film, or one
// episode of a series.
type Asked struct {
	Title
	// Season and Episode are an episode's, in the catalogue's numbering:
	// season 0 holds the specials. Both are 0 for a film.
	Season, Episode int
}

// ReadTitle is a title somebody named, as the server takes it.
func ReadTitle(kind, imdb string) (Title, error) {
	k := TitleKind(kind)
	if (k != Movie && k != Series) || !isIMDb(imdb) {
		return Title{}, ErrNotATitle
	}
	return Title{Kind: k, IMDb: imdb}, nil
}

// ReadAsked is a film, or a series and one of its episodes. A film names no
// episode; a series names both its numbers.
func ReadAsked(kind, imdb string, season, episode *int) (Asked, error) {
	title, err := ReadTitle(kind, imdb)
	if err != nil {
		return Asked{}, err
	}
	if title.Kind == Movie {
		if season != nil || episode != nil {
			return Asked{}, ErrNotATitle
		}
		return Asked{Title: title}, nil
	}
	if season == nil || episode == nil || *season < 0 || *season > MaxSeason || *episode < 1 || *episode > MaxEpisode {
		return Asked{}, ErrNotATitle
	}
	return Asked{Title: title, Season: *season, Episode: *episode}, nil
}

// isIMDb says whether an id is IMDb's: "tt", then seven digits or more.
// IMDb's ids are seven digits and, for the newer ones, eight; ten leaves
// room and bounds what is read.
func isIMDb(id string) bool {
	digits, found := strings.CutPrefix(id, "tt")
	if !found || len(digits) < 7 || len(digits) > 10 {
		return false
	}
	for _, r := range digits {
		if r < '0' || r > '9' {
			return false
		}
	}
	return true
}
