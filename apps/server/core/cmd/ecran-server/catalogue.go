//go:build !stage

package main

import (
	"ecran.live/server/internal/adapters/tmdb"
	"ecran.live/server/internal/domain"
)

// catalogueSource is where the catalogue comes from: TMDB, asked through
// the server's own fetcher. A build of the server has this one source and no
// way to be told of another; the stage's build has a stand-in in its place
// (catalogue_stage.go), and is no release.
func catalogueSource(internet domain.KeyedInternet) domain.CatalogueSource {
	return tmdb.New(internet)
}

// catalogueSays is what a build says of its catalogue as it starts: nothing,
// for the server as it is released.
const catalogueSays = ""
