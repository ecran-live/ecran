package plugins

import (
	"encoding/json/jsontext"
	json "encoding/json/v2"
	"errors"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a file plugin says is read here as a service plugin's answers are:
// into the contract's own type, strictly, and from there member by member
// into the domain's, each through the domain's bounds.

// ReadManifest reads the head of a file plugin's text: what the file says it
// is called, which it is, the kinds it answers and the hosts it wants to
// fetch from. Nothing of the file is run.
//
// The head's object is read strictly: its four members and no other, each
// once, each name written as it is. What is wrong is said in a sentence of
// the domain's own, and nothing of the reader's own error with it.
func ReadManifest(file string) (domain.Manifest, error) {
	text, err := domain.ManifestText(file)
	if err != nil {
		return domain.Manifest{}, err
	}
	var given contract.FileManifest
	if err := json.Unmarshal([]byte(text), &given, json.RejectUnknownMembers(true)); err != nil {
		var form *jsontext.SyntacticError
		if errors.As(err, &form) && !errors.Is(err, jsontext.ErrDuplicateName) {
			return domain.Manifest{}, domain.ErrManifestNotJSON
		}
		return domain.Manifest{}, domain.ErrManifestMembers
	}
	return domain.ReadManifest(given.Name, given.Version, given.Kinds, given.Hosts)
}
