package web

import (
	"errors"
	"net/http"
	"net/url"
	"strings"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// Door is who a route answers.
type Door int

const (
	// Nobody: no credential is asked for. Only the acts that make one, and
	// what tells a caller where it has arrived, stand behind this door.
	Nobody Door = iota
	// TheOwner: a sign-in of the owner's.
	TheOwner
	// TheOwnerJustAsked: a sign-in in which the password was given a moment
	// ago. Every act that widens the server stands behind this door, but
	// for three: a file plugin is approved, a folder of the collection
	// named and the server given a name each by a form that carries the
	// password itself, and those acts take no other word for it.
	TheOwnerJustAsked
	// AnyDevice: an app that has no credential yet. Only the two steps of a
	// pairing stand behind this door, each held by its own bounds, and a
	// first start from an app: where it stands, and its own two steps, held
	// by the first start's tries and minutes and answered at home alone.
	AnyDevice
	// ADevice: a device that was paired, by the credential it sends.
	ADevice
	// APlay: whoever hands back a version's reference in a play's address.
	// No credential and no cookie is read: the reference, which the server
	// sealed for one device, is what is looked up, at every request.
	APlay
	// ALink: whoever opens a guest's link. The secret in the address is what
	// is looked up, by the page's own act; the link pairs one device of that
	// guest's and is then used up.
	ALink
)

// Open says whether a door asks for no credential.
func (d Door) Open() bool {
	return d == Nobody || d == AnyDevice || d == APlay || d == ALink
}

// forAnApp says whether a door's routes are an app's and not the page's. A
// request there is held by its credential or by the route's own bounds: an
// app is no page, and says nothing of an origin. No cookie is read on it,
// so that nothing a browser holds for the owner counts for anything there.
func (d Door) forAnApp() bool {
	return d == AnyDevice || d == ADevice || d == APlay
}

// encrypted says whether a door's routes are answered only over an encrypted
// connection: those that carry what opens something, a device's credential
// or a play's reference. The two steps of a pairing carry nothing that
// does, nor do those of a first start from an app.
func (d Door) encrypted() bool {
	return d == ADevice || d == APlay
}

// Cookie names. Over HTTPS the cookie's name binds it to this one host and
// to HTTPS; a browser refuses that name over plain HTTP, where the cookie
// has the plain one.
const (
	cookieSecure = "__Host-ecran"
	cookiePlain  = "ecran"
)

func (s *Server) cookieName(r *http.Request) string {
	if s.origins.Secure(r) {
		return cookieSecure
	}
	return cookiePlain
}

// token is the sign-in's token a request carries, or nothing.
func (s *Server) token(r *http.Request) string {
	cookie, err := r.Cookie(s.cookieName(r))
	if err != nil {
		return ""
	}
	return cookie.Value
}

// signIn hands a browser its sign-in.
func (s *Server) signIn(w http.ResponseWriter, r *http.Request, token string) {
	http.SetCookie(w, &http.Cookie{
		Name:     s.cookieName(r),
		Value:    token,
		Path:     "/",
		MaxAge:   int(domain.SessionLife.Seconds()),
		HttpOnly: true,
		Secure:   s.origins.Secure(r),
		SameSite: http.SameSiteStrictMode,
	})
}

// signOut takes it back.
func (s *Server) signOut(w http.ResponseWriter, r *http.Request) {
	http.SetCookie(w, &http.Cookie{
		Name:     s.cookieName(r),
		Value:    "",
		Path:     "/",
		MaxAge:   -1,
		HttpOnly: true,
		Secure:   s.origins.Secure(r),
		SameSite: http.SameSiteStrictMode,
	})
}

// call is one request as a route's own code sees it.
type call struct {
	token   string
	session domain.Session
	// device is the device that asks, behind the door ADevice.
	device domain.Device
	// from is where the request came from.
	from domain.From
	// clear says that the request came in plain HTTP from another machine:
	// the page that answers it crosses a network in the clear, and says so.
	clear bool
}

// bearer is the credential a device sends: in a header, never in an address.
func bearer(r *http.Request) string {
	const scheme = "Bearer "
	sent := r.Header.Get("Authorization")
	if len(sent) < len(scheme) || !strings.EqualFold(sent[:len(scheme)], scheme) {
		return ""
	}
	return sent[len(scheme):]
}

// through puts a route behind its guards and its door.
func (s *Server) through(route Route) http.Handler {
	if route.Door.forAnApp() {
		return s.throughForAnApp(route)
	}
	changes := route.Method != http.MethodGet
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		from := cameFrom(r)
		// Before anything is read of it: from outside the home, the owner's
		// pages are not there to be tried.
		if route.AtHomeAlone() && !s.callers.ownerMay(from) {
			fail(w, r, http.StatusForbidden, "refused", "This is an Ecran server. Its own pages are opened from its home's network.")
			return
		}
		// Before anything is read of it: in plain HTTP, to another machine,
		// a page of the owner's and what is typed into it would cross a
		// network in the clear. It is not shown there, unless whoever runs
		// the server said so.
		clear := !from.Here && !s.origins.Secure(r)
		if route.AtHomeAlone() && clear && !s.callers.plain {
			s.drawNotInTheClear(w, r)
			return
		}
		if changes {
			if !fromOwnPage(r, s.origins.Own(r)) {
				fail(w, r, http.StatusForbidden, "refused", "That request did not come from this server's own page.")
				return
			}
			r.Body = http.MaxBytesReader(w, r.Body, route.formMost())
		}
		// A link is taken over HTTPS alone: over plain HTTP whoever listens
		// reads it and may use it first.
		if route.Door == ALink && !s.origins.Secure(r) {
			fail(w, r, http.StatusForbidden, "refused", "An invitation opens over https only. Ask whoever invited you for the link as it was made.")
			return
		}
		c := &call{token: s.token(r), from: from, clear: clear}
		var signedIn bool
		c.session, signedIn = s.owner.Who(c.token)
		switch route.Door {
		case TheOwner, TheOwnerJustAsked:
			if !signedIn {
				if changes {
					fail(w, r, http.StatusForbidden, "refused", "Sign in first.")
				} else {
					http.Redirect(w, r, "/", http.StatusSeeOther)
				}
				return
			}
			if route.Door == TheOwnerJustAsked && !c.session.JustAsked(s.clock.Now()) {
				if changes {
					fail(w, r, http.StatusForbidden, "refused", "Give your password again first.")
				} else {
					http.Redirect(w, r, "/confirm?then="+url.QueryEscape(r.URL.Path), http.StatusSeeOther)
				}
				return
			}
		}
		route.serve(w, r, c)
	})
}

// throughForAnApp puts an app's route behind its door.
func (s *Server) throughForAnApp(route Route) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		r.Body = http.MaxBytesReader(w, r.Body, maxMessageBytes)
		// Before anything it carries is looked at: an app that forgot to
		// encrypt is told so at its first request, and not served for years.
		if route.Door.encrypted() && !s.origins.Secure(r) {
			writeFailure(w, http.StatusForbidden, contract.NotEncrypted)
			return
		}
		c := &call{from: cameFrom(r)}
		// Before anything is read of it: from outside the home, what makes
		// a server somebody's is not there to be tried.
		if route.AtHomeAlone() && !s.callers.ownerMay(c.from) {
			writeFailure(w, http.StatusForbidden, contract.Refused)
			return
		}
		if route.Door == ADevice {
			device, err := s.devices.Who(bearer(r))
			if err != nil {
				if errors.Is(err, domain.ErrGuestOver) {
					writeFailure(w, http.StatusForbidden, contract.GuestOver)
					return
				}
				if !errors.Is(err, domain.ErrNotPaired) {
					s.report("looking a device up: %v", err)
					writeFailure(w, http.StatusInternalServerError, contract.Failed)
					return
				}
				w.Header().Set("WWW-Authenticate", "Bearer")
				writeFailure(w, http.StatusUnauthorized, contract.NotPaired)
				return
			}
			c.device = device
		}
		route.serve(w, r, c)
	})
}
