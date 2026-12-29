package folders

import (
	"os"

	"ecran.live/server/internal/domain"
)

// root is nothing on Windows: each drive has its own.
const root = ""

// drives are the drives that are there, by their letters.
func drives(Places) (domain.PlaceKind, []string) {
	var all []string
	for letter := 'A'; letter <= 'Z'; letter++ {
		drive := string(letter) + `:\`
		if info, err := os.Stat(drive); err == nil && info.IsDir() {
			all = append(all, drive)
		}
	}
	return domain.PlaceDrive, all
}
