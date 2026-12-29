//go:build release && windows && amd64

package inside

import _ "embed"

// Server is the release's own program for this processor. The release's
// script puts the file here a moment before it builds the setup, and takes
// it away after: it is in no commit.
//
//go:embed server/ecran-server-amd64.exe
var Server []byte
