// Package resource writes what Windows reads of a program beside its code:
// its picture, its name, and what it asks of the system. It writes the
// object file Go's linker takes them from, with Go's standard library and no
// tool of anybody's: the picture is drawn from the brand's own numbers
// (packages/brand/brand.json), as every platform draws it.
//
// Everything here is whole numbers. Two machines then write the same bytes,
// whatever their processors make of a fraction.
package resource

import (
	"encoding/json"
	"errors"
	"fmt"
	"image"
	"image/color"
	"math"
	"strconv"
)

// Brand is what of the brand's file a picture is drawn from: the tile's two
// colours, the mark's colour, and "the fold", a play triangle folded along
// its middle, whole above the fold and fainter below it.
type Brand struct {
	from, to, ink color.NRGBA
	side, corner  int64
	corners       [3][2]int64
	rounding      int64
	foldY         int64
	lower         int64 // the lower half's share of its ink, in thousandths
}

// ReadBrand reads the brand's file.
func ReadBrand(text []byte) (Brand, error) {
	var file struct {
		Colours map[string]string `json:"colours"`
		Fold    struct {
			Side         int64      `json:"side"`
			TileCorner   int64      `json:"tileCorner"`
			Corners      [][2]int64 `json:"corners"`
			Rounding     int64      `json:"rounding"`
			FoldY        int64      `json:"foldY"`
			LowerOpacity float64    `json:"lowerOpacity"`
		} `json:"fold"`
	}
	if err := json.Unmarshal(text, &file); err != nil {
		return Brand{}, fmt.Errorf("the brand's file: %w", err)
	}
	var b Brand
	var err error
	for name, into := range map[string]*color.NRGBA{"violet": &b.from, "indigo": &b.to, "white": &b.ink} {
		if *into, err = colour(file.Colours[name]); err != nil {
			return Brand{}, fmt.Errorf("the brand's colour %s: %w", name, err)
		}
	}
	fold := file.Fold
	if fold.Side <= 0 || fold.Side > 4096 || len(fold.Corners) != 3 || fold.Rounding < 0 || fold.TileCorner < 0 || 2*fold.TileCorner > fold.Side ||
		fold.LowerOpacity < 0 || fold.LowerOpacity > 1 {
		return Brand{}, errors.New("the brand's file: the fold's numbers are not a fold's")
	}
	b.side, b.corner, b.rounding, b.foldY = fold.Side, fold.TileCorner, fold.Rounding, fold.FoldY
	copy(b.corners[:], fold.Corners)
	b.lower = int64(math.Round(fold.LowerOpacity * 1000))
	return b, nil
}

func colour(text string) (color.NRGBA, error) {
	if len(text) != 7 || text[0] != '#' {
		return color.NRGBA{}, errors.New("not written as #rrggbb")
	}
	n, err := strconv.ParseUint(text[1:], 16, 32)
	if err != nil {
		return color.NRGBA{}, errors.New("not written as #rrggbb")
	}
	return color.NRGBA{R: uint8(n >> 16), G: uint8(n >> 8), B: uint8(n), A: 255}, nil
}

const (
	// grain is how many steps one of the brand's units is cut into.
	grain = 64
	// samples is how many places a pixel is looked at, each way.
	samples = 8
)

// Tile draws the mark on its ground, the icon, so many pixels wide and high.
func (b Brand) Tile(pixels int) *image.NRGBA {
	picture := image.NewNRGBA(image.Rect(0, 0, pixels, pixels))
	side := b.side * grain
	at := func(k int) int64 { return int64(2*k+1) * side / int64(2*pixels*samples) }
	for py := 0; py < pixels; py++ {
		for px := 0; px < pixels; px++ {
			var red, green, blue, inside int64
			for sy := 0; sy < samples; sy++ {
				for sx := 0; sx < samples; sx++ {
					x, y := at(px*samples+sx), at(py*samples+sy)
					if !b.onTile(x, y) {
						continue
					}
					inside++
					// The ground runs from one colour to the other along
					// the tile's diagonal.
					along, whole := x+y, 2*side
					r, g, bl := between(b.from.R, b.to.R, along, whole), between(b.from.G, b.to.G, along, whole), between(b.from.B, b.to.B, along, whole)
					if b.onFold(x, y) {
						share := int64(1000)
						if y >= b.foldY*grain {
							share = b.lower
						}
						r, g, bl = over(b.ink.R, r, share), over(b.ink.G, g, share), over(b.ink.B, bl, share)
					}
					red, green, blue = red+r, green+g, blue+bl
				}
			}
			if inside == 0 {
				continue
			}
			const all = samples * samples
			picture.SetNRGBA(px, py, color.NRGBA{
				R: uint8((red + inside/2) / inside), G: uint8((green + inside/2) / inside), B: uint8((blue + inside/2) / inside),
				A: uint8((inside*255 + all/2) / all),
			})
		}
	}
	return picture
}

// between is a colour's part so far along the way from one to the other.
func between(from, to uint8, along, whole int64) int64 {
	return (int64(from)*(whole-along) + int64(to)*along + whole/2) / whole
}

// over is ink laid over a ground, at a share of thousandths.
func over(ink uint8, ground, share int64) int64 {
	return (int64(ink)*share + ground*(1000-share) + 500) / 1000
}

// onTile says whether a place is on the tile: a square with round corners.
func (b Brand) onTile(x, y int64) bool {
	side, r := b.side*grain, b.corner*grain
	if x < 0 || y < 0 || x > side || y > side {
		return false
	}
	cx, cy := x, y
	if x < r {
		cx = r
	} else if x > side-r {
		cx = side - r
	}
	if y < r {
		cy = r
	} else if y > side-r {
		cy = side - r
	}
	dx, dy := x-cx, y-cy
	return dx*dx+dy*dy <= r*r
}

// onFold says whether a place is on the mark: the triangle grown by its
// rounding, which is every place no further than the rounding from it.
func (b Brand) onFold(x, y int64) bool {
	var p [3][2]int64
	for i, c := range b.corners {
		p[i] = [2]int64{c[0] * grain, c[1] * grain}
	}
	r := b.rounding * grain
	var left, right bool
	for i := range p {
		a, c := p[i], p[(i+1)%3]
		dx, dy, wx, wy := c[0]-a[0], c[1]-a[1], x-a[0], y-a[1]
		cross := wx*dy - wy*dx
		left, right = left || cross < 0, right || cross > 0
		// How far from this side: from its nearer end, or from the line
		// where the place is beside it.
		along, length := wx*dx+wy*dy, dx*dx+dy*dy
		switch {
		case along <= 0:
			if wx*wx+wy*wy <= r*r {
				return true
			}
		case along >= length:
			if ex, ey := x-c[0], y-c[1]; ex*ex+ey*ey <= r*r {
				return true
			}
		default:
			if cross*cross <= r*r*length {
				return true
			}
		}
	}
	// Inside the triangle: on the same hand of all three sides.
	return !(left && right)
}
