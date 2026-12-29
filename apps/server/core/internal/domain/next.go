package domain

import (
	"cmp"
	"slices"
	"time"
)

// What a press does: what a profile has to go on with, what a title's Play
// means for it, what follows an episode, and what it has finished. The
// server says these, so that every device of a person shows the same and no
// app works them out; an app draws them and words them.
//
// All of it is read from two things the server has already: where the
// profile's films and episodes stand (standing.go), and what the catalogue
// says of a series' episodes (catalogue.go). Nothing here is kept, and
// nothing here judges a play: whether one is far enough in to matter, or
// near enough its end to count as watched, is what the device that played
// it said. Which version of a thing plays is not said here either.

const (
	// ContinuingMost is how many lines there are to go on with.
	ContinuingMost = 12
	// ContinuingLooked is of how many films and series, the ones played
	// last, the last play is looked at for them: each may cost an ask of
	// the catalogue.
	ContinuingLooked = 30
	// WatchedMost is how many finished films and series are told, the ones
	// finished last; as many are looked at.
	WatchedMost = 100
)

// NextWhy is why a film or an episode is what plays, as the contract
// writes it.
type NextWhy string

// The words of why.
const (
	// WhyLeft: it was left at a second of its length.
	WhyLeft NextWhy = "left"
	// WhyNext: it follows the episode that was played to its credits last,
	// or the one asked of.
	WhyNext NextWhy = "next"
	// WhyNew: it follows the episode played last, and was first shown after
	// the day that one was finished.
	WhyNew NextWhy = "new"
	// WhyFirst: nothing of the title was played, or what was played is not
	// in the catalogue.
	WhyFirst NextWhy = "first"
	// WhyAgain: the title was watched to its end.
	WhyAgain NextWhy = "again"
)

// Latest are, of a profile's places, the last of each film and of each
// series, the one that was so last first: **of a title its last play alone
// says where its viewer is.** A place that was forgotten is no play.
func (p Standings) Latest() []Standing {
	last := map[Title]Standing{}
	for _, place := range p.All {
		if place.State == StandsForgotten {
			continue
		}
		if kept, has := last[place.Title]; !has || place.At.After(kept.At) {
			last[place.Title] = place
		}
	}
	latest := make([]Standing, 0, len(last))
	for _, place := range last {
		latest = append(latest, place)
	}
	slices.SortFunc(latest, func(a, b Standing) int {
		if order := b.At.Compare(a.At); order != 0 {
			return order
		}
		return cmp.Compare(a.IMDb, b.IMDb)
	})
	return latest
}

// CatalogueKnown is what the catalogue says of a title, for whoever reads
// the rules here: nothing and false of a title it knows nothing of, or
// could not be asked of.
type CatalogueKnown func(Title) (CatalogueTitle, bool)

// ContinuingLine is one film or episode to go on with.
type ContinuingLine struct {
	// Asked is what plays.
	Asked
	Why NextWhy
	// Position and Length are where it was left, and how long it is.
	Position, Length float64
	// Of is what the catalogue says of the film or the series, where Known.
	Of    CatalogueTitle
	Known bool
}

// ContinuingAsks are the titles the catalogue is asked of for what there is
// to go on with: of the ContinuingLooked played last, those whose last play
// has anything to say. A film that was finished has not.
func ContinuingAsks(latest []Standing) []Title {
	var titles []Title
	for _, place := range looked(latest, ContinuingLooked) {
		if place.State == StandsWatched && place.Kind == Movie {
			continue
		}
		titles = append(titles, place.Title)
	}
	return titles
}

func looked(latest []Standing, most int) []Standing {
	return latest[:min(len(latest), most)]
}

// Continuing is what there is to go on with, in its order. Of each title its
// last play: one that was left is gone on with; after an episode played to
// its credits comes the one that follows it, once its day has come, and it
// is new where it was first shown after the day the one before it was
// finished. A finished film has nothing to go on with, and neither has a
// special, or a series the catalogue says nothing of: the episode after
// cannot be known. The new ones lead, the one shown last first; then by the
// play that was last. now is the moment, where the server is: a day is one
// of that place.
func Continuing(latest []Standing, known CatalogueKnown, now time.Time) []ContinuingLine {
	today := dayOf(now, now)
	var fresh, rest []ContinuingLine
	var shown []string
	for _, place := range looked(latest, ContinuingLooked) {
		of, has := known(place.Title)
		if place.State == StandsLeft {
			rest = append(rest, ContinuingLine{Asked: place.Asked, Why: WhyLeft, Position: place.Position, Length: place.Length, Of: of, Known: has})
			continue
		}
		if place.Kind != Series || !has {
			continue
		}
		season, episode, follows := of.Following(place.Season, place.Episode)
		if !follows || !episode.ShownBy(today) {
			continue
		}
		line := ContinuingLine{Asked: Asked{Title: place.Title, Season: season, Episode: episode.Number}, Why: WhyNext, Of: of, Known: true}
		if episode.Aired != "" && episode.Aired > dayOf(place.At, now) {
			line.Why = WhyNew
			fresh, shown = append(fresh, line), append(shown, episode.Aired)
			continue
		}
		rest = append(rest, line)
	}
	// The new ones, the one shown last first.
	order := make([]int, len(fresh))
	for i := range order {
		order[i] = i
	}
	slices.SortStableFunc(order, func(a, b int) int {
		if by := cmp.Compare(shown[b], shown[a]); by != 0 {
			return by
		}
		return cmp.Compare(fresh[b].IMDb, fresh[a].IMDb)
	})
	lines := make([]ContinuingLine, 0, len(fresh)+len(rest))
	for _, at := range order {
		lines = append(lines, fresh[at])
	}
	lines = append(lines, rest...)
	return lines[:min(len(lines), ContinuingMost)]
}

// dayOf is the day a moment is in, where now is.
func dayOf(moment, now time.Time) string {
	return moment.In(now.Location()).Format("2006-01-02")
}

// NextPlay is what plays, and why; nothing where Why is nothing.
type NextPlay struct {
	Why NextWhy
	// Season and Episode are the episode's, of a series.
	Season, Episode int
	// Position and Length are where it was left, where Why is WhyLeft.
	Position, Length float64
}

// PlayOfFilm is what a film's Play means: it goes on where it was left, it
// was watched, or neither. The catalogue has no say in it.
func PlayOfFilm(film Title, latest []Standing) NextPlay {
	place, played := lastOf(film, latest)
	switch {
	case !played:
		return NextPlay{Why: WhyFirst}
	case place.State == StandsLeft:
		return NextPlay{Why: WhyLeft, Position: place.Position, Length: place.Length}
	}
	return NextPlay{Why: WhyAgain}
}

// PlayOfSeries is what a series' Play means, by its last play: an episode
// that was left goes on; after one played to its credits comes the one that
// follows it, once its day has come, and where nothing follows, the first
// episode again. With nothing played, or an episode the catalogue does not
// list, it is the first episode. Nothing plays of a series the catalogue
// lists no episode of.
func PlayOfSeries(of CatalogueTitle, latest []Standing, now time.Time) NextPlay {
	first := func(why NextWhy) NextPlay {
		season, episode, has := of.First()
		if !has {
			return NextPlay{}
		}
		return NextPlay{Why: why, Season: season, Episode: episode.Number}
	}
	place, played := lastOf(of.Title, latest)
	if !played {
		return first(WhyFirst)
	}
	if _, listed := of.Episode(place.Season, place.Episode); !listed {
		return first(WhyFirst)
	}
	if place.State == StandsLeft {
		return NextPlay{Why: WhyLeft, Season: place.Season, Episode: place.Episode, Position: place.Position, Length: place.Length}
	}
	if after := PlayAfter(of, place.Season, place.Episode, now); after.Why != "" {
		return after
	}
	return first(WhyAgain)
}

// PlayAfter is what follows an episode: the next one in the catalogue's
// order, once its day has come. Nothing follows the last episode, or a
// special.
func PlayAfter(of CatalogueTitle, season, episode int, now time.Time) NextPlay {
	in, next, follows := of.Following(season, episode)
	if !follows || !next.ShownBy(dayOf(now, now)) {
		return NextPlay{}
	}
	return NextPlay{Why: WhyNext, Season: in, Episode: next.Number}
}

func lastOf(title Title, latest []Standing) (Standing, bool) {
	at := slices.IndexFunc(latest, func(place Standing) bool { return place.Title == title })
	if at < 0 {
		return Standing{}, false
	}
	return latest[at], true
}

// WatchedTitle is a film or a series that was finished.
type WatchedTitle struct {
	Title
	// Of is what the catalogue says of it, where Known.
	Of    CatalogueTitle
	Known bool
}

// WatchedAsks are the titles the catalogue is asked of for what was
// watched: of each title its last play, where that went to its credits, the
// WatchedMost finished last. A special is nobody's last episode.
func WatchedAsks(latest []Standing) []Title {
	finished := ended(latest)
	titles := make([]Title, len(finished))
	for i, place := range finished {
		titles[i] = place.Title
	}
	return titles
}

func ended(latest []Standing) []Standing {
	var finished []Standing
	for _, place := range latest {
		if place.State != StandsWatched || (place.Kind == Series && place.Season == 0) {
			continue
		}
		if finished = append(finished, place); len(finished) == WatchedMost {
			break
		}
	}
	return finished
}

// Watched is what was finished, the one finished last first: a film that
// was played to its credits, and a series whose last play was an episode
// played to its credits, which the catalogue lists, and after which it
// lists nothing that was shown by now. A series the catalogue says nothing
// of is left out: it cannot be known. So a title is here or among what
// there is to go on with, and never both.
func Watched(latest []Standing, known CatalogueKnown, now time.Time) []WatchedTitle {
	today := dayOf(now, now)
	titles := []WatchedTitle{}
	for _, place := range ended(latest) {
		of, has := known(place.Title)
		if place.Kind == Series {
			// A series the catalogue says nothing of lists no episode.
			if _, listed := of.Episode(place.Season, place.Episode); !listed {
				continue
			}
			if _, next, follows := of.Following(place.Season, place.Episode); follows && next.ShownBy(today) {
				continue
			}
		}
		titles = append(titles, WatchedTitle{Title: place.Title, Of: of, Known: has})
	}
	return titles
}

// Following is the episode that follows one in the catalogue's order,
// whether it was shown yet or not, and its season: the next of its season,
// else the first of the season after. The specials lead nowhere, and
// nothing leads into them.
func (t CatalogueTitle) Following(season, episode int) (int, CatalogueEpisode, bool) {
	if season == 0 {
		return 0, CatalogueEpisode{}, false
	}
	var after *CatalogueSeason
	for i := range t.Seasons {
		one := &t.Seasons[i]
		if one.Number == season {
			if next, has := firstAfter(one.Episodes, episode); has {
				return season, next, true
			}
		}
		if one.Number > season && (after == nil || one.Number < after.Number) {
			after = one
		}
	}
	if after == nil {
		return 0, CatalogueEpisode{}, false
	}
	next, has := firstAfter(after.Episodes, 0)
	return after.Number, next, has
}

// First is the first episode of the first season that is no season of
// specials, and its season; of a series that has specials alone, the first
// of those.
func (t CatalogueTitle) First() (int, CatalogueEpisode, bool) {
	var first *CatalogueSeason
	for i := range t.Seasons {
		one := &t.Seasons[i]
		if len(one.Episodes) == 0 {
			continue
		}
		switch {
		case first == nil, first.Number == 0 && one.Number != 0:
			first = one
		case one.Number != 0 && one.Number < first.Number:
			first = one
		}
	}
	if first == nil {
		return 0, CatalogueEpisode{}, false
	}
	episode, has := firstAfter(first.Episodes, 0)
	return first.Number, episode, has
}

// firstAfter is the episode with the lowest number above one.
func firstAfter(episodes []CatalogueEpisode, number int) (CatalogueEpisode, bool) {
	var next CatalogueEpisode
	has := false
	for _, episode := range episodes {
		if episode.Number > number && (!has || episode.Number < next.Number) {
			next, has = episode, true
		}
	}
	return next, has
}

// ShownBy says whether an episode's day has come by a day, written as the
// catalogue writes one. An episode with no day is taken as shown.
func (e CatalogueEpisode) ShownBy(day string) bool {
	return e.Aired == "" || e.Aired <= day
}

// NextAsked is what a device asks of what plays next: a film or a series,
// and with After an episode of the series.
type NextAsked struct {
	Title
	// After: what follows the episode Season and Episode name is asked for.
	After           bool
	Season, Episode int
}

// ReadNextAsked is what a device asks, as the server takes it: a title, and
// an episode to ask after only of a series.
func ReadNextAsked(kind, imdb string, after bool, season, episode *int) (NextAsked, error) {
	title, err := ReadTitle(kind, imdb)
	if err != nil {
		return NextAsked{}, err
	}
	if !after {
		if season != nil || episode != nil {
			return NextAsked{}, ErrNotATitle
		}
		return NextAsked{Title: title}, nil
	}
	// A film names no episode, so nothing is asked after one.
	asked, err := ReadAsked(kind, imdb, season, episode)
	if err != nil {
		return NextAsked{}, err
	}
	return NextAsked{Title: title, After: true, Season: asked.Season, Episode: asked.Episode}, nil
}
