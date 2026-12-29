package domain

import (
	"errors"
	"strings"
	"testing"
	"time"
)

const (
	hashA = "93e620ff3af517b3ffe90238063fce48c8559b817e8cacbeecb945f4b7761913"
	hashB = "c2dbe6e017d3d582bb548797d295b670f010a92bc5422ff6f65b01dcd742c5db"
)

func aRelease() string {
	return "ecran-release 1\nversion 0.1.0\nday 2026-01-31\n" +
		hashA + "  28286447  ecran-server-0.1.0-linux-amd64\n" +
		hashB + "  25973748  ecran-server-0.1.0-linux-arm64\n"
}

func TestAReleasesListIsRead(t *testing.T) {
	release, err := ReadRelease([]byte(aRelease()))
	if err != nil {
		t.Fatal(err)
	}
	if release.Version != (ReleaseVersion{0, 1, 0}) || !release.Day.Equal(time.Date(2026, 1, 31, 0, 0, 0, 0, time.UTC)) || len(release.Files) != 2 {
		t.Fatalf("%+v", release)
	}
	if file := release.Files[1]; file.Name != "ecran-server-0.1.0-linux-arm64" || file.Size != 25973748 || file.SHA256 != hashB {
		t.Fatalf("%+v", file)
	}
}

// A list is signed as its bytes stand, so there is one way to write one.
func TestAListIsWrittenOneWay(t *testing.T) {
	good := aRelease()
	file := hashA + "  28286447  ecran-server-0.1.0-linux-amd64\n"
	head := "ecran-release 1\nversion 0.1.0\nday 2026-01-31\n"
	many := head
	for i := range ReleaseFilesMost + 1 {
		many += hashA + "  1  f" + strings.Repeat("0", 3-len(itoa(i))) + itoa(i) + "\n"
	}
	cases := map[string]string{
		"nothing":                       "",
		"no line feed at its end":       good[:len(good)-1],
		"a line more, empty":            good + "\n",
		"a carriage return":             strings.ReplaceAll(good, "\n", "\r\n"),
		"another head":                  strings.Replace(good, "ecran-release 1", "ecran-release 2", 1),
		"no head":                       good[len("ecran-release 1\n"):],
		"no file":                       head,
		"no version":                    strings.Replace(good, "version 0.1.0\n", "", 1),
		"a version of two numbers":      strings.Replace(good, "version 0.1.0", "version 0.1", 1),
		"a version with a letter":       strings.Replace(good, "version 0.1.0", "version 0.1.0b", 1),
		"the version of no release":     strings.Replace(good, "version 0.1.0", "version 0.0.0", 1),
		"a day that is none":            strings.Replace(good, "2026-01-31", "2026-02-31", 1),
		"a day written another way":     strings.Replace(good, "2026-01-31", "2026-1-31", 1),
		"a time after the day":          strings.Replace(good, "2026-01-31", "2026-01-31T00:00:00Z", 1),
		"one space between":             strings.Replace(good, "  28286447  ", " 28286447 ", 1),
		"a tab":                         strings.Replace(good, "  28286447", "\t28286447", 1),
		"a hash in capitals":            strings.Replace(good, hashA, strings.ToUpper(hashA), 1),
		"a short hash":                  strings.Replace(good, hashA, hashA[:63], 1),
		"a size of nothing":             strings.Replace(good, "28286447", "0", 1),
		"a size with a zero before":     strings.Replace(good, "28286447", "028286447", 1),
		"a size with a sign":            strings.Replace(good, "28286447", "+28286447", 1),
		"a size past the most":          strings.Replace(good, "28286447", "1099511627777", 1),
		"a name with a slash":           strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "../ecran-server", 1),
		"a name in capitals":            strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "Ecran-server", 1),
		"a name that begins with a dot": strings.Replace(good, "ecran-server-0.1.0-linux-amd64", ".ecran-server", 1),
		"a name with a space":           strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "ecran server", 1),
		"a name too long":               head + hashA + "  1  " + strings.Repeat("a", releaseNameMost+1) + "\n",
		"a name twice":                  head + file + file,
		"names out of their order":      head + hashB + "  25973748  ecran-server-0.1.0-linux-arm64\n" + file,
		"more files than the most":      many,
		"a letter that is not ASCII":    strings.Replace(good, "linux-amd64", "linux-amd\u00e964", 1),
		"a byte of nothing":             strings.Replace(good, "linux-amd64", "linux-amd64\x00", 1),
		"the same file, over and over":  good + strings.Repeat(file, UpdatesMost/len(file)),
	}
	for name, text := range cases {
		if _, err := ReadRelease([]byte(text)); !errors.Is(err, ErrNotARelease) {
			t.Errorf("%s: read, %v", name, err)
		}
	}
	// At the most, it is read.
	most := head
	for i := range ReleaseFilesMost {
		most += hashA + "  1  f" + strings.Repeat("0", 3-len(itoa(i))) + itoa(i) + "\n"
	}
	if release, err := ReadRelease([]byte(most)); err != nil || len(release.Files) != ReleaseFilesMost {
		t.Fatalf("%d files: %v", len(release.Files), err)
	}
}

func itoa(i int) string {
	return ReleaseVersion{Patch: i}.String()[len("0.0."):]
}

func TestAVersionIsThreeNumbers(t *testing.T) {
	for written, want := range map[string]ReleaseVersion{"0.1.0": {0, 1, 0}, "12.0.99999": {12, 0, 99999}, "0.0.0": {}} {
		if got, ok := ReadReleaseVersion(written); !ok || got != want || got.String() != written {
			t.Errorf("%q: %+v %v", written, got, ok)
		}
	}
	for _, written := range []string{"", "1", "1.2", "1.2.3.4", "1.2.", ".1.2", "01.2.3", "1.02.3", "1.2.03", "v1.2.3", "1.2.3-rc1", "1.2.x", "1.2.100000", "1. 2.3", "-1.2.3", "1.2.3\n", "\u0661.2.3"} {
		if got, ok := ReadReleaseVersion(written); ok {
			t.Errorf("%q read as %v", written, got)
		}
	}
	if !(ReleaseVersion{}).IsNone() || (ReleaseVersion{0, 0, 1}).IsNone() {
		t.Error("which version is none")
	}
	// Numbers, not letters: 0.10.0 is after 0.9.0.
	order := []ReleaseVersion{{0, 0, 0}, {0, 0, 1}, {0, 1, 0}, {0, 9, 0}, {0, 10, 0}, {1, 0, 0}, {1, 0, 2}, {1, 1, 0}, {2, 0, 0}}
	for i, a := range order {
		for j, b := range order {
			if a.After(b) != (i > j) {
				t.Errorf("%v after %v: %v", a, b, a.After(b))
			}
		}
	}
}

func TestWhatTheSiteGivesIsAListAndItsSignature(t *testing.T) {
	signature := releaseSignature + "AAAA\n-----END SSH SIGNATURE-----\n"
	list, signed, ok := SplitSigned([]byte(aRelease() + signature))
	if !ok || string(list) != aRelease() || string(signed) != signature {
		t.Fatalf("%q %q %v", list, signed, ok)
	}
	for _, answer := range []string{"", aRelease(), signature, strings.TrimSuffix(aRelease(), "\n") + signature, "<html>not found</html>"} {
		if _, _, ok := SplitSigned([]byte(answer)); ok {
			t.Errorf("taken apart: %q", answer)
		}
	}
}

func TestANewerVersionIsOutOnlyForAServerThatAsks(t *testing.T) {
	heard := Updates{Own: ReleaseVersion{0, 1, 0}, Newest: ReleaseVersion{0, 2, 0}}
	if !heard.Asks() || !heard.Newer() {
		t.Fatalf("%+v", heard)
	}
	for _, not := range []Updates{
		{Own: ReleaseVersion{0, 2, 0}, Newest: ReleaseVersion{0, 2, 0}},
		{Own: ReleaseVersion{0, 3, 0}, Newest: ReleaseVersion{0, 2, 0}},
		{Own: ReleaseVersion{0, 1, 0}},
		{Own: ReleaseVersion{0, 1, 0}, Newest: ReleaseVersion{0, 2, 0}, Off: true},
		{Own: ReleaseVersion{0, 1, 0}, Newest: ReleaseVersion{0, 2, 0}, NoRelease: true},
	} {
		if not.Newer() {
			t.Errorf("newer: %+v", not)
		}
	}
}
