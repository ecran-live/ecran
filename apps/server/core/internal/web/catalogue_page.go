package web

import (
	"errors"
	"net/http"
	"path/filepath"

	"ecran.live/server/internal/domain"
)

// The owner's page for the catalogue: the key its source is asked with,
// whether the source answers, and how much of what it said is kept. It says
// how many titles and pictures, and never which: what a home looked at is
// nobody's to read off a page.

// catalogueView is the catalogue as its page draws it.
type catalogueView struct {
	domain.Catalogue
	// Refused: the source does not take the key. Silent: it was asked and
	// did not answer. Both of the last ask.
	Refused, Silent bool
	// MB and MostGB are what the copy takes and the most it may; Days how
	// long a thing is kept; Folder where the copy is.
	MB, MostGB, Days int
	Folder           string
}

func (s *Server) catalogueOf(state domain.Catalogue, records string) catalogueView {
	return catalogueView{Catalogue: state,
		Refused: errors.Is(state.Why, domain.ErrCatalogueKeyRefused), Silent: state.Why != nil && !errors.Is(state.Why, domain.ErrCatalogueKeyRefused),
		MB: int((state.Kept.Bytes + 1<<20 - 1) >> 20), MostGB: domain.CatalogueMost >> 30, Days: int(domain.CatalogueKept.Hours() / 24),
		Folder: filepath.Join(records, "catalogue")}
}

func (s *Server) cataloguePage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawCatalogue(w, http.StatusOK, c, "")
}

func (s *Server) drawCatalogue(w http.ResponseWriter, status int, c *call, problem string) {
	state, err := s.catalogue.State(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	records := ""
	if self, err := s.self.State(c.token); err == nil {
		records = self.Records
	}
	s.draw(w, c, status, "catalogue", view{Title: "Catalogue", Error: problem, Catalogue: s.catalogueOf(state, records)})
}

// catalogueKeyForm takes the key the owner pasted, on the password the form
// carries. The key is never drawn back: a form that was refused comes back
// empty.
func (s *Server) catalogueKeyForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.catalogue.KeepKey(r.Context(), c.token, r.PostForm.Get("password"), c.from, r.PostForm.Get("key")); err != nil {
		status, text := s.explain(w, err)
		s.drawCatalogue(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/catalogue", http.StatusSeeOther)
}

func (s *Server) catalogueTakeOutForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.catalogue.RemoveKey(c.token); err != nil {
		status, text := s.explain(w, err)
		s.drawCatalogue(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/catalogue", http.StatusSeeOther)
}

func (s *Server) catalogueThrowAwayForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.catalogue.ThrowAway(c.token); err != nil {
		status, text := s.explain(w, err)
		s.drawCatalogue(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/catalogue", http.StatusSeeOther)
}
