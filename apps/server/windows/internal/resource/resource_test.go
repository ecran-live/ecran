package resource

import (
	"bytes"
	"encoding/binary"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"unicode/utf16"
)

func brand(t *testing.T) Brand {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "brand", "brand.json"))
	if err != nil {
		t.Fatal(err)
	}
	b, err := ReadBrand(text)
	if err != nil {
		t.Fatal(err)
	}
	return b
}

// The picture is the brand's: its tile with round corners, its ground from
// one of its colours to the other, and the fold, whole above its middle and
// fainter below.
func TestThePictureIsDrawnFromTheBrandsNumbers(t *testing.T) {
	drawn := brand(t).Tile(256)
	at := func(x, y int) color.NRGBA { return drawn.NRGBAAt(x, y) }
	if at(0, 0).A != 0 || at(255, 255).A != 0 || at(2, 2).A != 0 {
		t.Fatalf("the tile's corners are not round: %v %v", at(0, 0), at(2, 2))
	}
	if at(128, 2) != (color.NRGBA{0x73, 0x54, 0xE8, 255}) && at(128, 2).A != 255 {
		t.Fatalf("the tile's edge: %v", at(128, 2))
	}
	// The ground: violet where it begins, indigo where it ends.
	first, last := at(40, 40), at(215, 215)
	if first.R < 0x78 || first.B < 0xE0 || last.R > 0x58 || last.B > 0xD8 || first.A != 255 {
		t.Fatalf("the ground runs from %v to %v", first, last)
	}
	// The fold: white above its middle; below it the ground shows through.
	upper, lower := at(120, 110), at(120, 150)
	if upper != (color.NRGBA{255, 255, 255, 255}) {
		t.Fatalf("the fold's upper half: %v", upper)
	}
	if lower.R >= 250 || lower.R < 150 || lower.B < 200 {
		t.Fatalf("the fold's lower half: %v", lower)
	}
	// Beside the fold, the ground; and the fold's corners are round: its
	// sharp corner as the brand's file has it is outside what is drawn
	// whole, the place its rounding reaches is inside.
	if beside := at(60, 128); beside.R > 0x90 {
		t.Fatalf("left of the fold: %v", beside)
	}
	if tip := at(212, 126); tip.R < 200 {
		t.Fatalf("the fold's tip, within its rounding: %v", tip)
	}
	if past := at(222, 126); past.R > 0x90 {
		t.Fatalf("past the fold's tip: %v", past)
	}
	// Small, it is still the tile and the fold.
	small := brand(t).Tile(16)
	if small.NRGBAAt(0, 0).A > 40 || small.NRGBAAt(8, 3).A != 255 || small.NRGBAAt(8, 6).R < 200 {
		t.Fatalf("at 16 pixels: %v %v %v", small.NRGBAAt(0, 0), small.NRGBAAt(8, 3), small.NRGBAAt(8, 6))
	}
}

func TestABrandsFileThatIsNoneIsRefused(t *testing.T) {
	for _, text := range []string{
		``, `{}`, `{"colours":{"violet":"#8b5cf6","indigo":"#4338ca","white":"white"},"fold":{"side":256,"tileCorner":56,"corners":[[88,60],[206,128],[88,196]],"rounding":7,"foldY":128,"lowerOpacity":0.58}}`,
		`{"colours":{"violet":"#8b5cf6","indigo":"#4338ca","white":"#ffffff"},"fold":{"side":256,"tileCorner":56,"corners":[[88,60],[206,128]],"rounding":7,"foldY":128,"lowerOpacity":0.58}}`,
		`{"colours":{"violet":"#8b5cf6","indigo":"#4338ca","white":"#ffffff"},"fold":{"side":0,"tileCorner":56,"corners":[[88,60],[206,128],[88,196]],"rounding":7,"foldY":128,"lowerOpacity":0.58}}`,
		`{"colours":{"violet":"#8b5cf6","indigo":"#4338ca","white":"#ffffff"},"fold":{"side":256,"tileCorner":56,"corners":[[88,60],[206,128],[88,196]],"rounding":7,"foldY":128,"lowerOpacity":58}}`,
	} {
		if _, err := ReadBrand([]byte(text)); err == nil {
			t.Errorf("read as a brand: %s", text)
		}
	}
}

// found is what a walk of an object file's one part finds: each thing by
// its kind and number, as Windows would look it up.
func found(t *testing.T, object []byte, machine uint16, reference uint16) map[[2]int][]byte {
	t.Helper()
	u16 := func(at int) int { return int(binary.LittleEndian.Uint16(object[at:])) }
	u32 := func(at int) int { return int(binary.LittleEndian.Uint32(object[at:])) }
	if u16(0) != int(machine) || u16(2) != 1 || u32(4) != 0 || u16(16) != 0 {
		t.Fatalf("the file's head: a machine %#x, %d parts, written at %d", u16(0), u16(2), u32(4))
	}
	if name := string(object[20:28]); name != ".rsrc\x00\x00\x00" {
		t.Fatalf("the part is named %q", name)
	}
	size, at, referencesAt, references := u32(20+16), u32(20+20), u32(20+24), u16(20+32)
	if at != 60 || referencesAt != at+size || u32(8) != referencesAt+10*references || u32(12) != 1 {
		t.Fatalf("the part is at %d, %d bytes; its references at %d; the names at %d", at, size, referencesAt, u32(8))
	}
	if len(object) != u32(8)+18+4 || u32(len(object)-4) != 4 {
		t.Fatalf("the file is %d bytes, and its names end at %d", len(object), u32(8)+18+4)
	}
	part := object[at : at+size]
	p16 := func(at int) int { return int(binary.LittleEndian.Uint16(part[at:])) }
	p32 := func(at int) int { return int(binary.LittleEndian.Uint32(part[at:])) }
	referred := map[int]bool{}
	for i := 0; i < references; i++ {
		entry := referencesAt + 10*i
		if u32(entry+4) != 0 || u16(entry+8) != int(reference) {
			t.Fatalf("a reference to name %d of the kind %#x", u32(entry+4), u16(entry+8))
		}
		referred[u32(entry)] = true
	}
	things := map[[2]int][]byte{}
	const further = 0x80000000
	kinds := p16(14)
	last := -1
	for k := 0; k < kinds; k++ {
		kind, to := p32(16+8*k), p32(20+8*k)
		if kind <= last || to&further == 0 {
			t.Fatalf("the kinds are not in their order, or name no list: %d after %d", kind, last)
		}
		last = kind
		list := to &^ further
		for n := 0; n < p16(list+14); n++ {
			number, to := p32(list+16+8*n), p32(list+20+8*n)
			language := to &^ further
			if to&further == 0 || p16(language+14) != 1 || p32(language+16) != 0x0409 {
				t.Fatalf("thing %d of kind %d names no one language", number, kind)
			}
			named := p32(language + 20)
			if named&further != 0 || !referred[named] {
				t.Fatalf("thing %d of kind %d: where its bytes are is not a place the linker sets right", number, kind)
			}
			where, length := p32(named), p32(named+4)
			if where+length > len(part) || where%8 != 0 {
				t.Fatalf("thing %d of kind %d is at %d, %d bytes, in a part of %d", number, kind, where, length, len(part))
			}
			things[[2]int{kind, number}] = part[where : where+length]
		}
	}
	if len(referred) != len(things) {
		t.Fatalf("%d references for %d things", len(referred), len(things))
	}
	return things
}

func TestTheObjectFileHoldsThePictureTheWordsAndWhatIsAsked(t *testing.T) {
	b := brand(t)
	for arch, machine := range map[string][2]uint16{"amd64": {0x8664, 3}, "arm64": {0xAA64, 2}} {
		object, err := Write(b, arch)
		if err != nil {
			t.Fatal(err)
		}
		things := found(t, object, machine[0], machine[1])
		if len(things) != len(sizes)+3 {
			t.Fatalf("%s: %d things", arch, len(things))
		}
		// The icon's list names each picture by its size and its number,
		// and each picture is what the list says.
		list := things[[2]int{KindIcon, 1}]
		if len(list) != 6+14*len(sizes) || binary.LittleEndian.Uint16(list[4:]) != uint16(len(sizes)) {
			t.Fatalf("%s: the icon's list is %d bytes", arch, len(list))
		}
		for i, pixels := range sizes {
			entry := list[6+14*i:]
			picture := things[[2]int{KindPicture, int(binary.LittleEndian.Uint16(entry[12:]))}]
			if int(entry[0]) != pixels%256 || int(binary.LittleEndian.Uint32(entry[8:])) != len(picture) || len(picture) == 0 {
				t.Fatalf("%s: the list's picture %d is %d wide, %d bytes; there are %d", arch, i, entry[0], binary.LittleEndian.Uint32(entry[8:]), len(picture))
			}
			if pixels == 256 {
				drawn, err := png.Decode(bytes.NewReader(picture))
				if err != nil || drawn.Bounds().Dx() != 256 {
					t.Fatalf("%s: the largest picture is no PNG of its size: %v", arch, err)
				}
				continue
			}
			// A bitmap: its head says the width, twice the height (the
			// picture and the row of bits under it), 32 bits a pixel.
			row := (pixels + 31) / 32 * 4
			if int(binary.LittleEndian.Uint32(picture[4:])) != pixels || int(binary.LittleEndian.Uint32(picture[8:])) != 2*pixels ||
				binary.LittleEndian.Uint16(picture[14:]) != 32 || len(picture) != 40+4*pixels*pixels+row*pixels {
				t.Fatalf("%s: the picture of %d pixels is %d bytes", arch, pixels, len(picture))
			}
			// Its lowest row is first, and blue is first in a pixel: the
			// pixel in the middle of the upper half is the fold's white,
			// the first one of the lowest row is nothing, and is said so
			// in the row of bits.
			middle := picture[40+4*((pixels-1-pixels*3/8)*pixels+pixels/2):]
			if middle[0] < 200 || middle[2] < 200 || middle[3] != 255 || picture[40+3] != 0 || picture[40+4*pixels*pixels]&0x80 == 0 {
				t.Fatalf("%s: the picture of %d pixels: its middle %v, its first pixel's share %d", arch, pixels, middle[:4], picture[40+3])
			}
		}
		// The program's own words, two bytes a letter.
		words := things[[2]int{KindSays, 1}]
		wide := make([]uint16, len(words)/2)
		for i := range wide {
			wide[i] = binary.LittleEndian.Uint16(words[2*i:])
		}
		text := string(utf16.Decode(wide))
		for _, pair := range Says {
			if !strings.Contains(text, pair[0]+"\x00") || !strings.Contains(text, pair[1]+"\x00") {
				t.Fatalf("%s: the words lack %q", arch, pair)
			}
		}
		if int(binary.LittleEndian.Uint16(words)) != len(words) || binary.LittleEndian.Uint32(words[40:]) != 0xFEEF04BD || !strings.Contains(text, "Ecran Server") {
			t.Fatalf("%s: the words are %d bytes and say %d", arch, len(words), binary.LittleEndian.Uint16(words))
		}
		// What is asked of Windows: never to be run as an administrator
		// by itself.
		asked := string(things[[2]int{KindManifest, 1}])
		if asked != Manifest || !strings.Contains(asked, `level="asInvoker"`) || strings.Contains(asked, "requireAdministrator") || strings.Contains(asked, "highestAvailable") {
			t.Fatalf("%s: what is asked of Windows:\n%s", arch, asked)
		}
	}
	if _, err := Write(b, "386"); err == nil {
		t.Fatal("an object file for a processor no release is built for")
	}
}

// Two writings are the same bytes: nothing in the file is a moment or a
// machine's own.
func TestTheSameIsWrittenEachTime(t *testing.T) {
	b := brand(t)
	first, _ := Write(b, "amd64")
	second, _ := Write(b, "amd64")
	other, _ := Write(b, "arm64")
	if !bytes.Equal(first, second) {
		t.Fatal("two writings differ")
	}
	if bytes.Equal(first, other) || len(first) != len(other) {
		t.Fatal("the two processors' files do not differ by their processor alone")
	}
}
