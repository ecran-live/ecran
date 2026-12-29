package web_test

import (
	"encoding/json"
	"math"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"testing"
)

// How the owner's pages look: the brand's drawings as the brand has them,
// and colours a reader can tell apart.

// brandFile reads a file of the brand's (packages/brand).
func brandFile(t *testing.T, name string) string {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "brand", filepath.FromSlash(name)))
	if err != nil {
		t.Fatal(err)
	}
	return string(text)
}

var shapeOf = regexp.MustCompile(` d="([^"]+)"`)

// The mark and the word on the pages are the brand's own shapes: the word
// its outlines and never a font's, the tile's ground its two colours.
func TestTheMarkAndTheWordAreTheBrandsOwn(t *testing.T) {
	drawn, err := os.ReadFile(filepath.Join("templates", "marks.html"))
	if err != nil {
		t.Fatal(err)
	}
	marks := string(drawn)
	for _, file := range []string{"svg/tile.svg", "svg/wordmark-on-light.svg"} {
		shapes := shapeOf.FindAllStringSubmatch(brandFile(t, file), -1)
		if len(shapes) == 0 {
			t.Fatalf("%s has no shape", file)
		}
		for _, shape := range shapes {
			if !strings.Contains(marks, ` d="`+shape[1]+`"`) {
				t.Errorf("a shape of %s is not on the pages as the brand has it: %.40s", file, shape[1])
			}
		}
	}
	var brand struct {
		Colours struct{ Violet, Indigo, White string }
		Fold    struct {
			TileCorner   int
			LowerOpacity float64
		}
	}
	if err := json.Unmarshal([]byte(brandFile(t, "brand.json")), &brand); err != nil {
		t.Fatal(err)
	}
	for _, held := range []string{
		`<stop offset="0" stop-color="` + brand.Colours.Violet + `"/>`,
		`<stop offset="1" stop-color="` + brand.Colours.Indigo + `"/>`,
		`rx="` + strconv.Itoa(brand.Fold.TileCorner) + `"`,
		`fill="` + brand.Colours.White + `" fill-opacity="` + strconv.FormatFloat(brand.Fold.LowerOpacity, 'f', -1, 64) + `"`,
	} {
		if !strings.Contains(marks, held) {
			t.Errorf("the tile on the pages is not the brand's: no %s", held)
		}
	}
	// The word is outlines: nothing on the pages sets a word in a font of
	// the brand's, which no reader's machine is sure to have.
	style, err := os.ReadFile(filepath.Join("static", "style.css"))
	if err != nil {
		t.Fatal(err)
	}
	for what, text := range map[string]string{"the drawings": marks, "the style": string(style)} {
		lower := strings.ToLower(text)
		for _, forbidden := range []string{"<text", "comfortaa", "@font-face", "url("} {
			if forbidden == "url(" && what == "the drawings" {
				// The tile's ground is named inside the drawing itself.
				lower = strings.ReplaceAll(lower, `fill="url(#ground)"`, "")
			}
			if strings.Contains(lower, forbidden) {
				t.Errorf("%s holds %q", what, forbidden)
			}
		}
	}

	// And they are on the page: where it stands alone, and among the ways.
	word := shapeOf.FindStringSubmatch(brandFile(t, "svg/wordmark-on-light.svg"))[1]
	b, cookie := owned(t)
	for name, page := range map[string]string{
		"the first start": unclaimed(t).get("/", nil).Body.String(),
		"the sign-in":     b.get("/", nil).Body.String(),
		"the overview":    b.get("/", cookie).Body.String(),
		"the devices":     b.get("/devices", cookie).Body.String(),
	} {
		if strings.Count(page, word) != 1 {
			t.Errorf("%s does not draw the word once", name)
		}
	}
}

// The ways round the owner's pages are beside every page of the owner's,
// with the one the page stands under marked; a page that anybody is shown
// has none of them.
func TestTheWaysAreBesideTheOwnersPagesAlone(t *testing.T) {
	b, cookie := owned(t)
	for path, at := range map[string]string{
		"/":           `<a href="/" aria-current="page">`,
		"/devices":    `<a href="/devices" aria-current="page">`,
		"/guests":     `<a href="/guests" aria-current="page">`,
		"/collection": `<a href="/collection" aria-current="page">`,
		"/plugins":    `<a href="/plugins" aria-current="page">`,
		"/server":     `<a href="/server" aria-current="page">`,
	} {
		page := b.get(path, cookie).Body.String()
		if !strings.Contains(page, at) {
			t.Errorf("%s does not mark its own way", path)
		}
		if got := strings.Count(page, `aria-current="page"`); got > 2 {
			t.Errorf("%s marks %d ways", path, got)
		}
		for _, way := range []string{`href="/devices"`, `href="/guests"`, `href="/collection"`, `href="/plugins"`, `href="/server"`, `action="/sign-out"`} {
			if !strings.Contains(page, way) {
				t.Errorf("%s has no way to %s", path, way)
			}
		}
	}
	for name, page := range map[string]string{
		"the first start": unclaimed(t).get("/", nil).Body.String(),
		"the sign-in":     b.get("/", nil).Body.String(),
	} {
		for _, way := range []string{`href="/`, `action="/sign-out"`, "<nav"} {
			if strings.Contains(strings.ReplaceAll(page, `href="/static/style.css"`, ""), way) {
				t.Errorf("%s holds %s", name, way)
			}
		}
	}
}

// The colours of a state, a button's ground and a link are the brand's
// own (packages/brand): the sheet says each as the brand has it, so that
// every face of the product says a state in one colour.
func TestTheStatesColoursAreTheBrandsOwn(t *testing.T) {
	type both struct{ OnLight, OnDark string }
	var brand struct {
		Colours struct{ Indigo string }
		Violets struct{ Deeper, Lighter string }
		States  struct{ Good, Heed, Fault both }
	}
	if err := json.Unmarshal([]byte(brandFile(t, "brand.json")), &brand); err != nil {
		t.Fatal(err)
	}
	style, err := os.ReadFile(filepath.Join("static", "style.css"))
	if err != nil {
		t.Fatal(err)
	}
	for _, held := range []string{
		"--button: " + brand.Violets.Deeper + ";",
		"--link: light-dark(" + brand.Colours.Indigo + ", " + brand.Violets.Lighter + ");",
		"--good: light-dark(" + brand.States.Good.OnLight + ", " + brand.States.Good.OnDark + ");",
		"--heed: light-dark(" + brand.States.Heed.OnLight + ", " + brand.States.Heed.OnDark + ");",
		"--fault: light-dark(" + brand.States.Fault.OnLight + ", " + brand.States.Fault.OnDark + ");",
	} {
		if !strings.Contains(string(style), held) {
			t.Errorf("the style does not say %s", held)
		}
	}
}

var (
	twoColours = regexp.MustCompile(`--([a-z-]+): light-dark\((#[0-9a-f]{6}), (#[0-9a-f]{6})\);`)
	oneColour  = regexp.MustCompile(`--([a-z-]+): (#[0-9a-f]{6});`)
)

// light is how light a colour is to the eye, as WCAG 2 reckons it.
func light(t *testing.T, colour string) float64 {
	t.Helper()
	sum := 0.0
	for i, weight := range []float64{0.2126, 0.7152, 0.0722} {
		part, err := strconv.ParseUint(colour[1+2*i:3+2*i], 16, 8)
		if err != nil {
			t.Fatalf("%q is no colour", colour)
		}
		c := float64(part) / 255
		if c <= 0.04045 {
			c /= 12.92
		} else {
			c = math.Pow((c+0.055)/1.055, 2.4)
		}
		sum += weight * c
	}
	return sum
}

// The pages' colours, each against what it is read on: words at 4.5 to 1
// or more, and the edge of a thing that is typed into at 3 to 1, on a light
// ground and on a dark one. A colour that changes is held here again.
func TestThePagesColoursCanBeToldApart(t *testing.T) {
	style, err := os.ReadFile(filepath.Join("static", "style.css"))
	if err != nil {
		t.Fatal(err)
	}
	colours := map[string][2]string{}
	for _, found := range twoColours.FindAllStringSubmatch(string(style), -1) {
		colours[found[1]] = [2]string{found[2], found[3]}
	}
	for _, found := range oneColour.FindAllStringSubmatch(string(style), -1) {
		colours[found[1]] = [2]string{found[2], found[2]}
	}
	const words, edges = 4.5, 3.0
	for _, pair := range []struct {
		over, under string
		least       float64
	}{
		{"text", "ground", words}, {"text", "surface", words}, {"text", "sunk", words}, {"text", "tint", words},
		{"quiet", "ground", words}, {"quiet", "surface", words}, {"quiet", "sunk", words},
		{"link", "ground", words}, {"link", "surface", words}, {"link", "tint", words}, {"link", "sunk", words},
		{"link", "heed-tint", words}, {"link", "fault-tint", words},
		{"text", "heed-tint", words}, {"text", "fault-tint", words},
		{"white", "button", words}, {"white", "button-held", words},
		{"good", "good-tint", words}, {"heed", "heed-tint", words}, {"fault", "fault-tint", words},
		{"quiet", "tint", words}, {"link", "good-tint", words}, {"text", "good-tint", words},
		{"good", "surface", words}, {"heed", "surface", words}, {"heed", "ground", edges}, {"fault", "ground", edges},
		{"edge", "surface", edges}, {"edge", "ground", edges},
		{"button", "surface", edges}, {"button", "ground", edges},
	} {
		over, known := colours[pair.over]
		under, also := colours[pair.under]
		if !known || !also {
			t.Errorf("the style names no %s or no %s", pair.over, pair.under)
			continue
		}
		for i, ground := range []string{"light", "dark"} {
			a, b := light(t, over[i]), light(t, under[i])
			if a < b {
				a, b = b, a
			}
			if apart := (a + 0.05) / (b + 0.05); apart < pair.least {
				t.Errorf("on a %s ground, %s (%s) on %s (%s) is %.2f to 1, under %.1f", ground, pair.over, over[i], pair.under, under[i], apart, pair.least)
			}
		}
	}
}
