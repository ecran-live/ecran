package domain

import (
	"strings"
)

// An offer is one version of a film or an episode that there is to play, as
// a plugin answered it: copied member by member, each held to its bounds.

const (
	// MaxVersions is the most versions taken of one plugin's answer.
	MaxVersions = 100
	// LabelMost, SourceMost and FileNameMost are the most characters of a
	// version's label, of the mark for where it comes from, and of its
	// file's name.
	LabelMost    = 200
	SourceMost   = 24
	FileNameMost = 255
	// maxAudio is the most languages a version names.
	maxAudio = 16
	// pathMost is the most bytes of a path on a plugin.
	pathMost = 1024
	// maxHeight, maxFileBytes and maxHolders bound the numbers.
	maxHeight    = 10000
	maxFileBytes = 1 << 50
	maxHolders   = 1_000_000_000
)

// Offer is one version there is to play.
type Offer struct {
	// Path is where on its plugin it plays from. It is sealed into the
	// version's reference and never shown to an app.
	Path string
	// Label is its own name, as the plugin words it.
	Label string
	// Source is a short mark for where it comes from, or nothing.
	Source string
	// FileName and FileBytes are its file's, where the plugin says.
	FileName  string
	FileBytes int64
	// Height is its picture's height in lines, or 0 where it is not said.
	Height int
	// HDR is the word for its range, or nothing for none said.
	HDR string
	// Audio are the languages its sound is in, as BCP 47 tags.
	Audio []string
	// Dubbed: the plugin says its sound is not the original's.
	Dubbed bool
	// Holders is how many have it, where the plugin says.
	Holders *int
}

// HDRs are the words for a picture's range that a version may name.
var HDRs = []string{"hdr10", "hdr10-plus", "dolby-vision", "hlg"}

// ReadHDR is a range's word, and whether it is one.
func ReadHDR(given string) (string, bool) {
	for _, word := range HDRs {
		if given == word {
			return word, true
		}
	}
	return "", false
}

// ReadLanguage is a language's tag: two or three letters, and a region of
// two letters or three digits after a dash. It is written as BCP 47 writes
// it: "en", "pt-BR", "es-419".
func ReadLanguage(given string) (string, bool) {
	language, region, hasRegion := strings.Cut(given, "-")
	if len(language) < 2 || len(language) > 3 || !letters(language) {
		return "", false
	}
	tag := strings.ToLower(language)
	if !hasRegion {
		return tag, true
	}
	switch {
	case len(region) == 2 && letters(region):
		return tag + "-" + strings.ToUpper(region), true
	case len(region) == 3 && digits(region):
		return tag + "-" + region, true
	}
	return "", false
}

// ReadPath is a path on a plugin: it begins with one slash, and is visible
// characters of ASCII with an end. It names a place on the plugin itself and
// can name no other host: "//" would, and "\" does to some readers.
func ReadPath(given string) (string, bool) {
	if len(given) < 1 || len(given) > pathMost || given[0] != '/' || strings.HasPrefix(given, "//") {
		return "", false
	}
	for i := 0; i < len(given); i++ {
		if c := given[i]; c < 0x21 || c > 0x7e || c == '\\' || c == '#' {
			return "", false
		}
	}
	return given, true
}

// ReadHeight, ReadFileBytes and ReadHolders are a version's numbers, and
// whether each is one.
func ReadHeight(given int) bool      { return given >= 1 && given <= maxHeight }
func ReadFileBytes(given int64) bool { return given >= 1 && given <= maxFileBytes }
func ReadHolders(given int) bool     { return given >= 0 && given <= maxHolders }

func letters(s string) bool {
	for _, r := range s {
		if (r < 'a' || r > 'z') && (r < 'A' || r > 'Z') {
			return false
		}
	}
	return true
}

func digits(s string) bool {
	for _, r := range s {
		if r < '0' || r > '9' {
			return false
		}
	}
	return true
}

// MaxAudio is how many languages a version names at the most.
const MaxAudio = maxAudio
