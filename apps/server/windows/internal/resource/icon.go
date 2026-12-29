package resource

import (
	"bytes"
	"encoding/binary"
	"image"
	"image/png"
)

// sizes are the pictures an icon holds, in pixels: what Windows shows in a
// tray, a list, a taskbar and a folder's large view, at each scaling of a
// screen.
var sizes = []int{16, 20, 24, 32, 40, 48, 64, 256}

// picture is one of an icon's pictures, as Windows keeps one.
type picture struct {
	pixels int
	bytes  []byte
}

// pictures draws the icon at every size. The largest is kept as a PNG, which
// Windows reads there; the others as it keeps a bitmap, which every part of
// it reads.
func (b Brand) pictures() ([]picture, error) {
	var all []picture
	for _, pixels := range sizes {
		drawn := b.Tile(pixels)
		if pixels < 256 {
			all = append(all, picture{pixels, bitmap(drawn)})
			continue
		}
		var out bytes.Buffer
		if err := (&png.Encoder{CompressionLevel: png.BestCompression}).Encode(&out, drawn); err != nil {
			return nil, err
		}
		all = append(all, picture{pixels, out.Bytes()})
	}
	return all, nil
}

// bitmap is a picture as an icon holds a bitmap: its head, its pixels from
// the lowest row up, blue first, and after them a row of bits a pixel that
// says where nothing is drawn.
func bitmap(drawn *image.NRGBA) []byte {
	side := drawn.Rect.Dx()
	var out bytes.Buffer
	binary.Write(&out, binary.LittleEndian, struct {
		Size          uint32
		Width, Height int32
		Planes, Bits  uint16
		Compression   uint32
		ImageSize     uint32
		X, Y          int32
		Used, Needed  uint32
	}{Size: 40, Width: int32(side), Height: int32(2 * side), Planes: 1, Bits: 32, ImageSize: uint32(4 * side * side)})
	for y := side - 1; y >= 0; y-- {
		for x := 0; x < side; x++ {
			c := drawn.NRGBAAt(x, y)
			out.Write([]byte{c.B, c.G, c.R, c.A})
		}
	}
	row := (side + 31) / 32 * 4
	for y := side - 1; y >= 0; y-- {
		bits := make([]byte, row)
		for x := 0; x < side; x++ {
			if drawn.NRGBAAt(x, y).A == 0 {
				bits[x/8] |= 0x80 >> (x % 8)
			}
		}
		out.Write(bits)
	}
	return out.Bytes()
}

// group is the list of an icon's pictures: each one's size and the number it
// is kept under.
func group(all []picture) []byte {
	var out bytes.Buffer
	binary.Write(&out, binary.LittleEndian, [3]uint16{0, 1, uint16(len(all))})
	for i, p := range all {
		side := uint8(p.pixels) // 256 is written as nought
		binary.Write(&out, binary.LittleEndian, struct {
			Width, Height, Colours, Reserved uint8
			Planes, Bits                     uint16
			Bytes                            uint32
			Number                           uint16
		}{Width: side, Height: side, Planes: 1, Bits: 32, Bytes: uint32(len(p.bytes)), Number: uint16(i + 1)})
	}
	return out.Bytes()
}
