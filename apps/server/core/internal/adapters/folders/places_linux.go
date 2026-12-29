package folders

import "ecran.live/server/internal/domain"

// root is the root of the machine's folders.
const root = "/"

// drives are where Linux systems put the drives: a desktop under /media or
// /run/media, by its person's name; a person's own hand under /mnt.
func drives(Places) (domain.PlaceKind, []string) {
	return domain.PlaceDrives, []string{"/media", "/run/media", "/mnt"}
}
