package cpace

import (
	"crypto/ecdh"
	"crypto/sha512"
	"errors"
)

const (
	// SessionBytes is a session's id: random, made by the device, sent in
	// the clear with its message.
	SessionBytes = 16
	// MessageBytes is either side's message: a point's u-coordinate.
	MessageBytes = 32
	// ScalarBytes is the random a side makes its message from.
	ScalarBytes = 32
	// ProofBytes is either side's proof that it holds the key.
	ProofBytes = sha512.Size
)

// channel is what a pairing of Ecran's is, said the same by both sides. It
// goes into the generator, so a message made for anything else proves
// nothing here.
var channel = []byte("ecran pairing 1: a device asks, a server answers")

// firstStart is the channel of a first start made from an app: the same
// proof over what the server kept of its word. It is another channel, so
// that a message made for a pairing by a code proves nothing of a word, and
// the other way round.
var firstStart = []byte("ecran first start 1: a device asks, a server answers")

// ErrMessage: not a message of the pairing's. A point of low order is one:
// the draft's abort.
var ErrMessage = errors.New("that is not a message of the pairing's")

// Ask is the device's message: what it sends first, made from the code it
// shows. scalar is ScalarBytes of random, used for this one message.
func Ask(code string, sid, scalar []byte) ([]byte, error) {
	return share([]byte(code), channel, sid, scalar)
}

// Answer is the server's side, whole: its message, and the session it
// shares with the device if the code it was given is the device's. scalar
// is ScalarBytes of random, used for this one answer.
func Answer(code string, sid, asked, scalar []byte) (answer []byte, session *Session, err error) {
	if answer, err = share([]byte(code), channel, sid, scalar); err != nil {
		return nil, nil, err
	}
	k, err := multiply(scalar, asked)
	if err != nil {
		return nil, nil, err
	}
	return answer, newSession(sid, k, asked, nil, answer, nil), nil
}

// AskFirstStart is the device's message of a first start: made from what
// the word hashes to, which is what the server kept of it.
func AskFirstStart(held, sid, scalar []byte) ([]byte, error) {
	return share(held, firstStart, sid, scalar)
}

// AnswerFirstStart is the server's side of a first start, whole: its
// message, and the session it shares with the device if the device was
// typed the word.
func AnswerFirstStart(held, sid, asked, scalar []byte) (answer []byte, session *Session, err error) {
	if answer, err = share(held, firstStart, sid, scalar); err != nil {
		return nil, nil, err
	}
	k, err := multiply(scalar, asked)
	if err != nil {
		return nil, nil, err
	}
	return answer, newSession(sid, k, asked, nil, answer, nil), nil
}

// Hear is the device's side once the server answered: the session, from the
// scalar its own message was made with.
func Hear(sid, scalar, asked, answer []byte) (*Session, error) {
	if len(sid) != SessionBytes || len(asked) != MessageBytes {
		return nil, ErrMessage
	}
	k, err := multiply(scalar, answer)
	if err != nil {
		return nil, err
	}
	return newSession(sid, k, asked, nil, answer, nil), nil
}

// share is a side's message: its scalar times the generator.
func share(prs, ci, sid, scalar []byte) ([]byte, error) {
	if len(sid) != SessionBytes {
		return nil, ErrMessage
	}
	return multiply(scalar, generator(prs, ci, sid))
}

// multiply is a scalar times a point, as X25519 does it: the scalar is made
// a multiple of the curve's cofactor, and a point of low order, which
// would give the same result whatever the scalar, is refused.
func multiply(scalar, point []byte) ([]byte, error) {
	if len(scalar) != ScalarBytes || len(point) != MessageBytes {
		return nil, ErrMessage
	}
	private, err := ecdh.X25519().NewPrivateKey(scalar)
	if err != nil {
		return nil, ErrMessage
	}
	public, err := ecdh.X25519().NewPublicKey(point)
	if err != nil {
		return nil, ErrMessage
	}
	product, err := private.ECDH(public)
	if err != nil {
		return nil, ErrMessage
	}
	return product, nil
}

// intermediateKey is the draft's ISK: the shared point, never used or shown
// by itself, hashed with the session and with both messages as they were
// seen.
func intermediateKey(sid, k, ya, ada, yb, adb []byte) [sha512.Size]byte {
	return sha512.Sum512(append(lvCat([]byte(dsi+"_ISK"), sid, k), transcript(ya, ada, yb, adb)...))
}
