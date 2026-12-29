package web

import (
	"context"
	"net/http"
	"strings"

	"ecran.live/server/internal/domain"
)

// contentPolicy lets a page of the server's load its own style sheet and
// send its forms to the server, and nothing else: no script from anywhere,
// no frame around it.
const contentPolicy = "default-src 'none'; style-src 'self'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'"

// policy sets the headers every answer carries.
func policy(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("Content-Security-Policy", contentPolicy)
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("X-Frame-Options", "DENY")
		// Not "no-referrer": with it a browser sends "Origin: null" on the
		// server's own forms, and the origin could not be checked.
		h.Set("Referrer-Policy", "same-origin")
		h.Set("Cross-Origin-Opener-Policy", "same-origin")
		h.Set("Cross-Origin-Resource-Policy", "same-origin")
		h.Set("Cache-Control", "no-store")
		next.ServeHTTP(w, r)
	})
}

// heldToHost turns away a request whose Host the server does not answer to.
func (s *Server) heldToHost(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !s.origins.Answers(r.Host) {
			fail(w, r, http.StatusForbidden, "refused",
				"This server does not answer to that name. Reach it by its address, or have whoever runs it add the name to ECRAN_ORIGINS.")
			return
		}
		next.ServeHTTP(w, r)
	})
}

// placedKey is where a request's caller is kept on its way to its route.
type placedKey struct{}

// placed finds where a request came from, once, before its route.
//
// Two requests end here. One that says a proxy passed it on, from an address
// that is no proxy's of the server's. And one under a name the operator gave
// with https:// that the proxy did not pass on: the name says that what
// comes under it came encrypted, and only the proxy can know that.
func (s *Server) placed(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		from, passed, err := s.callers.of(r)
		if err != nil {
			fail(w, r, http.StatusForbidden, "refused",
				"This request was passed on by a proxy this server was not told of. Whoever runs the server names where the proxy connects from in ECRAN_PROXY.")
			return
		}
		if r.TLS == nil && !passed && s.origins.encryptedName(r.Host) {
			fail(w, r, http.StatusForbidden, "refused", "Under that name this server answers through its proxy alone.")
			return
		}
		next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), placedKey{}, from)))
	})
}

// cameFrom is where a request came from, as placed found it.
func cameFrom(r *http.Request) domain.From {
	from, _ := r.Context().Value(placedKey{}).(domain.From)
	return from
}

// fromOwnPage says whether a request that changes something was sent by a
// page of this server's own. A browser says where a request came from in
// Sec-Fetch-Site; one that does not is held to its Origin. A request that
// says neither is not from a page of the server's.
func fromOwnPage(r *http.Request, own string) bool {
	if site := r.Header.Get("Sec-Fetch-Site"); site != "" {
		return site == "same-origin"
	}
	origin := r.Header.Get("Origin")
	return origin != "" && strings.EqualFold(origin, own)
}
