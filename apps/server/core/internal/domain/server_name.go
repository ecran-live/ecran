package domain

import (
	"errors"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

// ServerName is what a server is called on the home's network, unless
// whoever starts it or its owner names it. It says nothing of the machine
// or of whose it is.
const ServerName = "Ecran"

// ServerNameMostBytes leaves room in a name on the network, which has 63
// bytes, for the number a name already taken is given: " (2)".
const ServerNameMostBytes = 56

var (
	// ErrNotAServerName: not a name a server may have on the home's network.
	ErrNotAServerName = errors.New("a server's name is one line of at most 56 bytes")
	// ErrNameRuled: the name was given in a variable when the server was
	// started, and the page gives none.
	ErrNameRuled = errors.New("the server's name was given when the server was started, and is not changed here")
)

// NameRecords is where the name the owner gave the server is kept.
type NameRecords interface {
	// ServerName is the name, and whether one was given.
	ServerName() (string, bool)
	// KeepServerName keeps a name, in the place of the one before.
	KeepServerName(name string, since time.Time) error
}

// ReadServerName is the name the server is given: one line, whole or not at
// all, with nothing in it that is not drawn.
func ReadServerName(given string) (string, error) {
	name := strings.TrimSpace(given)
	if name == "" || !utf8.ValidString(name) || len(name) > ServerNameMostBytes {
		return "", ErrNotAServerName
	}
	for _, r := range name {
		if !unicode.IsPrint(r) {
			return "", ErrNotAServerName
		}
	}
	return name, nil
}
