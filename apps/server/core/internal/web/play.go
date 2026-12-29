package web

import (
	"context"
	"errors"
	"net/http"
	"strconv"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// A play: a version's bytes, for whoever hands back its reference in the
// play's address. Every player can fetch an address; not every player can
// send a header. The reference is the server's own, sealed for one device,
// and is looked up at every request; no credential and no cookie is read.
//
// The answer is the server's short list (a status of three, a length, a
// range, a type of a few) and the bytes, passed on as they come. A play that
// flows has no end; a minute in which the device takes nothing, or the
// plugin sends nothing, ends it. Once bytes have begun, a failure can only
// be the connection's end, short of the length the device was told.

// playBuffer is how much of a play is passed on at a time.
const playBuffer = 32 << 10

func (s *Server) play(w http.ResponseWriter, r *http.Request, c *call) {
	var sealed contract.Bytes
	if sealed.UnmarshalText([]byte(r.PathValue("play"))) != nil {
		writeFailure(w, http.StatusForbidden, contract.Refused)
		return
	}
	writing := http.NewResponseController(w)
	// The plugin may hold its head while it fetches the bytes: Go would
	// otherwise end the connection under it.
	writing.SetWriteDeadline(time.Now().Add(s.limits.PlayHead))
	played, err := s.plays.Play(r.Context(), sealed, c.from.String(), r.Method, r.Header.Get("Range"))
	if err != nil {
		s.notPlayed(w, err)
		return
	}
	defer played.Done()

	header := w.Header()
	header.Set("Accept-Ranges", "bytes")
	if played.Range != "" {
		header.Set("Content-Range", played.Range)
	}
	if played.Status != http.StatusRequestedRangeNotSatisfiable {
		header.Set("Content-Type", played.Type)
		header.Set("Content-Length", strconv.FormatInt(played.Length, 10))
	}
	w.WriteHeader(played.Status)
	if played.Body == nil {
		return
	}

	buffer := make([]byte, playBuffer)
	for {
		n, err := played.Body.Read(buffer)
		if n > 0 {
			// A minute for these bytes to be taken: a device that takes
			// nothing for longer has its connection ended.
			writing.SetWriteDeadline(time.Now().Add(s.limits.Playing))
			if _, err := w.Write(buffer[:n]); err != nil {
				return
			}
			if err := writing.Flush(); err != nil {
				return
			}
		}
		if err != nil {
			// The plugin ended, ended short, stopped, or the play was cut.
			// Go ends a connection whose answer is short of the length it
			// named, and the plugin's bytes are read short of theirs as an
			// error: the device sees the end of a play cut short as no end.
			return
		}
	}
}

// notPlayed writes the word for a play that has no bytes to send, and how
// long to wait before asking again where there is one.
func (s *Server) notPlayed(w http.ResponseWriter, err error) {
	retry := func() { w.Header().Set("Retry-After", strconv.Itoa(int(domain.PlayRetry.Seconds()))) }
	switch {
	case errors.Is(err, context.Canceled):
		// The device left: there is nobody to tell.
	case errors.Is(err, domain.ErrNotARange):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrGuestOver):
		writeFailure(w, http.StatusForbidden, contract.GuestOver)
	case errors.Is(err, domain.ErrNotPaired), errors.Is(err, domain.ErrNotAReference), errors.Is(err, domain.ErrPlayRefused):
		writeFailure(w, http.StatusForbidden, contract.Refused)
	case errors.Is(err, domain.ErrReferenceEnded), errors.Is(err, domain.ErrVersionGone), errors.Is(err, domain.ErrPlayCut):
		writeFailure(w, http.StatusGone, contract.Ended)
	case errors.Is(err, domain.ErrBusy):
		retry()
		writeFailure(w, http.StatusTooManyRequests, contract.Busy)
	case errors.Is(err, domain.ErrNotYet):
		retry()
		writeFailure(w, http.StatusServiceUnavailable, contract.NotYet)
	case errors.Is(err, domain.ErrUnavailable):
		retry()
		writeFailure(w, http.StatusServiceUnavailable, contract.Unavailable)
	default:
		s.report("playing: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	}
}
