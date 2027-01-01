package web

import (
	"net/http"
	"strings"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
)

// Server is the server's HTTP side.
type Server struct {
	owner   *acts.Owner
	pairing *acts.Pairing
	devices *acts.Devices
	guests  *acts.Guests
	// people are the profiles: who watches, the home's people and those
	// under a guest.
	people *acts.Profiles
	// watched is where each profile's films and episodes stand, the
	// history of its plays, its list and what it chose.
	watched *acts.Standings
	plugins *acts.Plugins
	// files are the file plugins: what the owner pastes, approves and tries.
	files *acts.Files
	plays *acts.Plays
	// collection is the collection's folders: named when the server was
	// started, or by the owner at the page.
	collection *acts.Collection
	// self is the server itself: what it is called, for the owner and for
	// whoever a link brings to it, and how it is found.
	self *acts.Server
	// catalogue is what an app shows of a title: the source's key, and the
	// copy of what it said.
	catalogue *acts.Catalogue
	// next is what a press does: what a profile has to go on with, what
	// plays next, what it has finished.
	next    *acts.Next
	origins Origins
	callers Callers
	limits  Limits
	clock   domain.Clock
	// report is told what went wrong inside the server; never a password or
	// a word somebody sent.
	report func(format string, args ...any)
}

// New is the HTTP side over the acts, with the limits its HTTP server is
// given.
func New(self *acts.Server, owner *acts.Owner, pairing *acts.Pairing, devices *acts.Devices, guests *acts.Guests, people *acts.Profiles, watched *acts.Standings, plugins *acts.Plugins, files *acts.Files,
	plays *acts.Plays, collection *acts.Collection, catalogue *acts.Catalogue, next *acts.Next, origins Origins, callers Callers, limits Limits, clock domain.Clock, report func(format string, args ...any)) *Server {
	return &Server{self: self, owner: owner, pairing: pairing, devices: devices, guests: guests, people: people, watched: watched, plugins: plugins, files: files, plays: plays,
		collection: collection, catalogue: catalogue, next: next, origins: origins, callers: callers, limits: limits, clock: clock, report: report}
}

// Route is one thing the server answers: a method, a path, the door it
// stands behind.
type Route struct {
	Method string
	Path   string
	Door   Door
	serve  func(http.ResponseWriter, *http.Request, *call)
}

// Routes are everything the server answers. What is not here is not found.
//
// A route with GET changes nothing. Every other route of the page's is
// taken only from a page of the server's own; an app's route is held by its
// credential, or, for the two steps of a pairing, by its own bounds.
func (s *Server) Routes() []Route {
	return []Route{
		// The contract, for an app.
		{http.MethodGet, "/v1/server", Nobody, s.serverInfo},
		{http.MethodPost, "/v1/pairing", AnyDevice, s.pairingAsk},
		{http.MethodPost, "/v1/pairing/proof", AnyDevice, s.pairingProof},
		{http.MethodGet, firstStartPath, AnyDevice, s.firstStart},
		{http.MethodPost, firstStartPath, AnyDevice, s.firstStartAsk},
		{http.MethodPost, firstStartPath + "/proof", AnyDevice, s.firstStartProof},
		{http.MethodGet, "/v1/device", ADevice, s.deviceInfo},
		{http.MethodPost, "/v1/versions", ADevice, s.versions},
		{http.MethodPost, "/v1/skip", ADevice, s.skip},
		{http.MethodPost, "/v1/started", ADevice, s.started},
		{http.MethodGet, "/v1/rows", ADevice, s.rows},
		{http.MethodGet, "/v1/profiles", ADevice, s.profiles},
		{http.MethodPut, "/v1/profiles/{profile}", ADevice, s.keepProfile},
		{http.MethodDelete, "/v1/profiles/{profile}", ADevice, s.removeProfile},
		{http.MethodGet, "/v1/profiles/{profile}/places", ADevice, s.placesSince},
		{http.MethodPost, "/v1/profiles/{profile}/places", ADevice, s.placesTold},
		{http.MethodGet, "/v1/profiles/{profile}/history", ADevice, s.history},
		{http.MethodDelete, "/v1/profiles/{profile}/history", ADevice, s.forgetHistory},
		{http.MethodDelete, "/v1/profiles/{profile}/history/{line}", ADevice, s.forgetHistoryLine},
		{http.MethodGet, "/v1/profiles/{profile}/list", ADevice, s.listSince},
		{http.MethodPost, "/v1/profiles/{profile}/list", ADevice, s.listTold},
		{http.MethodGet, "/v1/profiles/{profile}/choices", ADevice, s.choicesSince},
		{http.MethodPost, "/v1/profiles/{profile}/choices", ADevice, s.choicesTold},
		{http.MethodGet, "/v1/profiles/{profile}/continuing", ADevice, s.continuing},
		{http.MethodPost, "/v1/profiles/{profile}/next", ADevice, s.nextPlay},
		{http.MethodGet, "/v1/profiles/{profile}/watched", ADevice, s.watchedTitles},
		{http.MethodGet, "/v1/titles/{title}", ADevice, s.title},
		{http.MethodGet, "/v1/pictures/{title}/{picture}", ADevice, s.picture},
		{http.MethodGet, "/v1/pictures/{title}/{season}/{episode}", ADevice, s.episodePicture},
		{http.MethodGet, "/v1/shelves", ADevice, s.shelves},
		{http.MethodGet, "/v1/shelves/{shelf}", ADevice, s.shelf},
		{http.MethodPost, "/v1/search", ADevice, s.search},
		{http.MethodGet, "/v1/play/{play}", APlay, s.play},
		{http.MethodHead, "/v1/play/{play}", APlay, s.play},

		// The owner's page.
		{http.MethodGet, "/{$}", Nobody, s.home},
		{http.MethodGet, stylePath, Nobody, s.style},
		{http.MethodPost, "/claim", Nobody, s.claim},
		{http.MethodPost, "/sign-in", Nobody, s.signInForm},
		{http.MethodPost, "/sign-out", TheOwner, s.signOutForm},
		{http.MethodGet, "/confirm", TheOwner, s.confirmPage},
		{http.MethodPost, "/confirm", TheOwner, s.confirmForm},
		{http.MethodGet, "/password", TheOwnerJustAsked, s.passwordPage},
		{http.MethodPost, "/password", TheOwnerJustAsked, s.passwordForm},
		{http.MethodGet, "/devices", TheOwner, s.devicesPage},
		{http.MethodPost, "/devices/take-back", TheOwner, s.takeBackForm},
		{http.MethodGet, "/devices/pair", TheOwnerJustAsked, s.pairPage},
		{http.MethodPost, "/devices/pair", TheOwnerJustAsked, s.pairForm},
		{http.MethodGet, "/guests", TheOwner, s.guestsPage},
		{http.MethodPost, "/guests/take-back", TheOwner, s.takeGuestBackForm},
		{http.MethodPost, "/guests/unlink", TheOwner, s.unlinkForm},
		{http.MethodGet, "/guests/new", TheOwnerJustAsked, s.letInPage},
		{http.MethodPost, "/guests/new", TheOwnerJustAsked, s.letInForm},
		{http.MethodGet, "/guests/{guest}", TheOwnerJustAsked, s.guestPage},
		{http.MethodPost, "/guests/{guest}", TheOwnerJustAsked, s.guestForm},
		{http.MethodPost, "/guests/{guest}/link", TheOwnerJustAsked, s.linkForm},
		{http.MethodGet, "/people", TheOwner, s.peoplePage},
		{http.MethodPost, "/people/forget", TheOwner, s.forgetProfileForm},
		{http.MethodGet, "/plugins", TheOwner, s.pluginsPage},
		{http.MethodPost, "/plugins/take-out", TheOwner, s.takeOutForm},
		{http.MethodGet, "/plugins/on", TheOwnerJustAsked, s.turnOnPage},
		{http.MethodPost, "/plugins/on", TheOwnerJustAsked, s.turnOnForm},
		{http.MethodGet, filePath, TheOwner, s.filePage},
		{http.MethodPost, filePath, TheOwner, s.fileForm},
		{http.MethodPost, fileApprovePath, TheOwner, s.fileApproveForm},
		{http.MethodPost, "/plugins/file/try", TheOwner, s.fileTryForm},
		{http.MethodPost, "/plugins/file/take-out", TheOwner, s.fileTakeOutForm},
		{http.MethodGet, "/collection", TheOwner, s.collectionPage},
		{http.MethodPost, "/collection/read", TheOwner, s.readAgainForm},
		{http.MethodPost, "/collection/match", TheOwner, s.matchForm},
		{http.MethodPost, "/collection/forget", TheOwner, s.forgetForm},
		{http.MethodGet, addFolderPath, TheOwnerJustAsked, s.addFolderPage},
		{http.MethodPost, addFolderPath, TheOwner, s.addFolderForm},
		{http.MethodPost, "/collection/folders/remove", TheOwner, s.removeFolderForm},
		{http.MethodGet, "/catalogue", TheOwner, s.cataloguePage},
		{http.MethodPost, "/catalogue/key", TheOwner, s.catalogueKeyForm},
		{http.MethodPost, "/catalogue/key/take-out", TheOwner, s.catalogueTakeOutForm},
		{http.MethodPost, "/catalogue/throw-away", TheOwner, s.catalogueThrowAwayForm},
		{http.MethodGet, "/server", TheOwner, s.serverPage},
		{http.MethodPost, "/server/name", TheOwner, s.nameForm},
		{http.MethodPost, "/server/updates", TheOwner, s.updatesForm},
		{http.MethodPost, "/server/updates/ask", TheOwner, s.updatesAskForm},
		{http.MethodPost, "/server/updates/fetch", TheOwner, s.updatesFetchForm},
		{http.MethodPost, "/server/updates/install", TheOwner, s.updatesInstallForm},

		// The page a guest's link opens.
		{http.MethodGet, invitePath + "{invitation}", ALink, s.invitePage},
		{http.MethodPost, invitePath + "{invitation}", ALink, s.inviteForm},
	}
}

// at says whether a path is this route's: the same, but for a part the route
// leaves open, which may be an id of the server's own making and nothing
// else.
func (r Route) at(path string) bool {
	parts, given := strings.Split(r.Path, "/"), strings.Split(path, "/")
	if len(parts) != len(given) {
		return false
	}
	for i, part := range parts {
		if strings.HasPrefix(part, "{") {
			if given[i] == "" || strings.Trim(given[i], idLetters) != "" {
				return false
			}
		} else if part != given[i] {
			return false
		}
	}
	return true
}

// stylePath is the style sheet every page of the server's is drawn with.
const stylePath = "/static/style.css"

// AtHomeAlone says whether a route is answered only to who asks from the
// home's network, or from where the operator said beside it: the owner's
// pages, the two acts that make an owner or a sign-in, and a first start
// from an app, which is the first of those two by another way. The
// contract's other routes, a guest's link and the style sheet its page is
// drawn with are answered wherever they are asked from.
func (r Route) AtHomeAlone() bool {
	if strings.HasPrefix(r.Path, firstStartPath) {
		return true
	}
	return !strings.HasPrefix(r.Path, contractPath) && r.Door != ALink && r.Path != stylePath
}

// formMost is the most that is read of a form sent to a route: a form's, but
// for the two that carry a file plugin's text.
func (r Route) formMost() int64 {
	if r.Path == filePath || r.Path == fileApprovePath {
		return maxFileFormBytes
	}
	return maxFormBytes
}

// contractPath begins every path of the contract's.
const contractPath = "/v1/"

// idLetters are what an id of the server's is written with.
const idLetters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

// Handler is the whole of it: every request passes the policy and the
// Host's guard, is placed, and then passes its route's own door.
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	for _, route := range s.Routes() {
		mux.Handle(route.Method+" "+route.Path, s.through(route))
	}
	routed := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if _, pattern := mux.Handler(r); pattern == "" {
			fail(w, r, http.StatusNotFound, "not-found", "There is nothing here.")
			return
		}
		mux.ServeHTTP(w, r)
	})
	return policy(s.heldToHost(s.placed(routed)))
}

// fail answers a request that is not served: in the contract's shape under
// /v1, in plain words elsewhere.
func fail(w http.ResponseWriter, r *http.Request, status int, word, text string) {
	if strings.HasPrefix(r.URL.Path, contractPath) {
		writeFailure(w, status, word)
		return
	}
	w.Header().Set("Content-Type", "text/plain; charset=utf-8")
	w.WriteHeader(status)
	w.Write([]byte(text + "\n"))
}
