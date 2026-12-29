package resource

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"sort"
)

// The kinds of thing Windows reads beside a program's code, by its own
// numbers.
const (
	KindPicture  = 3
	KindIcon     = 14
	KindSays     = 16
	KindManifest = 24
)

// thing is one thing of a kind, under a number.
type thing struct {
	kind, number int
	bytes        []byte
}

// machines are the processors a program for Windows is built for, each with
// its number in an object file and the number of the one kind of reference
// such a file needs here: "this many bytes from where the program begins".
var machines = map[string][2]uint16{
	"amd64": {0x8664, 0x0003},
	"arm64": {0xAA64, 0x0002},
}

// Write is the object file Go's linker takes the program's picture, its own
// words and what it asks of Windows from, for one processor.
func Write(brand Brand, arch string) ([]byte, error) {
	machine, known := machines[arch]
	if !known {
		return nil, fmt.Errorf("no program for Windows is built for %q", arch)
	}
	drawn, err := brand.pictures()
	if err != nil {
		return nil, err
	}
	var things []thing
	for i, p := range drawn {
		things = append(things, thing{KindPicture, i + 1, p.bytes})
	}
	things = append(things,
		thing{KindIcon, 1, group(drawn)},
		thing{KindSays, 1, says()},
		thing{KindManifest, 1, []byte(Manifest)})
	section, references := tree(things)
	return object(machine[0], machine[1], section, references), nil
}

// tree lays the things out as Windows reads them: a list of the kinds, under
// each kind a list of its numbers, under each number one language, and that
// names where the bytes are and how many. It gives the places in it that
// hold "where the bytes are", which the linker has to set right.
func tree(things []thing) (section []byte, references []uint32) {
	sort.SliceStable(things, func(i, j int) bool {
		if things[i].kind != things[j].kind {
			return things[i].kind < things[j].kind
		}
		return things[i].number < things[j].number
	})
	var kinds []int
	numbers := map[int][]thing{}
	for _, t := range things {
		if len(numbers[t.kind]) == 0 {
			kinds = append(kinds, t.kind)
		}
		numbers[t.kind] = append(numbers[t.kind], t)
	}
	const list, line, named, english = 16, 8, 16, 0x0409
	// Where each part begins: the kinds' list, each kind's list, each
	// thing's list of one language, each thing's naming, the bytes.
	kindAt := map[int]int{}
	at := list + line*len(kinds)
	for _, k := range kinds {
		kindAt[k] = at
		at += list + line*len(numbers[k])
	}
	languageAt := at
	namedAt := languageAt + (list+line)*len(things)
	bytesAt := namedAt + named*len(things)

	var out bytes.Buffer
	put := func(values ...any) {
		for _, v := range values {
			binary.Write(&out, binary.LittleEndian, v)
		}
	}
	head := func(lines int) { put(uint32(0), uint32(0), uint16(0), uint16(0), uint16(0), uint16(lines)) }
	const further = 0x80000000 // what is named is another list
	head(len(kinds))
	for _, k := range kinds {
		put(uint32(k), uint32(kindAt[k])|further)
	}
	n := 0
	for _, k := range kinds {
		head(len(numbers[k]))
		for _, t := range numbers[k] {
			put(uint32(t.number), uint32(languageAt+(list+line)*n)|further)
			n++
		}
	}
	for i := range things {
		head(1)
		put(uint32(english), uint32(namedAt+named*i))
	}
	where := bytesAt
	for i, t := range things {
		references = append(references, uint32(namedAt+named*i))
		put(uint32(where), uint32(len(t.bytes)), uint32(0), uint32(0))
		where += (len(t.bytes) + 7) &^ 7
	}
	for _, t := range things {
		out.Write(t.bytes)
		for out.Len()%8 != 0 {
			out.WriteByte(0)
		}
	}
	return out.Bytes(), references
}

// object is an object file with one part, ".rsrc", as a linker reads one:
// its head, the part's head, the part, the references in it, and the one
// name they are counted from, which is the part's own.
func object(machine, reference uint16, section []byte, references []uint32) []byte {
	const fileHead, partHead, referenceSize = 20, 40, 10
	name := [8]byte{'.', 'r', 's', 'r', 'c'}
	partAt := fileHead + partHead
	referencesAt := partAt + len(section)
	namesAt := referencesAt + referenceSize*len(references)

	var out bytes.Buffer
	put := func(values ...any) {
		for _, v := range values {
			binary.Write(&out, binary.LittleEndian, v)
		}
	}
	// Every moment in the file is nought: it says nothing of when or where
	// it was written.
	put(machine, uint16(1), uint32(0), uint32(namesAt), uint32(1), uint16(0), uint16(0))
	const holdsWhatIsRead = 0x40000040
	put(name, uint32(0), uint32(0), uint32(len(section)), uint32(partAt), uint32(referencesAt), uint32(0),
		uint16(len(references)), uint16(0), uint32(holdsWhatIsRead))
	out.Write(section)
	for _, at := range references {
		put(at, uint32(0), reference)
	}
	const itsOwn = 3 // a name the file keeps to itself
	put(name, uint32(0), int16(1), uint16(0), uint8(itsOwn), uint8(0))
	put(uint32(4)) // the list of longer names: none
	return out.Bytes()
}
