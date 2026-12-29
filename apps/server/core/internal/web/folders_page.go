package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/domain"
)

// The owner's pages for the collection's folders: the machine's folders
// walked to find one, one added on the password its form carries, and one
// removed.
//
// The walk shows the names of the folders on the server's machine, so it
// stands behind the password given a moment ago. A folder's name is
// somebody else's text, and is drawn as text; the folder walked into is in
// the address as a query, and never part of the path.

// addFolderPath is where a folder is found and added.
const addFolderPath = "/collection/folders/add"

func (s *Server) addFolderPage(w http.ResponseWriter, r *http.Request, c *call) {
	s.drawAddFolder(w, http.StatusOK, c, r.URL.Query().Get("at"), "", "")
}

// drawAddFolder draws the walk at a folder, with what went wrong and what
// was typed. A folder that is none is said, and the walk begins again; with
// the password given too long ago the form is drawn without the list.
func (s *Server) drawAddFolder(w http.ResponseWriter, status int, c *call, at, typed, problem string) {
	walked, err := s.collection.Walk(c.token, at)
	if err != nil && at != "" && (errors.Is(err, domain.ErrNotAFolder) || errors.Is(err, domain.ErrFolderNotThere)) {
		if problem == "" {
			status, problem = s.explain(w, err)
		}
		walked, err = s.collection.Walk(c.token, "")
	}
	v := view{Title: "Add a folder", Error: problem, Walked: walked, Typed: typed}
	switch {
	case errors.Is(err, domain.ErrAskAgain):
		v.NoList = true
	case err != nil:
		// The folders are not the page's to name, or nobody is signed in.
		if problem == "" {
			status, problem = s.explain(w, err)
		}
		s.drawCollection(w, status, c, problem)
		return
	}
	if walked.Why != nil {
		v.WalkWhy = sentence(walked.Why)
	}
	if v.Typed == "" {
		v.Typed = walked.At
	}
	s.draw(w, c, status, "folder-add", v)
}

// addFolderForm names a folder, on the password the form carries with it.
func (s *Server) addFolderForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	folder := r.PostForm.Get("folder")
	if _, err := s.collection.AddFolder(c.token, r.PostForm.Get("password"), c.from, folder); err != nil {
		status, text := s.explain(w, err)
		s.drawAddFolder(w, status, c, r.PostForm.Get("at"), folder, text)
		return
	}
	http.Redirect(w, r, "/collection", http.StatusSeeOther)
}

func (s *Server) removeFolderForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.collection.RemoveFolder(c.token, r.PostForm.Get("folder")); err != nil {
		status, text := s.explain(w, err)
		s.drawCollection(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/collection", http.StatusSeeOther)
}
