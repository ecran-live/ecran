package signed

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// The contract's vectors of a release's list: what an app's code is held
// to as well, so that the two read a signature the same way.
type vectorsCase struct {
	What      string  `json:"what"`
	Namespace *string `json:"namespace"`
	Keys      *string `json:"keys"`
	Text      *string `json:"text"`
	Signature *string `json:"signature"`
}

func TestTheVectorsOfASignatureHold(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "contract", "vectors", "release.json"))
	if err != nil {
		t.Fatal(err)
	}
	var vectors struct {
		Signature struct {
			Namespace, Keys, Text, Signature string
			Held, Refused                    []vectorsCase
		}
	}
	if err := json.Unmarshal(text, &vectors); err != nil {
		t.Fatal(err)
	}
	of := vectors.Signature
	or := func(one *string, other string) string {
		if one != nil {
			return *one
		}
		return other
	}
	held := func(c vectorsCase) error {
		keys, err := ReadKeys(or(c.Keys, of.Keys))
		if err != nil {
			t.Fatalf("%s: %v", c.What, err)
		}
		return By(keys, or(c.Namespace, of.Namespace), []byte(or(c.Text, of.Text)), []byte(or(c.Signature, of.Signature)))
	}
	if len(of.Held) < 4 || len(of.Refused) < 20 {
		t.Fatalf("%d held and %d refused: the file is not the one that was written", len(of.Held), len(of.Refused))
	}
	for _, c := range of.Held {
		if err := held(c); err != nil {
			t.Errorf("%s: %v", c.What, err)
		}
	}
	for _, c := range of.Refused {
		if err := held(c); !errors.Is(err, ErrNotSigned) {
			t.Errorf("%s: %v", c.What, err)
		}
	}
}

// An app that holds a list itself carries the project's keys as the server
// does: Ecran for a Mac, in its Swift package. Its lines are held equal to
// the server's file here, so that a key that changes changes in both: an app
// with an older key would trust a list the server no longer does, or none.
func TestTheAppsCarryTheSameKeys(t *testing.T) {
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "apple-kit", "Sources", "Releases", "ReleaseKeys.swift"))
	if err != nil {
		t.Fatal(err)
	}
	lines := func(text string) []string {
		var found []string
		for _, line := range strings.Split(text, "\n") {
			line = strings.TrimSpace(line)
			if fields := strings.Fields(line); len(fields) >= 3 && fields[1] == kind && !strings.HasPrefix(line, "#") && !strings.HasPrefix(line, "/") {
				found = append(found, line)
			}
		}
		return found
	}
	own, theirs := lines(keys), lines(string(text))
	if len(own) == 0 || !slices.Equal(own, theirs) {
		t.Fatalf("the server's keys:\n%s\nthe app's:\n%s", strings.Join(own, "\n"), strings.Join(theirs, "\n"))
	}
	if read, err := ReadKeys(strings.Join(theirs, "\n")); err != nil || len(read) != len(Keys()) {
		t.Fatalf("%v, %d keys", err, len(read))
	}
}
