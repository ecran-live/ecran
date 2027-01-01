// Package signature holds a program for Windows that carries a signature to
// the one that was built: the same bytes, but for what a signature writes.
//
// A release's programs for Windows are signed after they are built, and a
// signature changes a file: its hash is no longer the one anybody who builds
// the commit gets. What a signature may change is written down by the format
// it is made in (Authenticode), and is three things and no fourth:
//
//   - the certificate table, put after the program's last byte, that byte
//     brought to a multiple of eight by noughts first;
//   - the eight bytes of the program's head that say where that table is and
//     how long;
//   - the four bytes of the head that are the file's checksum.
//
// Under holds that a signed file differs from the built one in those alone.
// It judges nothing of the signature itself: whose it is, and whether it
// holds, is Windows' own to say.
package signature

import (
	"encoding/binary"
	"errors"
	"fmt"
)

// Every way a file is not the built one under a signature.
var (
	ErrNoProgram    = errors.New("not a program for Windows")
	ErrSignedBefore = errors.New("the file that was built carries a signature already")
	ErrNoSignature  = errors.New("the file carries no signature")
	ErrNotAtTheEnd  = errors.New("the signature is not the end of the file, right after the program")
	ErrNoTable      = errors.New("what follows the program is not a table of certificates")
	ErrAnotherHead  = errors.New("the two programs' heads are not laid out the same")
)

// The numbers of the format: where a program's head says its own head
// begins, the two kinds of head, and which of a head's directories is the
// certificates'.
const (
	headAt       = 0x3C
	plain32      = 0x10B
	plain64      = 0x20B
	certificates = 4
	checksumAt   = 64
	entry        = 8
	tableHead    = 8
	signedData   = 0x0002
	revisionOne  = 0x0100
	revisionTwo  = 0x0200
	most         = 1 << 30
)

// places are the two places of a program's head that a signature writes:
// the checksum, and the entry of the certificates' directory.
type places struct {
	checksum, directory int
}

// read finds the two places in a program, or says that it is none.
func read(file []byte) (places, error) {
	if len(file) > most || len(file) < headAt+4 || file[0] != 'M' || file[1] != 'Z' {
		return places{}, ErrNoProgram
	}
	head := int(binary.LittleEndian.Uint32(file[headAt:]))
	// The program's mark, its first head of twenty bytes, then the second.
	second := head + 4 + 20
	if head < headAt+4 || second+2 > len(file) || string(file[head:head+4]) != "PE\x00\x00" {
		return places{}, ErrNoProgram
	}
	length := int(binary.LittleEndian.Uint16(file[head+4+16:]))
	var directories int
	switch binary.LittleEndian.Uint16(file[second:]) {
	case plain32:
		directories = 96
	case plain64:
		directories = 112
	default:
		return places{}, ErrNoProgram
	}
	at := places{checksum: second + checksumAt, directory: second + directories + certificates*entry}
	if second+length > len(file) || directories+(certificates+1)*entry > length {
		return places{}, ErrNoProgram
	}
	if binary.LittleEndian.Uint32(file[second+directories-4:]) <= certificates {
		return places{}, ErrNoProgram
	}
	return at, nil
}

// Under holds that signed is built with a signature put on it and nothing
// else changed. Its error says which way it is not.
func Under(signed, built []byte) error {
	theirs, err := read(signed)
	if err != nil {
		return fmt.Errorf("the signed file: %w", err)
	}
	ours, err := read(built)
	if err != nil {
		return fmt.Errorf("the file that was built: %w", err)
	}
	if theirs != ours {
		return ErrAnotherHead
	}
	if binary.LittleEndian.Uint64(built[ours.directory:]) != 0 {
		return ErrSignedBefore
	}
	from := int(binary.LittleEndian.Uint32(signed[theirs.directory:]))
	size := int(binary.LittleEndian.Uint32(signed[theirs.directory+4:]))
	if from == 0 || size == 0 {
		return ErrNoSignature
	}
	// The table begins at the first multiple of eight at or after the
	// program's end, and is the rest of the file.
	if from%8 != 0 || from < len(built) || from-len(built) >= 8 || from > len(signed) || size != len(signed)-from {
		return ErrNotAtTheEnd
	}
	for _, filler := range signed[len(built):from] {
		if filler != 0 {
			return ErrNotAtTheEnd
		}
	}
	if err := table(signed[from:]); err != nil {
		return err
	}
	for at := range built {
		if signed[at] == built[at] {
			continue
		}
		if at >= ours.checksum && at < ours.checksum+4 || at >= ours.directory && at < ours.directory+entry {
			continue
		}
		return fmt.Errorf("the two differ at byte %d, which no signature writes", at)
	}
	return nil
}

// table holds that bytes are certificates one after another, each with its
// own length before it, and nothing between or after them.
func table(bytes []byte) error {
	for len(bytes) > 0 {
		if len(bytes) < tableHead {
			return ErrNoTable
		}
		length := int(binary.LittleEndian.Uint32(bytes))
		revision := binary.LittleEndian.Uint16(bytes[4:])
		kind := binary.LittleEndian.Uint16(bytes[6:])
		// Each is brought to a multiple of eight, as the program was.
		whole := (length + 7) &^ 7
		if length <= tableHead || whole > len(bytes) || kind != signedData || revision != revisionOne && revision != revisionTwo {
			return ErrNoTable
		}
		bytes = bytes[whole:]
	}
	return nil
}
