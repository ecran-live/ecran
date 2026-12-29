package web

import (
	json "encoding/json/v2"
	"net/http"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// serverInfo answers what this is and which contract it speaks. It says
// nothing of whether the server has an owner, nor which version it is:
// servers that were not kept up are found by that, by anybody who asks.
func (s *Server) serverInfo(w http.ResponseWriter, _ *http.Request, _ *call) {
	writeJSON(w, http.StatusOK, contract.Server{
		Product:  "ecran",
		Contract: domain.ContractVersions,
	})
}

func writeFailure(w http.ResponseWriter, status int, word string) {
	writeJSON(w, status, contract.Failure{Error: contract.FailureWord{Word: word}})
}

func writeJSON(w http.ResponseWriter, status int, answer any) {
	body, err := json.Marshal(answer)
	if err != nil {
		http.Error(w, "", http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	w.Write(body)
}
