package acts

import (
	"context"
	"errors"

	"ecran.live/server/internal/domain"
)

// Next are the acts on what a press does: what a profile has to go on with,
// what a title's Play means for it or what follows an episode, and what it
// has finished. A device asks, and every device of the same people is told
// the same; an app draws the answer and words it, and works none of it out.
//
// Each reads where the profile's films and episodes stand and what the
// catalogue says of a series' episodes, and the rules are the domain's
// (domain/next.go). Nothing is kept for it and nothing is written: asking
// changes nothing. What a device may ask of is looked up at every use, as a
// place is: a profile of whose the device is, or it is none.
//
// A server with no catalogue to ask reads, in the catalogue's place, what
// its own folders hold (Catalogue.held): the episode that follows one is the
// next there is a file of. Of a series its folders hold nothing of it knows
// no order of episodes and guesses none: such a series has no line that
// follows an episode, is not among what was finished, and its Play is
// answered with "no catalogue". What the places alone say (a film or an
// episode that was left, a film that was finished) is said whatever the
// catalogue is. A guest's asks are counted where one reaches the catalogue's
// source, as its other asks of the catalogue are, and not otherwise.
type Next struct {
	watched   *Standings
	catalogue *Catalogue
	clock     domain.Clock
}

// NewNext puts the acts together.
func NewNext(watched *Standings, catalogue *Catalogue, clock domain.Clock) *Next {
	return &Next{watched: watched, catalogue: catalogue, clock: clock}
}

// nextOf is what the three read: whose guest the device is, the language,
// the catalogue's key, or that there is no catalogue to ask (keyless), and
// the profile's last plays.
type nextOf struct {
	guest    *domain.Guest
	language string
	key      string
	keyless  bool
	latest   []domain.Standing
}

func (n *Next) of(device domain.Device, profile, language string) (nextOf, error) {
	guest, err := n.watched.guests.held(device)
	if err != nil {
		return nextOf{}, err
	}
	if language, err = domain.ReadAppLanguage(language); err != nil {
		return nextOf{}, err
	}
	latest, err := n.watched.latest(device, profile)
	if err != nil {
		return nextOf{}, err
	}
	key, err := n.catalogue.key()
	if errors.Is(err, domain.ErrNoCatalogue) {
		return nextOf{guest: guest, language: language, keyless: true, latest: latest}, nil
	}
	if err != nil {
		return nextOf{}, err
	}
	return nextOf{guest: guest, language: language, key: key, latest: latest}, nil
}

// known asks the catalogue of some titles and hands the rules what it said;
// where there is no catalogue to ask, what the server's own folders hold of
// each, and nobody is asked.
func (n *Next) known(ctx context.Context, of nextOf, titles []domain.Title) (domain.CatalogueKnown, error) {
	if of.keyless {
		return func(title domain.Title) (domain.CatalogueTitle, bool) {
			held, err := n.catalogue.held(of.guest, title)
			return held, err == nil
		}, nil
	}
	said, err := n.catalogue.titlesOf(ctx, of.guest, of.key, titles, of.language)
	if err != nil {
		return nil, err
	}
	return func(title domain.Title) (domain.CatalogueTitle, bool) {
		known, has := said[title]
		return known, has
	}, nil
}

// Continuing is what a profile has to go on with, for a device of whose it
// is: its lines in the order they are drawn in.
func (n *Next) Continuing(ctx context.Context, device domain.Device, profile, language string) ([]domain.ContinuingLine, error) {
	of, err := n.of(device, profile, language)
	if err != nil {
		return nil, err
	}
	known, err := n.known(ctx, of, domain.ContinuingAsks(of.latest))
	if err != nil {
		return nil, err
	}
	return domain.Continuing(of.latest, known, n.clock.Now()), nil
}

// NextSaid is what a device asks of what plays next: a title, and with
// After an episode of it.
type NextSaid struct {
	Kind, IMDb      string
	After           bool
	Season, Episode *int
	Language        string
}

// Play is what a title's Play means for a profile, or what follows an
// episode, for a device of whose the profile is.
func (n *Next) Play(ctx context.Context, device domain.Device, profile string, said NextSaid) (domain.NextPlay, error) {
	if _, err := n.watched.guests.held(device); err != nil {
		return domain.NextPlay{}, err
	}
	// What was asked is held before anything is looked up.
	asked, err := domain.ReadNextAsked(said.Kind, said.IMDb, said.After, said.Season, said.Episode)
	if err != nil {
		return domain.NextPlay{}, err
	}
	of, err := n.of(device, profile, said.Language)
	if err != nil {
		return domain.NextPlay{}, err
	}
	if asked.Kind == domain.Movie {
		return domain.PlayOfFilm(asked.Title, of.latest), nil
	}
	var series domain.CatalogueTitle
	if of.keyless {
		// A series the folders hold nothing of has no order to be said.
		series, err = n.catalogue.held(of.guest, asked.Title)
	} else {
		series, err = n.catalogue.titleOf(ctx, of.guest, of.key, asked.Title, of.language)
	}
	if err != nil {
		return domain.NextPlay{}, err
	}
	now := n.clock.Now()
	if asked.After {
		return domain.PlayAfter(series, asked.Season, asked.Episode, now), nil
	}
	return domain.PlayOfSeries(series, of.latest, now), nil
}

// Watched is what a profile has finished, for a device of whose it is: the
// one finished last first.
func (n *Next) Watched(ctx context.Context, device domain.Device, profile, language string) ([]domain.WatchedTitle, error) {
	of, err := n.of(device, profile, language)
	if err != nil {
		return nil, err
	}
	known, err := n.known(ctx, of, domain.WatchedAsks(of.latest))
	if err != nil {
		return nil, err
	}
	return domain.Watched(of.latest, known, n.clock.Now()), nil
}
