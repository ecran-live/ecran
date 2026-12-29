//go:build stage

package main

import (
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
)

// catalogueSource, in a build for the stage, is the stand-in: made-up words
// and drawn pictures, and nobody on the internet asked. The tag is the
// stage's own (cmd/ecran-stage builds with it); no release is built so.
func catalogueSource(domain.KeyedInternet) domain.CatalogueSource {
	return standin.Catalogue{}
}

// catalogueSays is what this build says as it starts, so that nobody takes
// it for the server, and a stage knows that a key it types asks nobody.
const catalogueSays = "the catalogue of this build is a stand-in: it is a build for a stage, and no release"
