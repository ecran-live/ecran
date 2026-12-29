package box

import (
	"bufio"
	"encoding/binary"
	"errors"
	"io"
)

// What crosses the pipe between the server and a child is frames: a kind, a
// length, that many bytes.
//
//	the server to the child:  F  the file's text
//	                          A  the ask: the time the child gives it, then what the file is told
//	                          B  a fetch's answer: its status, then its body
//	                          D  a fetch that was not made, and the server's words for why
//	the child to the server:  Q  an address the file wants fetched
//	                          O  the file's answer
//	                          E  what the file said as it failed
//	                          T  the child's own clock ended the file
const (
	theFile  byte = 'F'
	theAsk   byte = 'A'
	fetched  byte = 'B'
	refused  byte = 'D'
	wanted   byte = 'Q'
	answered byte = 'O'
	failed   byte = 'E'
	ended    byte = 'T'
)

// frameMost is the most bytes of one frame. Each side refuses a longer one
// before it reads it, so neither can make the other hold more than this.
const frameMost = 4 << 20

// errFrame is a frame that is longer than a frame may be.
var errFrame = errors.New("a frame longer than a frame may be")

// send writes one frame, whole.
func send(to *bufio.Writer, kind byte, parts ...[]byte) error {
	length := 0
	for _, part := range parts {
		length += len(part)
	}
	if length > frameMost {
		return errFrame
	}
	head := [5]byte{kind}
	binary.LittleEndian.PutUint32(head[1:], uint32(length))
	if _, err := to.Write(head[:]); err != nil {
		return err
	}
	for _, part := range parts {
		if _, err := to.Write(part); err != nil {
			return err
		}
	}
	return to.Flush()
}

// receive reads one frame: its kind and its bytes.
func receive(from *bufio.Reader) (byte, []byte, error) {
	var head [5]byte
	if _, err := io.ReadFull(from, head[:]); err != nil {
		return 0, nil, err
	}
	length := binary.LittleEndian.Uint32(head[1:])
	if length > frameMost {
		return 0, nil, errFrame
	}
	bytes := make([]byte, length)
	if _, err := io.ReadFull(from, bytes); err != nil {
		return 0, nil, err
	}
	return head[0], bytes, nil
}

// number is four bytes as a count: a status, a time in milliseconds.
func number(n uint32) []byte { return binary.LittleEndian.AppendUint32(nil, n) }

// numbered is a frame's bytes that begin with a count, and whether they do.
func numbered(bytes []byte) (uint32, []byte, bool) {
	if len(bytes) < 4 {
		return 0, nil, false
	}
	return binary.LittleEndian.Uint32(bytes), bytes[4:], true
}
