package signature

import (
	"encoding/binary"
	"errors"
	"testing"
)

// program is a program for Windows as far as its head goes, with so many
// bytes of code after it: enough of one for what a signature writes.
func program(kind uint16, code int) []byte {
	const head = 0x80
	directories := 112
	if kind == plain32 {
		directories = 96
	}
	length := directories + 16*entry
	file := make([]byte, head+4+20+length+code)
	file[0], file[1] = 'M', 'Z'
	binary.LittleEndian.PutUint32(file[headAt:], head)
	copy(file[head:], "PE\x00\x00")
	binary.LittleEndian.PutUint16(file[head+4+16:], uint16(length))
	second := head + 4 + 20
	binary.LittleEndian.PutUint16(file[second:], kind)
	binary.LittleEndian.PutUint32(file[second+directories-4:], 16)
	for at := second + length; at < len(file); at++ {
		file[at] = byte(at*7 + 3)
	}
	return file
}

// sign puts a signature on a program the way the format says one is put:
// noughts to a multiple of eight, the table after them, where the table is
// in the head, and a checksum.
func sign(built []byte, certificate int) []byte {
	signed := append([]byte{}, built...)
	for len(signed)%8 != 0 {
		signed = append(signed, 0)
	}
	from := len(signed)
	table := make([]byte, (tableHead+certificate+7)&^7)
	binary.LittleEndian.PutUint32(table, uint32(tableHead+certificate))
	binary.LittleEndian.PutUint16(table[4:], revisionTwo)
	binary.LittleEndian.PutUint16(table[6:], signedData)
	for at := tableHead; at < tableHead+certificate; at++ {
		table[at] = 0xC5
	}
	signed = append(signed, table...)
	at, err := read(signed)
	if err != nil {
		panic(err)
	}
	binary.LittleEndian.PutUint32(signed[at.directory:], uint32(from))
	binary.LittleEndian.PutUint32(signed[at.directory+4:], uint32(len(table)))
	binary.LittleEndian.PutUint32(signed[at.checksum:], 0x00C0FFEE)
	return signed
}

func TestASignedProgramIsTheBuiltOneUnderItsSignature(t *testing.T) {
	for _, kind := range []uint16{plain64, plain32} {
		// Every length a program may end at, before it is brought to eight.
		for code := 1000; code < 1009; code++ {
			built := program(kind, code)
			for _, certificate := range []int{1, 8, 1234} {
				if err := Under(sign(built, certificate), built); err != nil {
					t.Errorf("a head of kind %#x, %d bytes of code, a certificate of %d: %v", kind, code, certificate, err)
				}
			}
		}
	}
}

func TestTwoSignaturesOneAfterAnotherAreATable(t *testing.T) {
	built := program(plain64, 1000)
	signed := sign(built, 100)
	at, _ := read(signed)
	second := make([]byte, 24)
	binary.LittleEndian.PutUint32(second, 20)
	binary.LittleEndian.PutUint16(second[4:], revisionTwo)
	binary.LittleEndian.PutUint16(second[6:], signedData)
	signed = append(signed, second...)
	size := binary.LittleEndian.Uint32(signed[at.directory+4:])
	binary.LittleEndian.PutUint32(signed[at.directory+4:], size+uint32(len(second)))
	if err := Under(signed, built); err != nil {
		t.Errorf("a table of two certificates: %v", err)
	}
}

// Each is a signed file that is not the built one under a signature: a
// byte that no signature writes is another, or what was added is more than a
// signature.
func TestWhatIsMoreThanASignatureIsRefused(t *testing.T) {
	built := program(plain64, 1001)
	good := sign(built, 64)
	at, _ := read(good)
	from := int(binary.LittleEndian.Uint32(good[at.directory:]))
	changed := func(change func(signed []byte) []byte) []byte {
		return change(append([]byte{}, good...))
	}
	cases := []struct {
		name   string
		signed []byte
		built  []byte
		want   error
	}{
		{"a byte of the code is another", changed(func(s []byte) []byte { s[len(built)-5] ^= 1; return s }), built, nil},
		{"a byte of the head is another", changed(func(s []byte) []byte { s[at.checksum+4] ^= 1; return s }), built, nil},
		{"the byte before the checksum is another", changed(func(s []byte) []byte { s[at.checksum-1] ^= 1; return s }), built, nil},
		{"the byte after the directory's entry is another", changed(func(s []byte) []byte { s[at.directory+entry] ^= 1; return s }), built, nil},
		{"the noughts before the table are not noughts", changed(func(s []byte) []byte { s[len(built)] = 1; return s }), built, ErrNotAtTheEnd},
		{"something follows the table", changed(func(s []byte) []byte { return append(s, 0, 0, 0, 0, 0, 0, 0, 0) }), built, ErrNotAtTheEnd},
		{"the table is said shorter than what was added", changed(func(s []byte) []byte {
			binary.LittleEndian.PutUint32(s[at.directory+4:], 16)
			return s
		}), built, ErrNotAtTheEnd},
		{"the table is said to begin inside the program", changed(func(s []byte) []byte {
			binary.LittleEndian.PutUint32(s[at.directory:], uint32(from-8))
			binary.LittleEndian.PutUint32(s[at.directory+4:], uint32(len(s)-from+8))
			return s
		}), built, ErrNotAtTheEnd},
		{"more than eight bytes lie between the program and the table", func() []byte {
			signed := sign(append(append([]byte{}, built...), make([]byte, 16)...), 64)
			return signed
		}(), built, ErrNotAtTheEnd},
		{"what was added is no certificate", changed(func(s []byte) []byte { s[from+6] = 9; return s }), built, ErrNoTable},
		{"a certificate says it is longer than the table", changed(func(s []byte) []byte {
			binary.LittleEndian.PutUint32(s[from:], 4096)
			return s
		}), built, ErrNoTable},
		{"a certificate says it is shorter, and bytes follow it", changed(func(s []byte) []byte {
			binary.LittleEndian.PutUint32(s[from:], 24)
			return s
		}), built, ErrNoTable},
		{"the table begins at no multiple of eight", func() []byte {
			// Put right after the program's last byte, with no noughts.
			signed := append(append([]byte{}, built...), good[from:]...)
			binary.LittleEndian.PutUint32(signed[at.directory:], uint32(len(built)))
			binary.LittleEndian.PutUint32(signed[at.directory+4:], uint32(len(good)-from))
			return signed
		}(), built, ErrNotAtTheEnd},
		{"a certificate is its own head and nothing more", func() []byte {
			signed := append([]byte{}, good[:from+tableHead]...)
			binary.LittleEndian.PutUint32(signed[from:], tableHead)
			binary.LittleEndian.PutUint32(signed[at.directory+4:], tableHead)
			return signed
		}(), built, ErrNoTable},
		{"the signed file does not begin as a program does", changed(func(s []byte) []byte { s[0] = 'Z'; return s }), built, ErrNoProgram},
		{"the file carries no signature", built, built, ErrNoSignature},
		{"the file that was built carries one already", sign(good[:from], 64), good, ErrSignedBefore},
		{"the signed file is no program", []byte("#!/bin/sh\n"), built, ErrNoProgram},
		{"the built file is no program", good, []byte("MZ"), ErrNoProgram},
		{"the heads are of two kinds", good, program(plain32, 1001), ErrAnotherHead},
	}
	for _, c := range cases {
		err := Under(c.signed, c.built)
		if err == nil {
			t.Errorf("%s: held", c.name)
			continue
		}
		if c.want != nil && !errors.Is(err, c.want) {
			t.Errorf("%s: refused as %q, want %q", c.name, err, c.want)
		}
	}
}

func TestAProgramIsReadWithinItsBytes(t *testing.T) {
	whole := program(plain64, 64)
	at, _ := read(whole)
	// Cut anywhere, a file is a program or is none: never read past its end.
	for length := 0; length <= at.directory+entry; length++ {
		if _, err := read(whole[:length]); err == nil && length < at.directory+entry {
			t.Errorf("a file cut at %d is read as a program", length)
		}
	}
	few := append([]byte{}, whole...)
	binary.LittleEndian.PutUint32(few[at.directory-certificates*entry-4:], certificates)
	if _, err := read(few); !errors.Is(err, ErrNoProgram) {
		t.Errorf("a head with no directory for certificates: %v", err)
	}
	far := append([]byte{}, whole...)
	binary.LittleEndian.PutUint32(far[headAt:], 0xFFFFFFF0)
	if _, err := read(far); !errors.Is(err, ErrNoProgram) {
		t.Errorf("a head said to begin past the file: %v", err)
	}
}
