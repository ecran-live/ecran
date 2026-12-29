package domain

import (
	"bytes"
	"encoding/xml"
	"errors"
	"io"
	"regexp"
	"strings"
)

// An NFO file is what the tools that name files write beside a film or in a
// series' folder, in Kodi's form: XML whose ids are in <uniqueid
// type="imdb">, <imdbid> or <id>, or a file that holds an address of IMDb's
// and nothing else. Its text is somebody else's: it is read to the IMDb id
// and no further, within NFOMost bytes and nfoDepth elements, and Go's XML
// reader expands no entity a file declares.

// nfoDepth is the deepest an NFO's elements are read.
const nfoDepth = 32

var (
	imdbWhole   = regexp.MustCompile(`^tt[0-9]{7,10}$`)
	imdbAddress = regexp.MustCompile(`imdb\.com/title/(tt[0-9]{7,10})`)
)

// IMDbInNFO is the one IMDb id an NFO file holds. Two different ids are
// none, and so is a file larger than NFOMost or nested deeper than nfoDepth.
func IMDbInNFO(data []byte) (string, bool) {
	if len(data) > NFOMost {
		return "", false
	}
	found := map[string]bool{}
	decoder := xml.NewDecoder(bytes.NewReader(data))
	decoder.Strict = true
	var open []xml.StartElement
	for {
		token, err := decoder.Token()
		if errors.Is(err, io.EOF) {
			break
		}
		if err != nil {
			// Not XML, or XML with something after it: an address is
			// looked for below.
			break
		}
		switch t := token.(type) {
		case xml.StartElement:
			if len(open) == nfoDepth {
				return "", false
			}
			open = append(open, t)
		case xml.EndElement:
			open = open[:len(open)-1]
		case xml.CharData:
			if len(open) > 0 && nfoIMDb(open[len(open)-1]) {
				if text := strings.TrimSpace(string(t)); imdbWhole.MatchString(text) {
					found[text] = true
				}
			}
		}
	}
	if len(found) == 0 {
		for _, m := range imdbAddress.FindAllSubmatch(data, -1) {
			found[string(m[1])] = true
		}
	}
	return single(found)
}

// nfoIMDb says whether an element of an NFO holds an IMDb id: <imdbid>,
// <imdb_id>, <uniqueid type="imdb">, and <id>, which holds one where its
// text is one.
func nfoIMDb(element xml.StartElement) bool {
	switch strings.ToLower(element.Name.Local) {
	case "imdbid", "imdb_id", "id":
		return true
	case "uniqueid":
		for _, attribute := range element.Attr {
			if strings.EqualFold(attribute.Name.Local, "type") && strings.EqualFold(attribute.Value, "imdb") {
				return true
			}
		}
	}
	return false
}
