package web

import (
	"errors"
	"net/http"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// A first start from an app: what the first start's own page does for a
// browser, for an app that can show that page over a connection it holds to
// the server's key. All three are answered at home alone, as the page is.

// firstStartPath begins the three paths of a first start from an app.
const firstStartPath = contractPath + "first-start"

// firstStart tells an app where the server stands with its owner: what its
// own page says to any browser that opens it there.
func (s *Server) firstStart(w http.ResponseWriter, _ *http.Request, _ *call) {
	state := contract.FirstStartOwned
	switch s.owner.State() {
	case acts.Unclaimed:
		state = contract.FirstStartOpen
	case acts.Closed:
		state = contract.FirstStartClosed
	}
	writeJSON(w, http.StatusOK, contract.FirstStart{State: state})
}

// firstStartAsk is an app asking with the word it was typed. Whatever
// stands against it, the answer is the same refusal.
func (s *Server) firstStartAsk(w http.ResponseWriter, r *http.Request, _ *call) {
	var ask contract.PairingAsk
	if !s.message(w, r, &ask) {
		return
	}
	message, proof, err := s.pairing.AskFirst(ask.Session, ask.Message)
	switch {
	case errors.Is(err, domain.ErrNotAMessage):
		writeFailure(w, http.StatusBadRequest, contract.Refused)
	case errors.Is(err, domain.ErrFirstStartClosed), errors.Is(err, domain.ErrNoPairing):
		writeFailure(w, http.StatusForbidden, contract.Refused)
	case err != nil:
		s.report("answering an app at a first start: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	default:
		writeJSON(w, http.StatusOK, contract.PairingAnswer{State: contract.Answered, Message: message, Proof: proof})
	}
}

// firstStartProof is an app showing that it holds the word.
func (s *Server) firstStartProof(w http.ResponseWriter, r *http.Request, _ *call) {
	var proof contract.PairingProof
	if !s.message(w, r, &proof) {
		return
	}
	sealed, err := s.pairing.ProveFirst(proof.Session, proof.Proof, proof.Sealed)
	switch {
	case errors.Is(err, domain.ErrNoPairing), errors.Is(err, domain.ErrFirstStartClosed), errors.Is(err, domain.ErrNotAName), errors.Is(err, domain.ErrTooManyDevices):
		writeFailure(w, http.StatusForbidden, contract.Refused)
	case err != nil:
		s.report("pairing a first start's device: %v", err)
		writeFailure(w, http.StatusInternalServerError, contract.Failed)
	default:
		writeJSON(w, http.StatusOK, contract.PairingDone{Sealed: sealed})
	}
}
