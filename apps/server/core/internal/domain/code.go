package domain

import (
	"strings"
	"time"
)

const (
	// CodeDigits is how long the code is that a device shows and the owner
	// types.
	CodeDigits = 8
	// codeMaxInput bounds what is read of a code somebody typed.
	codeMaxInput = 64

	// TypedCodeLife is how long a code the owner typed stands: long enough
	// for the device that shows it to ask once more, and no longer.
	TypedCodeLife = time.Minute
	// TypedCodeAnswers is how many askers a typed code answers. Each answer
	// is one guess at the code for whoever asked, so they are few.
	TypedCodeAnswers = 4
	// TypedCodeAnswersElsewhere is how many of them go to askers who are not
	// on the network the code was typed from, one to a network. The others
	// are kept for askers who are: whoever asks without end from elsewhere
	// cannot take every answer of a code that was typed beside its device.
	TypedCodeAnswersElsewhere = 2
	// PairingOutcomeLife is how long the page says what came of a code.
	PairingOutcomeLife = 10 * time.Minute
)

// ReadCode is a code as a device made it, however it was typed: the spaces
// and dashes it is shown with are passed over. What is not eight digits is
// not a code, and neither is one of the twelve a person would try first,
// which no device makes.
func ReadCode(typed string) (string, error) {
	if len(typed) > codeMaxInput {
		return "", ErrNotACode
	}
	code := strings.Map(func(r rune) rune {
		if r == ' ' || r == '-' || r == '\t' {
			return -1
		}
		return r
	}, typed)
	if len(code) != CodeDigits {
		return "", ErrNotACode
	}
	for _, r := range code {
		if r < '0' || r > '9' {
			return "", ErrNotACode
		}
	}
	if code == "12345678" || code == "87654321" || strings.Count(code, code[:1]) == CodeDigits {
		return "", ErrNotACode
	}
	return code, nil
}
