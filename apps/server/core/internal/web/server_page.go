package web

import (
	"net/http"
	"net/netip"
	"runtime"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// The owner's page for the server itself: what it is called, whether the
// devices on the home's network find it, which version it is, what its
// owner is told of a newer one and which releases it follows, the newer
// version's file where something installs it here, whether the server has
// it installed by itself, and where it keeps its records.

// findingRefreshSeconds is how often the page asks again while the server's
// name is tried on the network, and fetchingRefreshSeconds while a newer
// version's file is on its way.
const (
	findingRefreshSeconds  = 2
	fetchingRefreshSeconds = 5
)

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
	// NoFile is why the newer version's file was not kept, in the server's
	// own sentence; Fetches that it is fetched by itself; MayInstall that
	// the button to install is shown, which it is not for a moment after a
	// press; and Plays how many plays flow now, which an install cuts.
	NoFile     string
	Fetches    bool
	MayInstall bool
	Plays      int
	// InstallsItself: its owner switched on that a fetched version is
	// installed by the server's own word too; QuietMinutes how long no
	// device must have played for that. ItselfNow: the server said that word
	// by itself a moment ago; ItselfStuck: it said it, and still runs.
	InstallsItself bool
	QuietMinutes   int
	ItselfNow      bool
	ItselfStuck    bool
}

// networkView is one network of the machine's.
type networkView struct {
	Network   string
	At        []string
	Announced bool
	Why       domain.NotFoundWhy
}

func selfOf(state acts.ServerState, now time.Time, plays int) selfView {
	finding := state.Finding
	v := selfView{ServerState: state, System: runtime.GOOS, Found: finding.Found(), Hindered: finding.Hindered(), Refused: finding.Refused(),
		Numbered: finding.Name != "" && finding.Name != state.Name, Feed: domain.UpdatesHost, Given: givenOf(state.Updates.Given),
		Fetches: state.Updates.Fetch == domain.FetchItself, Plays: plays}
	if why := state.Updates.Why; why != nil {
		v.NoNews = why.Error()
	}
	if why := state.Updates.FetchWhy; why != nil {
		v.NoFile = why.Error()
	}
	// A press is passed on once: the button is back where nothing
	// installed within the time two presses are apart.
	asked := state.Updates.InstallAsked
	v.MayInstall = state.Updates.Ready() && (asked.IsZero() || !now.Before(asked.Add(domain.UpdatesApart)))
	v.InstallsItself, v.QuietMinutes = state.Updates.Install == domain.InstallItself, int(domain.InstallQuiet/time.Minute)
	if state.Updates.TriedItself() {
		v.ItselfNow = now.Before(state.Updates.Tried.At.Add(domain.UpdatesApart))
		v.ItselfStuck = !v.ItselfNow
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
	// An install cuts what plays: the page says how many plays there are,
	// and never what.
	playing, _ := s.devices.Playing(c.token)
	v := view{Title: "This server", Error: problem, Self: selfOf(state, s.clock.Now(), len(playing)), Typed: typed}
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
	// A file is on its way: the page says when it is kept.
	if !state.Updates.Fetching.IsNone() && v.Refresh == 0 {
		v.Refresh = fetchingRefreshSeconds
	}
	s.draw(w, c, status, "server", v)
}

// updatesPlace is where the page says of the updates.
const updatesPlace = "/server#updates"

// updatesForm keeps what the owner chose of the updates: what to be told
// of, which releases to follow, and where something installs a newer
// version here, whether its file is fetched and whether it is installed by
// itself.
func (s *Server) updatesForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.self.ChooseUpdates(c.token, r.PostForm.Get("check"), r.PostForm.Get("channel"), r.PostForm.Get("fetch"), r.PostForm.Get("install")); err != nil {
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

// updatesFetchForm has the newer version's file fetched now.
func (s *Server) updatesFetchForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.self.FetchUpdate(c.token); err != nil {
		status, text := s.explain(w, err)
		s.drawServer(w, status, c, "", text)
		return
	}
	http.Redirect(w, r, updatesPlace, http.StatusSeeOther)
}

// updatesInstallForm passes the owner's word on, that the newer version
// that was fetched be installed now.
func (s *Server) updatesInstallForm(w http.ResponseWriter, r *http.Request, c *call) {
	if !s.form(w, r) {
		return
	}
	if err := s.self.InstallUpdate(c.token); err != nil {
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
