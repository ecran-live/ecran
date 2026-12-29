//go:build !darwin && !linux && !windows

package folders

import "ecran.live/server/internal/domain"

// root is the root of the machine's folders.
const root = "/"

// drives are nowhere this server knows of on such a system: a path is
// walked to from the root, or typed.
func drives(Places) (domain.PlaceKind, []string) { return domain.PlaceDrive, nil }
