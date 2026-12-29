package domain_test

import (
	"errors"
	"path/filepath"
	"runtime"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// A file of the collection is known by what its name, an NFO beside it or
// the owner says, and a name that could be read two ways is read as
// nothing: a file read as nothing waits for the owner, and one read wrong
// plays the wrong film.

func TestAnIMDbIdIsReadInAnyOfTheClasssSpellings(t *testing.T) {
	for name, id := range map[string]string{
		"Night of the Living Dead (1968) [imdbid-tt0063350]":               "tt0063350",
		"Night of the Living Dead (1968) {imdb-tt0063350}":                 "tt0063350",
		"Night of the Living Dead (1968) [imdb=tt0063350]":                 "tt0063350",
		"Night of the Living Dead (1968) (imdbid=tt0063350)":               "tt0063350",
		"Night of the Living Dead (1968) {IMDB-TT0063350} Bluray-1080p":    "tt0063350",
		"Night of the Living Dead (1968) tt0063350":                        "tt0063350",
		"Superman Red Son - tt10985510":                                    "tt10985510",
		"Superman Red Son [imdbid1=tt11111111][imdbid=tt10985510]":         "tt10985510",
		"Superman Red Son [tmdbid=618355][imdb=tt10985510]":                "tt10985510",
		"Night of the Living Dead (1968) [imdbid-tt0063350] tt0063350.mkv": "tt0063350",
	} {
		if got, ok := domain.IMDbInName(name); !ok || got != id {
			t.Errorf("%q: %q %v", name, got, ok)
		}
	}
	for _, none := range []string{
		"Night of the Living Dead (1968)",
		"Night of the Living Dead (1968) Bluray-1080p",
		"Film (2020) [imdbid-tt1234567] [imdbid-tt7654321]",
		"Film (2020) tt1234567 tt7654321",
		"att1234567x", "tt123456", "tt12345678901",
	} {
		if got, ok := domain.IMDbInName(none); ok {
			t.Errorf("%q was read as %q", none, got)
		}
	}
}

func TestAnEpisodeIsReadBySeasonAndEpisodeAlone(t *testing.T) {
	type said struct{ season, episode, last int }
	for name, want := range map[string]said{
		"Show (2011) - s02e17 - Optional_Info.mkv":          {2, 17, 17},
		"Show - S01E01 - Pilot WEBDL-1080p.mkv":             {1, 1, 1},
		"Show.S01.E02.mkv":                                  {1, 2, 2},
		"Show 4x01.mp4":                                     {4, 1, 1},
		"Show (2011) - s02e18-e19.mkv":                      {2, 18, 19},
		"Elementary - S01E23-E24-E26 - The Woman.mp4":       {1, 23, 26},
		"Show - S00E03 - A Special.mkv":                     {0, 3, 3},
		"Show 1920x1080 S01E03.mkv":                         {1, 3, 3},
		"Star Trek (2001) - S03E21 - E2 (1080p BluRay).mkv": {3, 21, 21},
		"Show S01E05-E02.mkv":                               {1, 5, 5},
	} {
		season, episode, last, ok := domain.EpisodeInName(name)
		if got := (said{season, episode, last}); !ok || got != want {
			t.Errorf("%q: %+v %v", name, got, ok)
		}
	}
	for _, none := range []string{
		"Show - 2011-11-15.mkv", "Show - 101 - Title.mkv", "Season 2/Episode 16.avi", "Film 1920x1080.mkv",
		"Show S01E02 and S01E05.mkv", "Show S01E00.mkv", "Night of the Living Dead (1968).mkv",
	} {
		if s, e, l, ok := domain.EpisodeInName(none); ok {
			t.Errorf("%q was read as %d %d %d", none, s, e, l)
		}
	}
}

func TestANameAndItsYearAreWordsToDraw(t *testing.T) {
	type said struct {
		name string
		year int
	}
	for given, want := range map[string]said{
		"Night of the Living Dead (1968) [imdbid-tt0063350]": {"Night of the Living Dead", 1968},
		"Night.of.the.Living.Dead.1968.1080p.BluRay":         {"Night of the Living Dead", 1968},
		"Blade Runner 2049 (2017)":                           {"Blade Runner 2049", 2017},
		"Blade.Runner.2049.2017.2160p":                       {"Blade Runner 2049", 2017},
		"2001 A Space Odyssey (1968)":                        {"2001 A Space Odyssey", 1968},
		"Show - S01E01 - Pilot":                              {"Show", 0},
		"Film":                                               {"Film", 0},
		"<script>alert(1)</script> (2020)":                   {"<script>alert(1)</script>", 2020},
		"Film\u202eedoc (2020)":                              {"", 2020},
	} {
		if name, year := domain.NameAndYear(given); name != want.name || year != want.year {
			t.Errorf("%q: %q %d", given, name, year)
		}
	}
}

func TestAPicturesHeightAndRangeAreTheReleasesWords(t *testing.T) {
	type said struct {
		height int
		hdr    string
	}
	for name, want := range map[string]said{
		"Film (1968) - 2160p HDR10.mkv":      {2160, "hdr10"},
		"Film (1968) 1080p BluRay x264.mkv":  {1080, ""},
		"Film (1968) - 4K DV.mkv":            {2160, "dolby-vision"},
		"Film (1968) - UHD HDR10+.mkv":       {2160, "hdr10-plus"},
		"Film.1968.720p.HLG.mkv":             {720, "hlg"},
		"Film (1968) Dolby.Vision 2160p.mkv": {2160, "dolby-vision"},
		"Film (1968) 1920x1080.mkv":          {0, ""},
		"The DVD Collection (2004).mkv":      {0, ""},
	} {
		if height, hdr := domain.ReleaseInName(name); height != want.height || hdr != want.hdr {
			t.Errorf("%q: %d %q", name, height, hdr)
		}
	}
	for _, word := range []string{"hdr10", "hdr10-plus", "dolby-vision", "hlg"} {
		if _, ok := domain.ReadHDR(word); !ok {
			t.Errorf("%q is not a range a version names", word)
		}
	}
}

func TestAFolderOrAFileIsPassedOver(t *testing.T) {
	for _, folder := range []string{".hidden", "@eaDir", "#recycle", "$RECYCLE.BIN", "System Volume Information", "lost+found", "Extras", "Featurettes", "Sample"} {
		if !domain.Passed(folder, true) {
			t.Errorf("the folder %q was not passed over", folder)
		}
	}
	for _, file := range []string{".film.mkv", "sample.mkv", "Film-sample.mkv", "Film.trailer.mp4", "trailer.mkv", "Film_Sample.mkv"} {
		if !domain.Passed(file, false) {
			t.Errorf("the file %q was not passed over", file)
		}
	}
	for _, kept := range []string{"Season 01", "Specials", "Night of the Living Dead (1968)", "Samples of Life (2001)"} {
		if domain.Passed(kept, true) {
			t.Errorf("the folder %q was passed over", kept)
		}
	}
	for _, kept := range []string{"Film (1968).mkv", "The Sample Life (2001).mkv", "Trailer Park Boys - S01E01.mkv"} {
		if domain.Passed(kept, false) {
			t.Errorf("the file %q was passed over", kept)
		}
	}
	for name, video := range map[string]bool{
		"a.mkv": true, "a.MP4": true, "a.m2ts": true, "a.webm": true, "a.nfo": false, "a.m3u8": false, "a.strm": false, "a.iso": false, "mkv": false,
	} {
		if domain.IsVideoName(name) != video {
			t.Errorf("%q: %v", name, !video)
		}
	}
}

func TestWhatTheOwnerTypesIsAnIdOrAnAddressOfIMDbs(t *testing.T) {
	for typed, id := range map[string]string{
		"tt0063350":                                   "tt0063350",
		"  tt0063350\n":                               "tt0063350",
		"https://www.imdb.com/title/tt0063350/":       "tt0063350",
		"https://m.imdb.com/title/tt0063350/?ref_=fn": "tt0063350",
		"imdb.com/title/tt10985510":                   "tt10985510",
	} {
		if got, err := domain.ReadTypedID(typed); err != nil || got != id {
			t.Errorf("%q: %q %v", typed, got, err)
		}
	}
	for _, refused := range []string{
		"", "0063350", "tt006335", "tt0063350 tt0100258", "Night of the Living Dead",
		"tt0063350" + strings.Repeat(" ", domain.TypedMost),
	} {
		if got, err := domain.ReadTypedID(refused); !errors.Is(err, domain.ErrNotAnID) {
			t.Errorf("%q was taken as %q", refused, got)
		}
	}
}

// An NFO file is somebody else's XML: read to its IMDb id and no further.

func TestAnNFOGivesItsIMDbIdInTheFormsTheToolsWrite(t *testing.T) {
	for label, nfo := range map[string]string{
		"an address alone":           "https://www.imdb.com/title/tt0063350/\n",
		"two addresses":              "https://www.themoviedb.org/movie/10331\nhttps://www.imdb.com/title/tt0063350",
		"uniqueid":                   `<?xml version="1.0" encoding="utf-8" standalone="yes"?><movie><title>Night</title><id>10331</id><uniqueid type="tmdb" default="true">10331</uniqueid><uniqueid type="imdb">tt0063350</uniqueid></movie>`,
		"uniqueid and an address":    `<movie><id>10331</id><uniqueid type="tmdb" default="true">10331</uniqueid></movie>` + "\nhttps://www.imdb.com/title/tt0063350",
		"a series' uniqueid":         `<tvshow><id>81189</id><uniqueid type="tvdb" default="true">81189</uniqueid><uniqueid type="IMDB">tt0063350</uniqueid></tvshow>`,
		"id":                         `<movie><id>tt0063350</id><tmdbid>10331</tmdbid><uniqueid default="true" type="imdb">tt0063350</uniqueid></movie>`,
		"imdbid":                     `<movie><imdbid>tt0063350</imdbid><tmdbid>10331</tmdbid></movie>`,
		"imdb_id":                    `<tvshow><imdb_id> tt0063350 </imdb_id></tvshow>`,
		"an entity it does not need": `<?xml version="1.0"?><!DOCTYPE movie [<!ENTITY t "Night">]><movie><uniqueid type="imdb">tt0063350</uniqueid></movie>`,
	} {
		if id, ok := domain.IMDbInNFO([]byte(nfo)); !ok || id != "tt0063350" {
			t.Errorf("%s: %q %v", label, id, ok)
		}
	}
}

func TestAnNFOThatIsNotWhatItSeemsGivesNothing(t *testing.T) {
	for label, nfo := range map[string]string{
		"a TMDB id alone":     `<movie><id>10331</id><uniqueid type="tmdb">10331</uniqueid></movie>`,
		"two different ids":   `<movie><uniqueid type="imdb">tt0063350</uniqueid><imdbid>tt0100258</imdbid></movie>`,
		"an id in a title":    `<movie><title>tt0063350</title></movie>`,
		"an id in an entity":  `<?xml version="1.0"?><!DOCTYPE movie [<!ENTITY i "tt0063350">]><movie><uniqueid type="imdb">&i;</uniqueid></movie>`,
		"an external entity":  `<?xml version="1.0"?><!DOCTYPE movie [<!ENTITY x SYSTEM "file:///etc/passwd">]><movie><title>&x;</title><uniqueid type="imdb">tt0063350</uniqueid></movie>`,
		"an entity bomb":      `<?xml version="1.0"?><!DOCTYPE l [<!ENTITY a "aaaaaaaaaa"><!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;"><!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;">]><movie><title>&c;</title><uniqueid type="imdb">tt0063350</uniqueid></movie>`,
		"nested too deep":     strings.Repeat("<a>", 40) + `<imdbid>tt0063350</imdbid>` + strings.Repeat("</a>", 40),
		"larger than is read": `<movie><imdbid>tt0063350</imdbid></movie>` + strings.Repeat(" ", domain.NFOMost),
		"nothing":             "",
	} {
		if id, ok := domain.IMDbInNFO([]byte(nfo)); ok {
			t.Errorf("%s was read as %q", label, id)
		}
	}
}

// A file is sent as what its first bytes say it is, never as what its name
// says.

func head(prefix []byte, size int) []byte {
	return append(prefix, make([]byte, size-len(prefix))...)
}

func ebml(docType string) []byte {
	return append([]byte{0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x86, 0x81, 0x01, 0x42, 0x82, 0x80 | byte(len(docType))}, docType...)
}

func everyPacket(first, step int) []byte {
	b := make([]byte, domain.HeadBytes)
	for at := first; at < len(b); at += step {
		b[at] = 0x47
	}
	return b
}

func TestAFilesFirstBytesNameItsContainer(t *testing.T) {
	for label, c := range map[string]struct {
		head []byte
		kind string
	}{
		"Matroska":  {head(ebml("matroska"), 64), "video/x-matroska"},
		"WebM":      {head(ebml("webm"), 64), "video/webm"},
		"MP4":       {head([]byte("\x00\x00\x00\x20ftypisom\x00\x00\x02\x00isomiso2avc1mp41"), 64), "video/mp4"},
		"QuickTime": {head([]byte("\x00\x00\x00\x14ftypqt  \x00\x00\x02\x00qt  "), 64), "video/quicktime"},
		"AVI":       {head([]byte("RIFF\x00\x10\x00\x00AVI LIST"), 64), "video/x-msvideo"},
		"MPEG-TS":   {everyPacket(0, 188), "video/mp2t"},
		"M2TS":      {everyPacket(4, 192), "video/mp2t"},
	} {
		if got, ok := domain.TypeOfHead(c.head); !ok || got != c.kind {
			t.Errorf("%s: %q %v", label, got, ok)
		}
	}
}

func TestAFileDressedAsAFilmIsNone(t *testing.T) {
	for label, h := range map[string][]byte{
		"a playlist":            []byte("#EXTM3U\n#EXT-X-VERSION:3\n#EXTINF:10,\nhttp://192.0.2.10/a.ts\n"),
		"a page":                []byte("<!doctype html><script>alert(1)</script>"),
		"text":                  []byte("just text"),
		"nothing":               nil,
		"EBML of another kind":  head(ebml("other"), 64),
		"EBML cut short":        {0x1A, 0x45, 0xDF, 0xA3, 0x9F, 0x42, 0x82, 0x88, 'm', 'a'},
		"a sync byte only once": head([]byte{0x47}, domain.HeadBytes),
		"ftyp cut short":        []byte("\x00\x00\x00\x20ftyp"),
		"RIFF of a sound":       head([]byte("RIFF\x00\x10\x00\x00WAVEfmt "), 64),
	} {
		if got, ok := domain.TypeOfHead(h); ok {
			t.Errorf("%s was taken as %q", label, got)
		}
	}
}

func TestARangeOfAFileIsAnsweredAsAPluginsWouldBe(t *testing.T) {
	for asked, want := range map[string]domain.Span{
		"":               {Status: 200, From: 0, Length: 1000},
		"bytes=0-":       {Status: 206, From: 0, Length: 1000, Range: "bytes 0-999/1000"},
		"bytes=100-199":  {Status: 206, From: 100, Length: 100, Range: "bytes 100-199/1000"},
		"bytes=900-5000": {Status: 206, From: 900, Length: 100, Range: "bytes 900-999/1000"},
		"bytes=-200":     {Status: 206, From: 800, Length: 200, Range: "bytes 800-999/1000"},
		"bytes=-5000":    {Status: 206, From: 0, Length: 1000, Range: "bytes 0-999/1000"},
		"bytes=1000-":    {Status: 416, Range: "bytes */1000"},
	} {
		if got := domain.SpanOf(asked, 1000); got != want {
			t.Errorf("%q: %+v", asked, got)
		}
	}
	if got := domain.SpanOf("bytes=-5", 0); got.Status != 416 {
		t.Errorf("the end of nothing: %+v", got)
	}
}

func TestAFileHoldsOneFilmOrItsEpisodes(t *testing.T) {
	film := domain.Found{Asked: domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}}}
	if !film.Holds(domain.Asked{Title: film.Title}) {
		t.Error("a film is not its own")
	}
	double := domain.Found{Asked: domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: 2, Episode: 18}, Last: 19}
	for episode, holds := range map[int]bool{17: false, 18: true, 19: true, 20: false} {
		if got := double.Holds(domain.Asked{Title: double.Title, Season: 2, Episode: episode}); got != holds {
			t.Errorf("episode %d: %v", episode, got)
		}
	}
	if double.Holds(domain.Asked{Title: double.Title, Season: 3, Episode: 18}) {
		t.Error("another season's episode is held")
	}
}

func TestNoPluginIsNamedAsTheCollection(t *testing.T) {
	if _, err := domain.ReadPluginName(domain.CollectionName); !errors.Is(err, domain.ErrCollectionsName) {
		t.Fatalf("the collection's name was given to a plugin: %v", err)
	}
}

// A folder as it is named: a whole path of this system, one line that is
// drawn as it stands, made plain, within its bounds.
func TestAFolderAsItIsNamed(t *testing.T) {
	root := string(filepath.Separator)
	if runtime.GOOS == "windows" {
		root = `C:\`
	}
	films := root + "films"
	for given, want := range map[string]string{
		films: films,
		films + string(filepath.Separator) + ".." + string(filepath.Separator) + "series": root + "series",
		films + string(filepath.Separator):                                                films,
		root + "Night of the Living Dead (1968) [imdbid-tt0063350]":                       root + "Night of the Living Dead (1968) [imdbid-tt0063350]",
		root + strings.Repeat("a", domain.CollectionFolderMost-len(root)):                 root + strings.Repeat("a", domain.CollectionFolderMost-len(root)),
	} {
		if got, err := domain.ReadFolder(given); err != nil || got != want {
			t.Errorf("%q: %q %v", given, got, err)
		}
	}
	for _, given := range []string{
		"", "films", "." + root + "films", ".." + root + "films",
		films + "\nseries", films + "\x00", films + "\x1b[2J", films + "\u202e", films + "\u00a0", films + " ", films + "\xff",
		root + strings.Repeat("a", domain.CollectionFolderMost-len(root)+1),
	} {
		if got, err := domain.ReadFolder(given); !errors.Is(err, domain.ErrNotAFolder) {
			t.Errorf("%q: %q %v", given, got, err)
		}
	}
}
