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
	return "ecran-release 1\nversion 0.1.0\nday 2026-01-31\nsafe 0.1.0\n" +
		hashA + "  28286447  ecran-server-0.1.0-linux-amd64\n" +
		hashB + "  25973748  ecran-server-0.1.0-linux-arm64\n"
}

func TestAReleasesListIsRead(t *testing.T) {
	release, err := ReadRelease([]byte(aRelease()))
	if err != nil {
		t.Fatal(err)
	}
	if release.Version != (ReleaseVersion{0, 1, 0, 0}) || release.Safe != (ReleaseVersion{0, 1, 0, 0}) || !release.Day.Equal(time.Date(2026, 1, 31, 0, 0, 0, 0, time.UTC)) || len(release.Files) != 2 {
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
	head := "ecran-release 1\nversion 0.1.0\nday 2026-01-31\nsafe 0.1.0\n"
	many := head
	for i := range ReleaseFilesMost + 1 {
		many += hashA + "  1  f" + strings.Repeat("0", 3-len(itoa(i))) + itoa(i) + "\n"
	}
	cases := map[string]string{
		"nothing":                        "",
		"no line feed at its end":        good[:len(good)-1],
		"a line more, empty":             good + "\n",
		"a carriage return":              strings.ReplaceAll(good, "\n", "\r\n"),
		"another head":                   strings.Replace(good, "ecran-release 1", "ecran-release 2", 1),
		"no head":                        good[len("ecran-release 1\n"):],
		"no file":                        head,
		"no version":                     strings.Replace(good, "version 0.1.0\n", "", 1),
		"a version of two numbers":       strings.Replace(good, "version 0.1.0", "version 0.1", 1),
		"a version with a letter":        strings.Replace(good, "version 0.1.0", "version 0.1.0b", 1),
		"the version of no release":      strings.Replace(good, "version 0.1.0", "version 0.0.0", 1),
		"no lowest safe version":         strings.Replace(good, "safe 0.1.0\n", "", 1),
		"the lowest safe one before":     strings.Replace(good, "day 2026-01-31\nsafe 0.1.0\n", "safe 0.1.0\nday 2026-01-31\n", 1),
		"a lowest safe one above it":     strings.Replace(good, "safe 0.1.0", "safe 0.1.1", 1),
		"a lowest safe one that is none": strings.Replace(good, "safe 0.1.0", "safe 0.0.0", 1),
		"a stable list held to a beta":   strings.Replace(good, "safe 0.1.0", "safe 0.1.0-beta.3", 1),
		"a lowest safe one, two words":   strings.Replace(good, "safe 0.1.0", "safe 0.1.0 0.0.9", 1),
		"a beta with no number":          strings.Replace(good, "version 0.1.0", "version 0.1.0-beta", 1),
		"a release candidate":            strings.Replace(good, "version 0.1.0", "version 0.1.0-rc.1", 1),
		"a day that is none":             strings.Replace(good, "2026-01-31", "2026-02-31", 1),
		"a day written another way":      strings.Replace(good, "2026-01-31", "2026-1-31", 1),
		"a time after the day":           strings.Replace(good, "2026-01-31", "2026-01-31T00:00:00Z", 1),
		"one space between":              strings.Replace(good, "  28286447  ", " 28286447 ", 1),
		"a tab":                          strings.Replace(good, "  28286447", "\t28286447", 1),
		"a hash in capitals":             strings.Replace(good, hashA, strings.ToUpper(hashA), 1),
		"a short hash":                   strings.Replace(good, hashA, hashA[:63], 1),
		"a size of nothing":              strings.Replace(good, "28286447", "0", 1),
		"a size with a zero before":      strings.Replace(good, "28286447", "028286447", 1),
		"a size with a sign":             strings.Replace(good, "28286447", "+28286447", 1),
		"a size past the most":           strings.Replace(good, "28286447", "1099511627777", 1),
		"a name with a slash":            strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "../ecran-server", 1),
		"a name in capitals":             strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "Ecran-server", 1),
		"a name that begins with a dot":  strings.Replace(good, "ecran-server-0.1.0-linux-amd64", ".ecran-server", 1),
		"a name with a space":            strings.Replace(good, "ecran-server-0.1.0-linux-amd64", "ecran server", 1),
		"a name too long":                head + hashA + "  1  " + strings.Repeat("a", releaseNameMost+1) + "\n",
		"a name twice":                   head + file + file,
		"names out of their order":       head + hashB + "  25973748  ecran-server-0.1.0-linux-arm64\n" + file,
		"more files than the most":       many,
		"a letter that is not ASCII":     strings.Replace(good, "linux-amd64", "linux-amd\u00e964", 1),
		"a byte of nothing":              strings.Replace(good, "linux-amd64", "linux-amd64\x00", 1),
		"the same file, over and over":   good + strings.Repeat(file, UpdatesMost/len(file)),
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

func TestAVersionIsThreeNumbersAndOfABetaItsOwn(t *testing.T) {
	for written, want := range map[string]ReleaseVersion{"0.1.0": {0, 1, 0, 0}, "12.0.99999": {12, 0, 99999, 0}, "0.0.0": {},
		"0.1.0-beta.1": {0, 1, 0, 1}, "2.10.3-beta.99999": {2, 10, 3, 99999}} {
		if got, ok := ReadReleaseVersion(written); !ok || got != want || got.String() != written {
			t.Errorf("%q: %+v %v", written, got, ok)
		}
	}
	for _, written := range []string{"", "1", "1.2", "1.2.3.4", "1.2.", ".1.2", "01.2.3", "1.02.3", "1.2.03", "v1.2.3", "1.2.3-rc1", "1.2.x", "1.2.100000", "1. 2.3", "-1.2.3", "1.2.3\n", "\u0661.2.3",
		// Of a beta: its one word, a number from 1 written as the others,
		// and nothing after it; and no beta of no release.
		"1.2.3-beta", "1.2.3-beta.", "1.2.3-beta.0", "1.2.3-beta.01", "1.2.3-beta.100000", "1.2.3-beta.1.2", "1.2.3-beta.1-beta.2", "1.2.3-Beta.1", "1.2.3-rc.1", "1.2.3-alpha.1",
		"1.2.3.beta.1", "1.2.3~beta.1", "1.2.3-beta1", "1.2-beta.1", "0.0.0-beta.1", "1.2.3-beta.x", "1.2.3-beta.1 "} {
		if got, ok := ReadReleaseVersion(written); ok {
			t.Errorf("%q read as %v", written, got)
		}
	}
	if !(ReleaseVersion{}).IsNone() || (ReleaseVersion{0, 0, 1, 0}).IsNone() || (ReleaseVersion{0, 1, 0, 1}).IsNone() {
		t.Error("which version is none")
	}
	// The kind is the shape, and nothing else says it.
	if (ReleaseVersion{0, 1, 0, 0}).Kind() != ChannelStable || (ReleaseVersion{0, 1, 0, 3}).Kind() != ChannelBeta || (ReleaseVersion{0, 1, 0, 0}).IsBeta() || !(ReleaseVersion{0, 1, 0, 3}).IsBeta() {
		t.Error("which version is a beta's")
	}
	// Numbers, not letters: 0.10.0 is after 0.9.0, and a beta's tenth after
	// its ninth. A beta is before its own stable release, and after the
	// stable release before it.
	order := []ReleaseVersion{{0, 0, 0, 0}, {0, 0, 1, 0}, {0, 1, 0, 1}, {0, 1, 0, 2}, {0, 1, 0, 9}, {0, 1, 0, 10}, {0, 1, 0, 0}, {0, 1, 1, 1}, {0, 1, 1, 0},
		{0, 9, 0, 0}, {0, 10, 0, 3}, {0, 10, 0, 0}, {1, 0, 0, 0}, {1, 0, 2, 0}, {1, 1, 0, 0}, {2, 0, 0, 1}, {2, 0, 0, 0}}
	for i, a := range order {
		for j, b := range order {
			if a.After(b) != (i > j) {
				t.Errorf("%v after %v: %v", a, b, a.After(b))
			}
		}
	}
}

// A beta's list may be held to a beta's number or a stable one; and what is
// kept of a list that was held is read back as strictly.
func TestABetasListAndWhatIsKeptOfOne(t *testing.T) {
	beta := strings.NewReplacer("version 0.1.0", "version 0.2.0-beta.3", "safe 0.1.0", "safe 0.2.0-beta.2").Replace(aRelease())
	release, err := ReadRelease([]byte(beta))
	if err != nil || release.Version != (ReleaseVersion{0, 2, 0, 3}) || release.Safe != (ReleaseVersion{0, 2, 0, 2}) {
		t.Fatalf("%+v %v", release, err)
	}
	if _, err := ReadRelease([]byte(strings.Replace(beta, "safe 0.2.0-beta.2", "safe 0.1.4", 1))); err != nil {
		t.Fatalf("a beta's list held to a stable version: %v", err)
	}
	if _, err := ReadRelease([]byte(strings.Replace(beta, "safe 0.2.0-beta.2", "safe 0.2.0", 1))); !errors.Is(err, ErrNotARelease) {
		t.Fatalf("a beta's list held to its own stable release, which is above it: %v", err)
	}
	day := time.Date(2026, 1, 31, 0, 0, 0, 0, time.UTC)
	held := release.Held("")
	if again, ok := ReadHeldRelease(ChannelBeta, held.Version.String(), held.Safe.String(), held.Day); !ok || again != held || again.IsNone() {
		t.Fatalf("%+v %v", again, ok)
	}
	for name, read := range map[string]func() (HeldRelease, bool){
		"a beta kept as the stable one":  func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "0.2.0-beta.3", "0.1.0", day) },
		"a stable one kept as the beta":  func() (HeldRelease, bool) { return ReadHeldRelease(ChannelBeta, "0.2.0", "0.1.0", day) },
		"no version":                     func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "", "0.1.0", day) },
		"the version of no release":      func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "0.0.0", "0.0.0", day) },
		"a lowest safe one above it":     func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "0.2.0", "0.2.1", day) },
		"a stable one held to a beta":    func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "0.2.0", "0.2.0-beta.1", day) },
		"a lowest safe one that is none": func() (HeldRelease, bool) { return ReadHeldRelease(ChannelStable, "0.2.0", "soon", day) },
	} {
		if held, ok := read(); ok {
			t.Errorf("%s: read as %+v", name, held)
		}
	}
}

func TestTheWordsOfAChoice(t *testing.T) {
	for _, word := range []string{"all", "security", "off"} {
		if check, ok := ReadUpdateCheck(word); !ok || string(check) != word {
			t.Errorf("%q: %v %v", word, check, ok)
		}
	}
	for _, word := range []string{"stable", "beta"} {
		if channel, ok := ReadUpdateChannel(word); !ok || string(channel) != word {
			t.Errorf("%q: %v %v", word, channel, ok)
		}
	}
	for _, word := range []string{"", "All", "on", "none", "stable", "beta", " all"} {
		if check, ok := ReadUpdateCheck(word); ok {
			t.Errorf("a check %q: %v", word, check)
		}
	}
	for _, word := range []string{"", "Stable", "alpha", "all", "stable ", "nightly"} {
		if channel, ok := ReadUpdateChannel(word); ok {
			t.Errorf("a channel %q: %v", word, channel)
		}
	}
	// One address a kind, at the one host.
	if UpdatesAddress(ChannelStable) != "https://updates.ecran.live/stable.txt" || UpdatesAddress(ChannelBeta) != "https://updates.ecran.live/beta.txt" {
		t.Errorf("%s %s", UpdatesAddress(ChannelStable), UpdatesAddress(ChannelBeta))
	}
}

func TestWhatTheFeedGivesIsAListAndItsSignature(t *testing.T) {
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
	heard := Updates{Own: ReleaseVersion{0, 1, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckAll, Channel: ChannelStable}
	if !heard.Asks() || !heard.CouldAsk() || !heard.Newer() || !heard.Tells() || heard.Unsafe() || heard.Told() != heard.Newest {
		t.Fatalf("%+v", heard)
	}
	for _, not := range []Updates{
		{Own: ReleaseVersion{0, 2, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckAll},
		{Own: ReleaseVersion{0, 3, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckAll},
		{Own: ReleaseVersion{0, 2, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 4}, Check: CheckAll},
		{Own: ReleaseVersion{0, 1, 0, 0}, Check: CheckAll},
		{Own: ReleaseVersion{0, 1, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckAll, Off: true},
		{Own: ReleaseVersion{0, 1, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckAll, NoRelease: true},
		{Own: ReleaseVersion{0, 1, 0, 0}, Newest: ReleaseVersion{0, 2, 0, 0}, Check: CheckOff},
	} {
		if not.Newer() || not.Tells() {
			t.Errorf("newer: %+v", not)
		}
	}
	// Who chose to hear nothing asks nobody, and could.
	if off := (Updates{Own: ReleaseVersion{0, 1, 0, 0}, Check: CheckOff}); off.Asks() || !off.CouldAsk() || off.AsksBeta() {
		t.Errorf("%+v", off)
	}
	// The newest beta is asked for by who follows betas, and by who runs
	// one whatever they follow.
	for asks, u := range map[bool][]Updates{
		true: {{Own: ReleaseVersion{0, 1, 0, 0}, Check: CheckAll, Channel: ChannelBeta}, {Own: ReleaseVersion{0, 1, 0, 2}, Check: CheckSecurity, Channel: ChannelStable}},
		false: {{Own: ReleaseVersion{0, 1, 0, 0}, Check: CheckAll, Channel: ChannelStable}, {Own: ReleaseVersion{0, 1, 0, 2}, Check: CheckOff, Channel: ChannelBeta},
			{Own: ReleaseVersion{0, 1, 0, 2}, Check: CheckAll, Channel: ChannelBeta, Off: true}},
	} {
		for _, one := range u {
			if one.AsksBeta() != asks {
				t.Errorf("asks for the newest beta: %v, %+v", !asks, one)
			}
		}
	}
}

// What a server makes of the lists it holds: the newest of what it follows,
// and the lowest safe version of the kind it runs.
func TestWhatAServerMakesOfTheListsItHolds(t *testing.T) {
	v := func(written string) ReleaseVersion {
		version, ok := ReadReleaseVersion(written)
		if !ok {
			t.Fatalf("%q", written)
		}
		return version
	}
	list := func(version, safe string) HeldRelease { return HeldRelease{Version: v(version), Safe: v(safe)} }
	// A fault is in the stable 0.2.0 and in every beta so far; 0.2.1 and
	// 0.3.0-beta.2 mend it.
	stable, beta := list("0.2.1", "0.2.1"), list("0.3.0-beta.2", "0.3.0-beta.2")
	for name, c := range map[string]struct {
		own     string
		channel UpdateChannel
		check   UpdateCheck
		stable  HeldRelease
		beta    HeldRelease
		newest  string
		unsafe  bool
		mends   string
		tells   bool
	}{
		"on stable, below the stable's":              {"0.2.0", ChannelStable, CheckAll, stable, HeldRelease{}, "0.2.1", true, "0.2.1", true},
		"on stable, safe":                            {"0.2.1", ChannelStable, CheckAll, stable, HeldRelease{}, "0.2.1", false, "0.0.0", false},
		"on stable, a beta's list is not its own":    {"0.2.1", ChannelStable, CheckAll, stable, beta, "0.2.1", false, "0.0.0", false},
		"on beta, a safe stable one, told as news":   {"0.2.1", ChannelBeta, CheckAll, stable, beta, "0.3.0-beta.2", false, "0.0.0", true},
		"on beta, a safe stable one, security alone": {"0.2.1", ChannelBeta, CheckSecurity, stable, beta, "0.3.0-beta.2", false, "0.0.0", false},
		"on beta, a faulty beta":                     {"0.3.0-beta.1", ChannelBeta, CheckSecurity, stable, beta, "0.3.0-beta.2", true, "0.3.0-beta.2", true},
		"a faulty beta, gone back to stable":         {"0.3.0-beta.1", ChannelStable, CheckAll, stable, beta, "0.2.1", true, "0.3.0-beta.2", true},
		"an old beta below the stable's":             {"0.2.0-beta.4", ChannelBeta, CheckAll, stable, HeldRelease{}, "0.2.1", true, "0.2.1", true},
		"a stable one overtakes the beta":            {"0.3.0-beta.2", ChannelBeta, CheckAll, list("0.3.0", "0.2.1"), beta, "0.3.0", false, "0.0.0", true},
		"security alone, a newer one that is safe":   {"0.2.1", ChannelStable, CheckSecurity, list("0.2.2", "0.2.1"), HeldRelease{}, "0.2.2", false, "0.0.0", false},
		"nothing held":                               {"0.2.0", ChannelBeta, CheckAll, HeldRelease{}, HeldRelease{}, "0.0.0", false, "0.0.0", false},
		"only betas are out yet":                     {"0.1.0-beta.1", ChannelBeta, CheckAll, HeldRelease{}, list("0.1.0-beta.2", "0.1.0-beta.2"), "0.1.0-beta.2", true, "0.1.0-beta.2", true},
	} {
		got := Updates{Own: v(c.own), Channel: c.channel, Check: c.check}.Hearing(c.stable, c.beta)
		if got.Newest != v(c.newest) || got.Unsafe() != c.unsafe || got.Mends != v(c.mends) || got.Tells() != c.tells {
			t.Errorf("%s: newest %v, unsafe %v, mends %v, tells %v", name, got.Newest, got.Unsafe(), got.Mends, got.Tells())
		}
		if got.Tells() && ((c.unsafe && got.Told() != got.Mends) || (!c.unsafe && got.Told() != got.Newest)) {
			t.Errorf("%s: told of %v", name, got.Told())
		}
	}
}
