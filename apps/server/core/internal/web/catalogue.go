package web

import (
	"errors"
	"net/http"
	"strconv"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a paired device asks of the catalogue: a title's words, a picture,
// the shelves of a page, a shelf's titles, and what is found for what
// somebody typed. All but a search are answered from the copy the server
// keeps, and from the source, with the owner's key, where the copy has none.
// A device is told nothing of the source: not its name, not its words for a
// title or a picture, not why it failed.

func (s *Server) title(w http.ResponseWriter, r *http.Request, c *call) {
	s.waitLonger(w)
	query := r.URL.Query()
	said, err := s.catalogue.Title(r.Context(), c.device, query.Get("kind"), r.PathValue("title"), query.Get("language"))
	if err != nil {
		s.catalogueAsked(w, err)
		return
	}
	answer := contract.CatalogueTitle{Kind: string(said.Kind), IDs: contract.IDs{IMDb: said.IMDb}, Name: said.Name, Year: said.Year, Until: said.Until,
		Words: said.Words, Minutes: said.Minutes, Genres: said.Genres, Cast: said.Cast, Directors: said.Directors, Writers: said.Writers,
		Released: said.Released, Countries: said.Countries, Pictures: []string{}}
	if rating, told := said.Rated(); told {
		answer.Rating = &rating
	}
	for _, has := range []struct{ word, reference string }{{domain.PicturePoster, said.Poster}, {domain.PictureWide, said.Wide}, {domain.PictureLogo, said.Logo}} {
		if has.reference != "" {
			answer.Pictures = append(answer.Pictures, has.word)
		}
	}
	for _, season := range said.Seasons {
		one := contract.CatalogueSeason{Number: season.Number, Episodes: make([]contract.CatalogueEpisode, 0, len(season.Episodes))}
		for _, episode := range season.Episodes {
			one.Episodes = append(one.Episodes, contract.CatalogueEpisode{Number: episode.Number, Name: episode.Name, Words: episode.Words,
				Aired: episode.Aired, Minutes: episode.Minutes, Picture: episode.Still != ""})
		}
		answer.Seasons = append(answer.Seasons, one)
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) picture(w http.ResponseWriter, r *http.Request, c *call) {
	asked, err := domain.ReadPictureAsked(r.PathValue("title"), r.PathValue("picture"))
	if err != nil {
		writeFailure(w, http.StatusBadRequest, contract.Refused)
		return
	}
	s.pictureOf(w, r, c, asked)
}

func (s *Server) episodePicture(w http.ResponseWriter, r *http.Request, c *call) {
	season, err := strconv.Atoi(r.PathValue("season"))
	episode, err2 := strconv.Atoi(r.PathValue("episode"))
	asked, err3 := domain.ReadEpisodePictureAsked(r.PathValue("title"), season, episode)
	if err != nil || err2 != nil || err3 != nil {
		writeFailure(w, http.StatusBadRequest, contract.Refused)
		return
	}
	s.pictureOf(w, r, c, asked)
}

// pictureOf answers a picture's bytes: what they are is said by the server,
// from the bytes themselves, and a browser that were handed them would take
// them for nothing else.
func (s *Server) pictureOf(w http.ResponseWriter, r *http.Request, c *call, asked domain.PictureAsked) {
	s.waitLonger(w)
	picture, kind, err := s.catalogue.Picture(r.Context(), c.device, asked, r.URL.Query().Get("language"))
	if err != nil {
		s.catalogueAsked(w, err)
		return
	}
	w.Header().Set("Content-Type", kind)
	w.Header().Set("Content-Length", strconv.Itoa(len(picture)))
	// The device keeps it: a picture of a title changes seldom, and the
	// server's own copy is asked anew within its days.
	w.Header().Set("Cache-Control", "private, max-age=604800")
	w.WriteHeader(http.StatusOK)
	w.Write(picture)
}

func (s *Server) shelves(w http.ResponseWriter, r *http.Request, c *call) {
	shelves, err := s.catalogue.Shelves(c.device, r.URL.Query().Get("page"))
	if err != nil {
		s.catalogueAsked(w, err)
		return
	}
	answer := contract.Shelves{Shelves: make([]contract.ShelfNamed, 0, len(shelves))}
	for _, shelf := range shelves {
		answer.Shelves = append(answer.Shelves, contract.ShelfNamed{ID: shelf.ID, Kind: string(shelf.Kind), Order: string(shelf.Order), Genre: shelf.Genre,
			Anime: shelf.Anime, Year: shelf.Year})
	}
	writeJSON(w, http.StatusOK, answer)
}

func (s *Server) shelf(w http.ResponseWriter, r *http.Request, c *call) {
	s.waitLonger(w)
	shelf, titles, err := s.catalogue.Shelf(r.Context(), c.device, r.PathValue("shelf"), r.URL.Query().Get("language"))
	if err != nil {
		s.catalogueAsked(w, err)
		return
	}
	writeJSON(w, http.StatusOK, contract.Shelf{ID: shelf.ID, Titles: shelfTitles(titles)})
}

// search is asked with what was typed in its body, and never in its
// address: an address is what a proxy in front of the server writes down.
func (s *Server) search(w http.ResponseWriter, r *http.Request, c *call) {
	var ask contract.SearchAsk
	if !s.message(w, r, &ask) {
		return
	}
	s.waitLonger(w)
	found, err := s.catalogue.Search(r.Context(), c.device, ask.Words, ask.Language)
	if err != nil {
		s.catalogueAsked(w, err)
		return
	}
	writeJSON(w, http.StatusOK, contract.Search{Series: shelfTitles(found.Series), Movies: shelfTitles(found.Movies)})
}

// shelfTitles are a shelf's titles as a device is told of them: that there
// is a picture, and nothing of what the source calls it.
func shelfTitles(titles []domain.ShelfTitle) []contract.ShelfTitle {
	told := make([]contract.ShelfTitle, 0, len(titles))
	for _, title := range titles {
		one := contract.ShelfTitle{Kind: string(title.Kind), IDs: contract.IDs{IMDb: title.IMDb}, Name: title.Name, Year: title.Year, Words: title.Words,
			Pictures: []string{}}
		if rating, is := title.Rated(); is {
			one.Rating = &rating
		}
		if title.Poster {
			one.Pictures = append(one.Pictures, domain.PicturePoster)
		}
		if title.Wide {
			one.Pictures = append(one.Pictures, domain.PictureWide)
		}
		told = append(told, one)
	}
	return told
}

// catalogueAsked writes why the catalogue did not answer a device.
func (s *Server) catalogueAsked(w http.ResponseWriter, err error) {
	switch {
	case errors.Is(err, domain.ErrNotATitle), errors.Is(err, domain.ErrNotALanguage), errors.Is(err, domain.ErrNotAPicture), errors.Is(err, domain.ErrNotSearchWords):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrNoCatalogue):
		writeFailure(w, http.StatusNotFound, contract.NoCatalogue)
	case errors.Is(err, domain.ErrNoSuchTitle), errors.Is(err, domain.ErrNoSuchPicture), errors.Is(err, domain.ErrNoSuchShelf):
		writeFailure(w, http.StatusNotFound, contract.NotFound)
	case errors.Is(err, domain.ErrCatalogueSilent), errors.Is(err, domain.ErrCatalogueKeyRefused):
		w.Header().Set("Retry-After", strconv.Itoa(int(domain.CatalogueAgain.Seconds())))
		writeFailure(w, http.StatusServiceUnavailable, contract.Unavailable)
	default:
		s.asked(w, err)
	}
}
