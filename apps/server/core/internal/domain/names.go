package domain

import (
	"path"
	"regexp"
	"slices"
	"strconv"
	"strings"
)

// What a file's name and its folders' names say of it, by the rules the
// class of servers follows and the tools that name files write: an IMDb id
// in a name, a season and an episode, a year, the release's words. A rule
// that could read a name two ways reads it as nothing: a file that is read
// as nothing waits for the owner, and one that is read wrong plays the wrong
// film.

var (
	// imdbKeyed is an IMDb id under its key, in brackets: [imdbid-tt…],
	// {imdb-tt…}, [imdb=tt…], (imdbid=tt…). Whether the brackets match is
	// not asked: the id alone would be read anyway.
	imdbKeyed = regexp.MustCompile(`(?i)[\[({]\s*imdb(?:id)?\s*[=-]\s*(tt[0-9]{7,10})\s*[\])}]`)
	// The patterns below are found as words of their own (words): what
	// stands before and after one is no letter or digit.
	//
	// imdbBare is an IMDb id alone.
	imdbBare = regexp.MustCompile(`(?i)tt[0-9]+`)
	// sxe is S01E02, s1e2, S01.E02, and a file of several, S01E02-E03 or
	// S01E02E03.
	sxe = regexp.MustCompile(`(?i)s([0-9]{1,4})[ ._-]*e([0-9]{1,5})((?:-?e[0-9]{1,5})*)`)
	// sxeLink is one more episode of a file of several.
	sxeLink = regexp.MustCompile(`(?i)e([0-9]{1,5})`)
	// nxn is 1x02: a season of one or two digits, so that a picture's
	// size (1920x1080) is none.
	nxn = regexp.MustCompile(`(?i)([0-9]{1,2})x([0-9]{1,3})`)
	// yearHeld is a year in brackets, which a name's own number never is;
	// year is one between two things that are not letters or digits.
	yearHeld = regexp.MustCompile(`[(\[]((?:18|19|20)[0-9]{2})[)\]]`)
	year     = regexp.MustCompile(`(?:18|19|20)[0-9]{2}`)
	// height and hdr are the release's words for a picture.
	height = regexp.MustCompile(`(?i)(?:^|[^a-z0-9])(?:(2160|1080|720|576|480)[pi]|(4k|uhd))(?:[^a-z0-9]|$)`)
	hdr    = regexp.MustCompile(`(?i)(?:^|[^a-z0-9])(hdr10\+|hdr10plus|hdr10|hdr|dv|dovi|dolby[ ._-]?vision|hlg)(?:[^a-z0-9]|$)`)
)

// IMDbInName is the one IMDb id a name carries: under its key first, alone
// otherwise. A name with two different ids carries none.
func IMDbInName(name string) (string, bool) {
	found := map[string]bool{}
	for _, m := range imdbKeyed.FindAllStringSubmatch(name, -1) {
		found[strings.ToLower(m[1])] = true
	}
	if len(found) == 0 {
		for _, id := range bareIDs(name) {
			found[id] = true
		}
	}
	return single(found)
}

// bareIDs are the IMDb ids that stand as words of their own in a text.
func bareIDs(text string) []string {
	var ids []string
	for _, m := range words(imdbBare, text) {
		if digits := m[1] - m[0] - 2; digits >= 7 && digits <= 10 {
			ids = append(ids, strings.ToLower(text[m[0]:m[1]]))
		}
	}
	return ids
}

// words are the places of every match of a pattern that stands as a word
// of its own: what is before and after it is no letter or digit. A match
// takes nothing of what is around it, so that two of them side by side are
// both found.
func words(pattern *regexp.Regexp, text string) [][]int {
	var kept [][]int
	for _, m := range pattern.FindAllStringSubmatchIndex(text, -1) {
		if (m[0] > 0 && wordy(text[m[0]-1])) || (m[1] < len(text) && wordy(text[m[1]])) {
			continue
		}
		kept = append(kept, m)
	}
	return kept
}

func wordy(c byte) bool {
	return c >= '0' && c <= '9' || c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z'
}

// submatches are a match's groups, by the places words gave.
func submatches(text string, at []int) []string {
	groups := make([]string, len(at)/2)
	for i := range groups {
		if at[2*i] >= 0 {
			groups[i] = text[at[2*i]:at[2*i+1]]
		}
	}
	return groups
}

func number(digits string) int {
	n, _ := strconv.Atoi(digits)
	return n
}

func single(found map[string]bool) (string, bool) {
	if len(found) != 1 {
		return "", false
	}
	for id := range found {
		return id, true
	}
	return "", false
}

// EpisodeInName is the season and the episode a file's name says, and the
// last episode of a file of several (the episode itself otherwise): by
// S01E02 or 1x02, and nothing else. A name that says two different ones says
// none.
func EpisodeInName(name string) (season, episode, last int, ok bool) {
	name = strings.TrimSuffix(name, path.Ext(name))
	type said struct{ season, episode, last int }
	var all []said
	for _, at := range words(sxe, name) {
		m := submatches(name, at)
		s, _ := strconv.Atoi(m[1])
		e, _ := strconv.Atoi(m[2])
		l := e
		if links := sxeLink.FindAllStringSubmatch(m[3], -1); len(links) > 0 {
			// A last episode below the first is a title's word, not a range.
			if n, _ := strconv.Atoi(links[len(links)-1][1]); n > e {
				l = n
			}
		}
		all = append(all, said{s, e, l})
	}
	if len(all) == 0 {
		for _, at := range words(nxn, name) {
			m := submatches(name, at)
			s, _ := strconv.Atoi(m[1])
			e, _ := strconv.Atoi(m[2])
			all = append(all, said{s, e, e})
		}
	}
	if len(all) == 0 {
		return 0, 0, 0, false
	}
	for _, other := range all[1:] {
		if other != all[0] {
			return 0, 0, 0, false
		}
	}
	first := all[0]
	if first.season > MaxSeason || first.episode < 1 || first.last > MaxEpisode {
		return 0, 0, 0, false
	}
	return first.season, first.episode, first.last, true
}

// NameAndYear is a title's name and its year, read from a file's or a
// folder's name: what comes before the year, its separators made spaces, an
// id in it left out. Either may be missing; the name is somebody else's text
// and is made a line, or nothing.
func NameAndYear(name string) (string, int) {
	name = imdbKeyed.ReplaceAllString(name, " ")
	for _, at := range slices.Backward(words(imdbBare, name)) {
		name = name[:at[0]] + " " + name[at[1]:]
	}
	found, at := 0, -1
	if loc := yearHeld.FindStringSubmatchIndex(name); loc != nil && loc[0] > 0 {
		found, at = number(name[loc[2]:loc[3]]), loc[0]
	} else {
		// The last year that is not the name's beginning: "2001 A Space
		// Odyssey 1968", "Blade.Runner.2049.2017.1080p".
		for _, loc := range words(year, name) {
			if loc[0] > 0 {
				found, at = number(name[loc[0]:loc[1]]), loc[0]
			}
		}
	}
	if at >= 0 {
		name = name[:at]
	} else if found := words(sxe, name); found != nil {
		name = name[:found[0][0]]
	}
	if !strings.Contains(name, " ") {
		name = strings.NewReplacer(".", " ", "_", " ").Replace(name)
	}
	name = strings.Trim(name, " -._([{")
	line, ok := ReadLine(name, TitleNameMost)
	if !ok {
		line = ""
	}
	if !ReadYear(found) {
		found = 0
	}
	return line, found
}

// ReleaseInName is the picture's height and its range, where a file's name
// says them in the release's words: 2160p, 1080p, 4K; HDR10, HDR10+, DV.
func ReleaseInName(name string) (int, string) {
	lines := 0
	if m := height.FindStringSubmatch(name); m != nil {
		if m[1] != "" {
			lines, _ = strconv.Atoi(m[1])
		} else {
			lines = 2160
		}
	}
	word := ""
	if m := hdr.FindStringSubmatch(name); m != nil {
		switch strings.ToLower(strings.NewReplacer(" ", "", ".", "", "_", "", "-", "").Replace(m[1])) {
		case "hdr10+", "hdr10plus":
			word = "hdr10-plus"
		case "hdr10", "hdr":
			word = "hdr10"
		case "dv", "dovi", "dolbyvision":
			word = "dolby-vision"
		case "hlg":
			word = "hlg"
		}
	}
	return lines, word
}

// videoEndings are the endings of a video's file's name the collection
// takes. A file's first bytes say at its play whether it is one.
var videoEndings = []string{".mkv", ".webm", ".mp4", ".m4v", ".mov", ".avi", ".ts", ".m2ts", ".mts"}

// IsVideoName says whether a file's name ends as a video's.
func IsVideoName(name string) bool {
	ending := strings.ToLower(path.Ext(name))
	for _, known := range videoEndings {
		if ending == known {
			return true
		}
	}
	return false
}

// passedFolders are folders the class passes over: a system's own, and a
// film's extras.
var passedFolders = []string{
	"@eadir", "#recycle", "@recycle", "$recycle.bin", "system volume information", "lost+found", "#snapshot",
	"extras", "featurettes", "trailers", "samples", "sample", "behind the scenes", "deleted scenes", "interviews", "bonus",
}

// Passed says whether a file or a folder is passed over: hidden, a system's
// own, a film's extras, a sample or a trailer.
func Passed(name string, folder bool) bool {
	if strings.HasPrefix(name, ".") {
		return true
	}
	lower := strings.ToLower(name)
	if folder {
		for _, passed := range passedFolders {
			if lower == passed {
				return true
			}
		}
		return false
	}
	base := strings.TrimSuffix(lower, path.Ext(lower))
	if base == "sample" || base == "trailer" {
		return true
	}
	for _, end := range []string{"sample", "trailer"} {
		for _, before := range []string{"-", ".", "_"} {
			if strings.HasSuffix(base, before+end) {
				return true
			}
		}
	}
	return false
}

// ReadTypedID is the IMDb id the owner typed: the id itself, or an address
// of IMDb's that holds it. Two different ids are none.
func ReadTypedID(given string) (string, error) {
	if len(given) > TypedMost {
		return "", ErrNotAnID
	}
	found := map[string]bool{}
	for _, id := range bareIDs(given) {
		found[id] = true
	}
	id, ok := single(found)
	if !ok {
		return "", ErrNotAnID
	}
	return id, nil
}
