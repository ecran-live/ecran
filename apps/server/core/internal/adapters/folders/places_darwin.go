package folders

import "ecran.live/server/internal/domain"

// root is the root of the machine's folders.
const root = "/"

// drives are the machine's drives: macOS puts each under /Volumes, and the
// disk it started from there as a link, which is passed over.
func drives(p Places) (domain.PlaceKind, []string) {
	return domain.PlaceDrive, p.children("/Volumes")
}
