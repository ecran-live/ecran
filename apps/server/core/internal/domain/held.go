package domain

import (
	"cmp"
	"slices"
)

// What the server says of a title by itself, where it has no catalogue to
// ask: what the files of its own folders say of it, and nothing else. A name
// and a year as they were read from a file's or a folder's name, and of a
// series the episodes there are files of, by their numbers: no words, no
// picture, no day. Nobody is asked for it, so it is said with no key.
//
// It is a title as the catalogue would say one (CatalogueTitle), so that the
// rules of what a press does (next.go) read it as they read the catalogue's:
// the episode that follows one is the next there is a file of, and an
// episode with no day is taken as shown.

// HeldTitle is what the collection's files say of a film or a series: of
// the files that are the title's, the name and the year of the one changed
// last that has them, and of a series its seasons and episodes in order,
// each once. A file of several episodes holds each of them.
//
// Nothing and false where no file is the title's, or none of them has a
// name: a title is drawn by its name, and the server makes none up.
func HeldTitle(title Title, files []Found) (CatalogueTitle, bool) {
	var its []Found
	for _, file := range files {
		if file.Title == title && title.IMDb != "" {
			its = append(its, file)
		}
	}
	// The file changed last first, as the collection's row names a title.
	slices.SortFunc(its, func(a, b Found) int {
		return cmp.Or(b.Changed.Compare(a.Changed), cmp.Compare(a.Folder, b.Folder), cmp.Compare(a.Path, b.Path))
	})
	held := CatalogueTitle{CatalogueFound: CatalogueFound{Title: title}}
	for _, file := range its {
		if held.Name == "" {
			held.Name, _ = ReadLine(file.Name, CatalogueNameMost)
		}
		if held.Year == 0 && ReadYear(file.Year) {
			held.Year = file.Year
		}
	}
	if held.Name == "" {
		return CatalogueTitle{}, false
	}
	if title.Kind != Series {
		return held, true
	}
	// The episodes there are files of, each once, within what a title holds.
	numbers := map[int]map[int]bool{}
	episodes := 0
	for _, file := range its {
		if file.Season < 0 || file.Season > MaxSeason {
			continue
		}
		for number := file.Episode; number <= max(file.Episode, file.Last) && episodes < CatalogueEpisodesMost; number++ {
			if number < 1 || number > MaxEpisode || numbers[file.Season][number] {
				continue
			}
			if numbers[file.Season] == nil {
				if len(numbers) == CatalogueSeasonsMost {
					break
				}
				numbers[file.Season] = map[int]bool{}
			}
			numbers[file.Season][number] = true
			episodes++
		}
	}
	for season, of := range numbers {
		one := CatalogueSeason{Number: season}
		for number := range of {
			one.Episodes = append(one.Episodes, CatalogueEpisode{Number: number})
		}
		slices.SortFunc(one.Episodes, func(a, b CatalogueEpisode) int { return cmp.Compare(a.Number, b.Number) })
		held.Seasons = append(held.Seasons, one)
	}
	slices.SortFunc(held.Seasons, func(a, b CatalogueSeason) int { return cmp.Compare(a.Number, b.Number) })
	return held, true
}
