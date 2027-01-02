package domain

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"testing"
	"time"
)

// The contract's vectors of a release's list: what an app's code is held
// to as well, so that the two read a version, a list and what the feed gives
// the same way, and make the same of the lists they hold.
type releaseVectors struct {
	Versions struct{ Ordered, Refused []string }
	Lists    struct {
		Read []struct {
			What, Text, Version, Day, Safe string
			Files                          []struct {
				Name   string
				Size   int64
				SHA256 string `json:"sha256"`
			}
		}
		Refused []struct{ What, Text string }
	}
	Feed struct {
		Split   []struct{ What, Answer, List, Signature string }
		Refused []struct{ What, Answer string }
	}
	Hearing struct {
		Cases []struct {
			What, Own, Channel, Check string
			Stable, Beta              *struct{ Version, Safe string }
			Newest, Mends             string
			Unsafe, Tells             bool
			Told                      *string
		}
	}
}

func readReleaseVectors(t *testing.T) releaseVectors {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "packages", "contract", "vectors", "release.json"))
	if err != nil {
		t.Fatal(err)
	}
	var vectors releaseVectors
	if err := json.Unmarshal(text, &vectors); err != nil {
		t.Fatal(err)
	}
	return vectors
}

func TestTheVectorsOfAVersionHold(t *testing.T) {
	vectors := readReleaseVectors(t).Versions
	if len(vectors.Ordered) < 15 || len(vectors.Refused) < 30 {
		t.Fatalf("%d and %d: the file is not the one that was written", len(vectors.Ordered), len(vectors.Refused))
	}
	var order []ReleaseVersion
	for _, written := range vectors.Ordered {
		version, ok := ReadReleaseVersion(written)
		if !ok || version.String() != written {
			t.Fatalf("%q: %v %v", written, version, ok)
		}
		order = append(order, version)
	}
	for i, a := range order {
		for j, b := range order {
			if a.After(b) != (i > j) {
				t.Errorf("%v after %v: %v", a, b, a.After(b))
			}
		}
	}
	for _, written := range vectors.Refused {
		if version, ok := ReadReleaseVersion(written); ok {
			t.Errorf("%q read as %v", written, version)
		}
	}
}

func TestTheVectorsOfAListHold(t *testing.T) {
	vectors := readReleaseVectors(t)
	if len(vectors.Lists.Read) < 4 || len(vectors.Lists.Refused) < 40 || len(vectors.Feed.Split) < 1 || len(vectors.Feed.Refused) < 5 {
		t.Fatal("the file is not the one that was written")
	}
	for _, c := range vectors.Lists.Read {
		release, err := ReadRelease([]byte(c.Text))
		if err != nil {
			t.Errorf("%s: %v", c.What, err)
			continue
		}
		day, err := time.Parse(time.DateOnly, c.Day)
		if err != nil || release.Version.String() != c.Version || release.Safe.String() != c.Safe || !release.Day.Equal(day) || len(release.Files) != len(c.Files) {
			t.Errorf("%s: %+v", c.What, release)
			continue
		}
		for i, file := range c.Files {
			if release.Files[i] != (ReleaseFile{Name: file.Name, Size: file.Size, SHA256: file.SHA256}) {
				t.Errorf("%s: %+v", c.What, release.Files[i])
			}
		}
	}
	for _, c := range vectors.Lists.Refused {
		if _, err := ReadRelease([]byte(c.Text)); !errors.Is(err, ErrNotARelease) {
			t.Errorf("%s: read, %v", c.What, err)
		}
	}
	for _, c := range vectors.Feed.Split {
		if list, signature, ok := SplitSigned([]byte(c.Answer)); !ok || string(list) != c.List || string(signature) != c.Signature {
			t.Errorf("%s: %q %q %v", c.What, list, signature, ok)
		}
	}
	for _, c := range vectors.Feed.Refused {
		if _, _, ok := SplitSigned([]byte(c.Answer)); ok {
			t.Errorf("%s: taken apart", c.What)
		}
	}
}

func TestTheVectorsOfWhatIsMadeOfTheListsHold(t *testing.T) {
	cases := readReleaseVectors(t).Hearing.Cases
	if len(cases) < 13 {
		t.Fatalf("%d cases: the file is not the one that was written", len(cases))
	}
	v := func(written string) ReleaseVersion {
		version, ok := ReadReleaseVersion(written)
		if !ok {
			t.Fatalf("%q", written)
		}
		return version
	}
	list := func(given *struct{ Version, Safe string }) HeldRelease {
		if given == nil {
			return HeldRelease{}
		}
		return HeldRelease{Version: v(given.Version), Safe: v(given.Safe)}
	}
	for _, c := range cases {
		channel, isChannel := ReadUpdateChannel(c.Channel)
		check, isCheck := ReadUpdateCheck(c.Check)
		if !isChannel || !isCheck {
			t.Fatalf("%s: %q %q", c.What, c.Channel, c.Check)
		}
		got := Updates{Own: v(c.Own), Channel: channel, Check: check}.Hearing(list(c.Stable), list(c.Beta))
		if got.Newest != v(c.Newest) || got.Unsafe() != c.Unsafe || got.Mends != v(c.Mends) || got.Tells() != c.Tells {
			t.Errorf("%s: newest %v, unsafe %v, mends %v, tells %v", c.What, got.Newest, got.Unsafe(), got.Mends, got.Tells())
		}
		if (c.Told != nil) != got.Tells() || (c.Told != nil && got.Told() != v(*c.Told)) {
			t.Errorf("%s: told of %v", c.What, got.Told())
		}
	}
}
