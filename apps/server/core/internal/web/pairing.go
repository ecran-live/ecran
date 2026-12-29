package web

import (
	json "encoding/json/v2"
	"errors"
	"mime"
	"net/http"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What an app asks: the two steps of a pairing, which anybody may take, and
// what a paired device asks of itself.

// pairingAsk is a device asking to be paired. Until the owner typed a code
// the answer is "waiting", and the server keeps nothing of the device.
func (s *Server) pairingAsk(w http.ResponseWriter, r *http.Request, c *call) {
	var ask contract.PairingAsk
	if !s.message(w, r, &ask) {
		return
	}
	answered, message, proof, err := s.pairing.Ask(ask.Session, ask.Message, c.from)
	switch {
	case errors.Is(err, domain.ErrNotAMessage):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case err != nil:
		s.report("answering a device that asks: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	case !answered:
		writeJSON(w, http.StatusOK, contract.PairingAnswer{State: contract.Waiting})
	default:
		writeJSON(w, http.StatusOK, contract.PairingAnswer{State: contract.Answered, Message: message, Proof: proof})
	}
}

// pairingProof is a device showing that it holds the code the owner typed.
// Whatever is wrong with it, the answer is the same refusal.
func (s *Server) pairingProof(w http.ResponseWriter, r *http.Request, _ *call) {
	var proof contract.PairingProof
	if !s.message(w, r, &proof) {
		return
	}
	sealed, err := s.pairing.Prove(proof.Session, proof.Proof, proof.Sealed)
	switch {
	case errors.Is(err, domain.ErrNoPairing), errors.Is(err, domain.ErrNotAName), errors.Is(err, domain.ErrTooManyDevices),
		errors.Is(err, domain.ErrInvitationOver), errors.Is(err, domain.ErrNoSuchGuest):
		writeFailure(w, http.StatusForbidden, contract.Refused)
	case err != nil:
		s.report("pairing a device: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	default:
		writeJSON(w, http.StatusOK, contract.PairingDone{Sealed: sealed})
	}
}

// deviceInfo tells a paired device who it is to the server: how an app
// learns that its credential still stands.
func (s *Server) deviceInfo(w http.ResponseWriter, _ *http.Request, c *call) {
	writeJSON(w, http.StatusOK, contract.Device{Name: c.device.Name, Platform: c.device.Platform, Since: c.device.Since.UTC(), Guest: c.device.Guest != ""})
}

// message reads what an app sent, and answers itself when it cannot be
// read. Only what says it is JSON is read: a page in a browser cannot send
// that to another site without asking the server first, and the server
// answers no such asking.
func (s *Server) message(w http.ResponseWriter, r *http.Request, into any) bool {
	kind, _, _ := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if kind != "application/json" {
		writeFailure(w, http.StatusUnsupportedMediaType, contract.Refused)
		return false
	}
	if err := json.UnmarshalRead(r.Body, into); err != nil {
		var tooLarge *http.MaxBytesError
		if errors.As(err, &tooLarge) {
			writeFailure(w, http.StatusRequestEntityTooLarge, contract.Refused)
		} else {
			writeFailure(w, http.StatusBadRequest, contract.Refused)
		}
		return false
	}
	return true
}
