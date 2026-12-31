package web

import (
	"net/http"
	"net/netip"
	"runtime"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's page for the server itself: what it is called, whether the
// devices on the home's network find it, which version it is, what its
// owner is told of a newer one and which releases it follows, and where it
// keeps its records.

// findingRefreshSeconds is how often the page asks again while the server's
// name is tried on the network.
const findingRefreshSeconds = 2

// selfView is the server as its page draws it.
type selfView struct {
	acts.ServerState
	// System is the system the server runs on, as Go names it: what its
	// owner is told to do where the system keeps it from the network differs
	// by it.
	System string
	// Found, Hindered and Refused are what the finding says, and Numbered
	// that the server is listed under another name than it was given.
	Found, Hindered, Refused, Numbered bool
	Networks                           []networkView
	// At are the addresses a device is given by hand.
	At []string
	// Feed is the host the server asks whether a newer version is out,
	// NoNews why its last ask learnt nothing, in the server's own sentence,
	// and Given what an ask that learnt what there is was given.
	Feed   string
	NoNews string
	Given  string
}

// networkView is one network of the machine's.
type networkView struct {
	Network   string
	At        []string
	Announced bool
	Why       domain.NotFoundWhy
}

func selfOf(state acts.ServerState) selfView {
	finding := state.Finding
	v := selfView{ServerState: state, System: runtime.GOOS, Found: finding.Found(), Hindered: finding.Hindered(), Refused: finding.Refused(),
		Numbered: finding.Name != "" && finding.Name != state.Name, Feed: domain.UpdatesHost, Given: givenOf(state.Updates.Given)}
	if why := state.Updates.Why; why != nil {
		v.NoNews = why.Error()
	}
	for _, on := range finding.Networks {
		network := networkView{Network: on.Network, Announced: on.Announced, Why: on.Why}
		for _, address := range on.Addresses {
			network.At = append(network.At, netip.AddrPortFrom(address, finding.Port).String())
		}
		v.At = append(v.At, network.At...)
		v.Networks = append(v.Networks, network)
	}
	return v
}

// givenOf says which lists an ask was given, each of them held to a key of
// the project's before a word of it was read.
func givenOf(given []domain.ReleaseVersion) string {
	switch len(given) {
	case 0:
		return "was told that no release of what this server follows is out yet"
	case 1:
		return "was given the list of version " + given[0].String() + ", signed by a key of the project's"
	}
	return "was given the lists of versions " + given[0].String() + " and " + given[1].String() + ", each signed by a key of the project's"
}

func (s *Server) serverPage(w http.ResponseWriter, _ *http.Request, c *call) {
	s.drawServer(w, http.StatusOK, c, "", "")
}

func (s *Server) drawServer(w http.ResponseWriter, status int, c *call, typed, problem string) {
	state, err := s.self.State(c.token)
	if err != nil {
		status, problem = s.explain(w, err)
	}
	v := view{Title: "This server", Error: problem, Self: selfOf(state), Typed: typed}
	if v.Typed == "" {
		v.Typed = state.Name
	}
	// Its name is being tried: a second or two, and the page says more.
	if f := state.Finding; !f.Off && !f.Alone && !f.Found() && !f.Hindered() {
		v.Refresh = findingRefreshSeconds
	}
	// The update feed is being asked: seconds, and the page says what it
	// gave.
	if state.Updates.Asks() && state.Updates.Asking && v.Refresh == 0 {
		v.Refresh = findingRefreshSeconds
	}
	s.draw(w, c, status, "server", v)
}

// updatesPlace is where the page says of the updates.
const updatesPlace = "/server#updates"

// updatesForm keeps what the owner chose of the updates: what to be told
// of, and which releases to follow.
func (s *Server) updatesForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.self.ChooseUpdates(c.token, r.PostForm.Get("check"), r.PostForm.Get("channel")); err != nil {
		status, text := s.explain(w, err)
		s.drawServer(w, status, c, "", text)
		return
	}
	http.Redirect(w, r, updatesPlace, http.StatusSeeOther)
}

// updatesAskForm has the update feed asked now, where two asks may be.
func (s *Server) updatesAskForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.self.AskForUpdates(c.token); err != nil {
		status, text := s.explain(w, err)
		s.drawServer(w, status, c, "", text)
		return
	}
	http.Redirect(w, r, updatesPlace, http.StatusSeeOther)
}

// nameForm gives the server a name, on the password the form carries.
func (s *Server) nameForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	name := r.PostForm.Get("name")
	if err := s.self.Rename(c.token, r.PostForm.Get("password"), c.from, name); err != nil {
		status, text := s.explain(w, err)
		s.drawServer(w, status, c, name, text)
		return
	}
	http.Redirect(w, r, "/server", http.StatusSeeOther)
}
