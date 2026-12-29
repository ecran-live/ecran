package domain_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
)

var start = time.Date(2030, 1, 1, 12, 0, 0, 0, time.UTC)

func TestFirstStartTakesItsWordHoweverItIsTyped(t *testing.T) {
	first, word, err := domain.NewFirstStart(system.Random{}, start)
	if err != nil {
		t.Fatal(err)
	}
	if len(strings.ReplaceAll(word, "-", "")) != 32 {
		t.Fatalf("the word %q is not 160 bits in base32", word)
	}
	for _, typed := range []string{word, strings.ToLower(word), strings.ReplaceAll(word, "-", " "), " " + strings.ReplaceAll(word, "-", "")} {
		if err := first.Try(typed, start); err != nil {
			t.Errorf("the word typed as %q: %v", typed, err)
		}
	}
}

func TestFirstStartWordsDiffer(t *testing.T) {
	_, one, _ := domain.NewFirstStart(system.Random{}, start)
	_, two, _ := domain.NewFirstStart(system.Random{}, start)
	if one == two {
		t.Fatal("two first starts gave the same word")
	}
}

func TestFirstStartClosesAfterItsTries(t *testing.T) {
	first, word, _ := domain.NewFirstStart(system.Random{}, start)
	for i := range domain.FirstStartTries {
		if err := first.Try("not the word", start); !errors.Is(err, domain.ErrWrongWord) {
			t.Fatalf("wrong word %d: %v", i+1, err)
		}
	}
	if err := first.Try(word, start); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("the right word after %d wrong ones: %v", domain.FirstStartTries, err)
	}
	if first.Open(start) {
		t.Fatal("still open")
	}
}

func TestFirstStartClosesAfterItsLife(t *testing.T) {
	first, word, _ := domain.NewFirstStart(system.Random{}, start)
	if err := first.Try(word, start.Add(domain.FirstStartLife-time.Second)); err != nil {
		t.Fatalf("a second before the end: %v", err)
	}
	if err := first.Try(word, start.Add(domain.FirstStartLife)); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("at the end: %v", err)
	}
}

func TestFirstStartAWordWithoutEndIsAWrongOne(t *testing.T) {
	first, _, _ := domain.NewFirstStart(system.Random{}, start)
	if err := first.Try(strings.Repeat("A", 1<<20), start); !errors.Is(err, domain.ErrWrongWord) {
		t.Fatal(err)
	}
}

func TestFirstStartClosedForGood(t *testing.T) {
	first, word, _ := domain.NewFirstStart(system.Random{}, start)
	first.Close()
	if err := first.Try(word, start); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatal(err)
	}
}

func TestNewPassword(t *testing.T) {
	cases := []struct {
		password string
		want     error
	}{
		{"elevenchars", domain.ErrPasswordTooShort},
		{"twelve chars", nil},
		{"пароль-пароль", nil}, // thirteen characters, more bytes
		{"", domain.ErrPasswordTooShort},
		{"\xff\xfe\xfd\xfc\xfb\xfa\xf9\xf8\xf7\xf6\xf5\xf4", domain.ErrPasswordTooShort},
		{strings.Repeat("a", domain.PasswordMaxBytes), nil},
		{strings.Repeat("a", domain.PasswordMaxBytes+1), domain.ErrPasswordTooLong},
	}
	for _, c := range cases {
		if got := domain.CheckNewPassword(c.password); !errors.Is(got, c.want) {
			t.Errorf("%.20q: %v, want %v", c.password, got, c.want)
		}
	}
}

func TestThrottleDoublesAndStops(t *testing.T) {
	var throttle domain.Throttle
	now := start
	if throttle.Wait(now) != 0 {
		t.Fatal("a wait before any wrong password")
	}
	want := []time.Duration{time.Second, 2 * time.Second, 4 * time.Second, 8 * time.Second, 16 * time.Second, 32 * time.Second,
		domain.ThrottleLongestWait, domain.ThrottleLongestWait}
	for i, w := range want {
		throttle.Failed(now)
		if got := throttle.Wait(now); got != w {
			t.Fatalf("after %d wrong: wait %s, want %s", i+1, got, w)
		}
		now = now.Add(w)
		if throttle.Wait(now) != 0 {
			t.Fatalf("after %d wrong and its wait: still waiting", i+1)
		}
	}
	for range 100 {
		throttle.Failed(now)
	}
	if got := throttle.Wait(now); got != domain.ThrottleLongestWait {
		t.Fatalf("after many: %s", got)
	}
	throttle.Passed()
	if throttle.Wait(now) != 0 {
		t.Fatal("a wait after the right password")
	}
	throttle.Failed(now)
	if got := throttle.Wait(now); got != time.Second {
		t.Fatalf("the count was not forgotten: %s", got)
	}
}

func TestSessionEnds(t *testing.T) {
	s := domain.Session{Since: start, Seen: start, Asked: start}
	if !s.Alive(start.Add(domain.SessionIdle-time.Second)) || s.Alive(start.Add(domain.SessionIdle)) {
		t.Error("unused: the end is not where it is said to be")
	}
	used := s
	used.Seen = start.Add(domain.SessionLife - time.Hour)
	if !used.Alive(start.Add(domain.SessionLife-time.Second)) || used.Alive(start.Add(domain.SessionLife)) {
		t.Error("used: the end is not where it is said to be")
	}
	if !s.JustAsked(start.Add(domain.AskedLife-time.Second)) || s.JustAsked(start.Add(domain.AskedLife)) {
		t.Error("asked: the end is not where it is said to be")
	}
}

func TestACodeIsReadHoweverItIsTyped(t *testing.T) {
	for typed, want := range map[string]string{
		"48291357": "48291357", "4829 1357": "48291357", "4829-1357": "48291357", "\t48 29 13 57 ": "48291357", "00000001": "00000001",
	} {
		if got, err := domain.ReadCode(typed); err != nil || got != want {
			t.Errorf("%q: %q %v", typed, got, err)
		}
	}
	for _, typed := range []string{"", " ", "4829135", "482913570", "4829135x", "4829.1357", "４８２９１３５７", "4829 1357\n",
		"00000000", "11111111", "99999999", "12345678", "87654321", strings.Repeat("4829 1357 ", 7)} {
		if got, err := domain.ReadCode(typed); !errors.Is(err, domain.ErrNotACode) || got != "" {
			t.Errorf("%q: %q %v", typed, got, err)
		}
	}
}

func TestACredentialIsMadeAndRead(t *testing.T) {
	credential, id, kept, err := domain.NewCredential(system.Random{})
	if err != nil {
		t.Fatal(err)
	}
	gotID, secret, ok := domain.ReadCredential(credential)
	if !ok || gotID != id || len(id) != 22 || len(secret) != 43 {
		t.Fatalf("%q read as %q %q %v", credential, gotID, secret, ok)
	}
	device := domain.Device{ID: id, Secret: kept}
	other := []byte(secret)
	other[20] ^= 1
	if !device.Holds(secret) || device.Holds(string(other)) || device.Holds(secret[:42]) || device.Holds("") || device.Holds(id) {
		t.Fatal("the secret, and what is not the secret")
	}
	if strings.Contains(credential, string(kept[:])) || strings.Contains(fmt.Sprintf("%x", kept), secret) {
		t.Fatal("what is kept holds the secret")
	}
	second, secondID, _, _ := domain.NewCredential(system.Random{})
	if second == credential || secondID == id {
		t.Fatal("two credentials are one")
	}
	for _, not := range []string{"", ".", id, id + ".", "." + secret, id + secret, id + "." + secret + "A", id[:21] + "." + secret, credential + "." + secret, strings.Repeat("A", 200)} {
		if _, _, ok := domain.ReadCredential(not); ok {
			t.Errorf("%q was read as a credential", not)
		}
	}
}

func TestADevicesNameAndPlatform(t *testing.T) {
	for given, want := range map[string]string{"The television": "The television", "  A phone\t": "A phone", "Wohnzimmer – Fernseher": "Wohnzimmer – Fernseher", "客厅": "客厅"} {
		if got, err := domain.ReadDeviceName(given); err != nil || got != want {
			t.Errorf("%q: %q %v", given, got, err)
		}
	}
	for _, given := range []string{"", "   ", "two\nlines", "a\ttab", "a\x00nothing", "hidden‮", "\xff\xfe", strings.Repeat("n", domain.DeviceNameMaxCharacters+1)} {
		if _, err := domain.ReadDeviceName(given); !errors.Is(err, domain.ErrNotAName) {
			t.Errorf("%q: %v", given, err)
		}
	}
	for _, given := range []string{"", "tvos", "androidtv", "io"} {
		if got, err := domain.ReadPlatform(given); err != nil || got != given {
			t.Errorf("%q: %q %v", given, got, err)
		}
	}
	for _, given := range []string{"t", "tvOS", "tv os", "tv-os", "tvos2", strings.Repeat("a", 17)} {
		if _, err := domain.ReadPlatform(given); !errors.Is(err, domain.ErrNotAName) {
			t.Errorf("%q: %v", given, err)
		}
	}
	// The day is the day where the moment is, and not the world's clock's:
	// a minute before midnight at home is still that day.
	if domain.Day(time.Date(2030, 1, 1, 23, 59, 0, 0, time.FixedZone("west", -5*3600))) != "2030-01-01" {
		t.Fatal("the day is not the day where the moment is")
	}
}
