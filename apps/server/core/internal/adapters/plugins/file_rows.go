package plugins

import (
	json "encoding/json/v2"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// Files reads what a file plugin says: the domain's port for it.
type Files struct{}

var _ domain.FileReader = Files{}

// Manifest is the head of a file's text.
func (Files) Manifest(file string) (domain.Manifest, error) { return ReadManifest(file) }

// Rows are the rows a file answered, of the bytes its box gave back. They
// are a plugin's rows and are copied as a service plugin's are: member by
// member, each through the domain's bounds, what is not asked for going
// nowhere. What was left out of them is said beside them, for the file's
// owner: in the server's own words, with nothing of the file's in them.
//
// An answer that is not the object a plugin's rows are, one without its
// rows, and one whose every row was left out are each no answer: a file
// that means to show nothing says so with a list of none.
func (Files) Rows(answer []byte) ([]domain.Row, []domain.LeftOut, error) {
	var given contract.PluginRows
	if err := json.Unmarshal(answer, &given); err != nil || given.Rows == nil {
		return nil, nil, domain.ErrFileAnswerWrong
	}
	var left domain.Left
	rows := copyRowsNoting(given.Rows, &left)
	// Whether there is something to play of a title is the server's to know,
	// and a service plugin's that plays it: a file plays nothing, and what
	// it says of it is not taken.
	for _, row := range rows {
		for at := range row.Titles {
			row.Titles[at].Here = nil
		}
	}
	if len(rows) == 0 && len(given.Rows) > 0 {
		return nil, left.All(), domain.ErrFileAnswerWrong
	}
	return rows, left.All(), nil
}
