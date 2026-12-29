package web

import (
	"net/http"
)

// The owner's pages for the plugins: the list, of the service plugins and
// of the file plugins, taking a service plugin out, and turning a named one
// on.

func (s *Server) pluginsPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawPlugins(w, http.StatusOK, c, "")
}

func (s *Server) drawPlugins(w http.ResponseWriter, status int, c *call, problem string) {
	plugins, err := s.plugins.All(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	files, err := s.filesOf(c)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	s.draw(w, c, status, "plugins", view{Title: "Plugins", Error: problem, Plugins: plugins, Files: files, FilesOn: s.files.On()})
}

func (s *Server) takeOutForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.plugins.TakeOut(c.token, r.PostForm.Get("name")); err != nil {
		status, text := s.explain(w, err)
		s.drawPlugins(w, status, c, text)
		return
	}
	http.Redirect(w, r, "/plugins", http.StatusSeeOther)
}

func (s *Server) turnOnPage(w http.ResponseWriter, r *http.Request, c *call) {
	s.drawTurnOn(w, r, http.StatusOK, c, "")
}

func (s *Server) drawTurnOn(w http.ResponseWriter, r *http.Request, status int, c *call, problem string) {
	offers, err := s.plugins.Offered(r.Context(), c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	s.draw(w, c, status, "plugins-on", view{Title: "Turn a plugin on", Error: problem, Offers: offers})
}

func (s *Server) turnOnForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.plugins.TurnOn(r.Context(), c.token, r.PostForm.Get("name")); err != nil {
		status, text := s.explain(w, err)
		s.drawTurnOn(w, r, status, c, text)
		return
	}
	http.Redirect(w, r, "/plugins", http.StatusSeeOther)
}
