package web

import (
	"net/http"
)

// The owner's page for the collection: its folders, the files that carry no
// id, an id typed for one, an id forgotten, and the folders read again.

// readingRefreshSeconds is how often the page asks again while the folders
// are read.
const readingRefreshSeconds = 2

func (s *Server) collectionPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawCollection(w, http.StatusOK, c, "")
}

func (s *Server) drawCollection(w http.ResponseWriter, status int, c *call, problem string) {
	state, err := s.collection.State(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	v := view{Title: "Collection", Error: problem, Collection: state}
	if state.Reading {
		v.Refresh = readingRefreshSeconds
	}
	s.draw(w, c, status, "collection", v)
}

func (s *Server) readAgainForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.collection.ReadAgain(c.token); err != nil {
		status, text := s.explain(w, err)
		s.drawCollection(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/collection", http.StatusSeeOther)
}

func (s *Server) matchForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	form := r.PostForm
	if err := s.collection.Match(c.token, form.Get("folder"), form.Get("key"), form.Get("id")); err != nil {
		status, text := s.explain(w, err)
		s.drawCollection(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/collection", http.StatusSeeOther)
}

func (s *Server) forgetForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.collection.Forget(c.token, r.PostForm.Get("folder"), r.PostForm.Get("key")); err != nil {
		status, text := s.explain(w, err)
		s.drawCollection(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/collection", http.StatusSeeOther)
}
