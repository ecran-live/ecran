package domain_test

import (
	"errors"
	"math"
	"net/netip"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// T9: a plugin is named by whoever runs the server, and the server reaches it
// on this machine or the home's network, and nowhere else.

func TestAPluginsNameIsAFilesName(t *testing.T) {
	for _, good := range []string{"media", "ab", "a-library-2", strings.Repeat("a", 32)} {
		if _, err := domain.ReadPluginName(good); err != nil {
			t.Errorf("%q: %v", good, err)
		}
	}
	for _, bad := range []string{"", "a", "Media", "2media", "-media", "me dia", "media/x", "../keys", "media.key", strings.Repeat("a", 33), "m\u00e9di\u0430"} {
		if _, err := domain.ReadPluginName(bad); !errors.Is(err, domain.ErrNotAPluginName) {
			t.Errorf("%q is taken for a plugin's name", bad)
		}
	}
}

func TestAPluginListensOnThisMachineOrTheHomesNetwork(t *testing.T) {
	for given, want := range map[string]string{
		"http://127.0.0.1:32727":    "http://127.0.0.1:32727",
		"http://[::1]:32727/":       "http://[::1]:32727",
		"http://media:7000":         "http://media:7000",
		"http://Media.Home.Arpa:80": "http://media.home.arpa:80",
		"http://192.168.1.5:7000":   "http://192.168.1.5:7000",
		"http://10.0.0.2:7000":      "http://10.0.0.2:7000",
		"http://172.18.0.4:7000":    "http://172.18.0.4:7000",
	} {
		if got, err := domain.ReadPluginAddress(given); err != nil || got != want {
			t.Errorf("%q: %q %v", given, got, err)
		}
	}
	for _, bad := range []string{
		"", "127.0.0.1:32727", "https://127.0.0.1:32727", "http://127.0.0.1", "http://127.0.0.1:0", "http://127.0.0.1:65536",
		"http://user@127.0.0.1:1", "http://127.0.0.1:1/v1", "http://127.0.0.1:1?a=b", "http://127.0.0.1:1#a", "http://127.0.0.1:1/?",
		"http://198.51.100.7:80", "http://169.254.169.254:80", "http://100.64.0.1:80", "http://0.0.0.0:80", "http://[::]:80",
		"http://[fe80::1%25en0]:80", "http://224.0.0.1:80", "http://me_dia:80", "http://-media:80", "http://media..home:80",
		"file:///etc/passwd", "gopher://127.0.0.1:70",
	} {
		if _, err := domain.ReadPluginAddress(bad); !errors.Is(err, domain.ErrNotAPluginAddress) {
			t.Errorf("%q is taken for a plugin's address", bad)
		}
	}
}

func TestAPluginMayBeOnThisMachineOrTheHomesNetworkAlone(t *testing.T) {
	for _, here := range []string{"127.0.0.1", "127.8.9.10", "::1", "::ffff:127.0.0.1", "10.1.2.3", "172.16.0.1", "172.31.255.254", "192.168.0.1", "fd00::1", "::ffff:192.168.1.2"} {
		if !domain.PluginMayBeAt(netip.MustParseAddr(here)) {
			t.Errorf("%s is refused", here)
		}
	}
	for _, elsewhere := range []string{"198.51.100.7", "2001:db8::1", "169.254.169.254", "fe80::1", "100.64.0.1", "100.127.255.254", "0.0.0.0", "::", "224.0.0.251", "ff02::fb", "172.32.0.1", "255.255.255.255", "::ffff:198.51.100.7"} {
		if domain.PluginMayBeAt(netip.MustParseAddr(elsewhere)) {
			t.Errorf("%s is taken", elsewhere)
		}
	}
}

func TestAPluginsKeyIsOneLineOfEnough(t *testing.T) {
	key := strings.Repeat("k", domain.PluginKeyMinBytes)
	for _, kept := range []string{key, key + "\n", key + "\r\n"} {
		if got, err := domain.ReadPluginKey([]byte(kept)); err != nil || got != key {
			t.Errorf("%q: %q %v", kept, got, err)
		}
	}
	for _, bad := range []string{"", key[1:], key[1:] + "\n", "a " + key, key + "\n\n", key + "\x00", strings.Repeat("k", 257), key + "\u00e9"} {
		if _, err := domain.ReadPluginKey([]byte(bad)); !errors.Is(err, domain.ErrNotAPluginKey) {
			t.Errorf("%q is taken for a key", bad)
		}
	}
}

func number(n int) *int { return &n }

func TestATitleIsAskedByItsIDs(t *testing.T) {
	if asked, err := domain.ReadAsked("movie", "tt0063350", nil, nil); err != nil || asked.Kind != domain.Movie || asked.Season != 0 {
		t.Fatalf("a film: %+v %v", asked, err)
	}
	if asked, err := domain.ReadAsked("series", "tt0108778", number(0), number(2)); err != nil || asked.Season != 0 || asked.Episode != 2 {
		t.Fatalf("a special: %+v %v", asked, err)
	}
	if _, err := domain.ReadAsked("series", "tt10872600", number(2024), number(1)); err != nil {
		t.Fatalf("a season named by its year, an id of eight digits: %v", err)
	}
	for name, bad := range map[string]func() error{
		"a film with an episode":       func() error { _, err := domain.ReadAsked("movie", "tt0063350", number(1), number(1)); return err },
		"a series without its season":  func() error { _, err := domain.ReadAsked("series", "tt0108778", nil, number(1)); return err },
		"a series without its episode": func() error { _, err := domain.ReadAsked("series", "tt0108778", number(1), nil); return err },
		"episode nought":               func() error { _, err := domain.ReadAsked("series", "tt0108778", number(1), number(0)); return err },
		"a season below nought":        func() error { _, err := domain.ReadAsked("series", "tt0108778", number(-1), number(1)); return err },
		"a kind not known":             func() error { _, err := domain.ReadAsked("episode", "tt0108778", nil, nil); return err },
		"an id without its letters":    func() error { _, err := domain.ReadTitle("movie", "0063350"); return err },
		"an id of six digits":          func() error { _, err := domain.ReadTitle("movie", "tt006335"); return err },
		"an id of eleven digits":       func() error { _, err := domain.ReadTitle("movie", "tt00633501234"); return err },
		"an id of a person":            func() error { _, err := domain.ReadTitle("movie", "nm0000102"); return err },
		"an id with more after it":     func() error { _, err := domain.ReadTitle("movie", "tt0063350/x"); return err },
	} {
		if err := bad(); !errors.Is(err, domain.ErrNotATitle) {
			t.Errorf("%s is taken", name)
		}
	}
}

// T11: what a plugin says is drawn as one line of text, with an end.

func TestALineOfSomebodyElsesTextIsDrawnAsText(t *testing.T) {
	for given, want := range map[string]string{
		"Stand-in 2160p":            "Stand-in 2160p",
		"  Stand-in  ":              "Stand-in",
		"<script>alert(1)</script>": "<script>alert(1)</script>",
		"Am\u00e9lie\u00a0(2001)":   "Am\u00e9lie (2001)",
	} {
		if got, ok := domain.ReadLine(given, 40); !ok || got != want {
			t.Errorf("%q: %q %v", given, got, ok)
		}
	}
	for given, want := range map[string]string{
		strings.Repeat("a", 10):                strings.Repeat("a", 10),
		strings.Repeat("a", 9) + "bcdefghijkl": strings.Repeat("a", 9) + "\u2026",
		strings.Repeat("\u00e9", 12):           strings.Repeat("\u00e9", 9) + "\u2026",
	} {
		if got, ok := domain.ReadLine(given, 10); !ok || got != want {
			t.Errorf("cut: %q: %q %v", given, got, ok)
		}
	}
	for _, bad := range []string{"", "   ", "one\ntwo", "one\rtwo", "one\u2028two", "one\u2029two", "one\u0085two", "a\ttab", "\x1b[31mred",
		"steered \u202edlrow", "joined\u200b", "\xff\xfe", "nul\x00"} {
		if got, ok := domain.ReadLine(bad, 10); ok {
			t.Errorf("%q is taken as %q", bad, got)
		}
	}
	if _, ok := domain.ReadLine(strings.Repeat("a", 16*10+1), 10); ok {
		t.Error("a line far longer than its most is read whole")
	}
	if _, ok := domain.ReadName(strings.Repeat("a", 11), 10); ok {
		t.Error("a name longer than its most is cut, not refused")
	}
}

func TestAPathIsOnThePluginItself(t *testing.T) {
	for _, good := range []string{"/", "/play/tt0063350/2160", "/play?file=1&part=2", "/a/b%2Fc"} {
		if _, ok := domain.ReadPath(good); !ok {
			t.Errorf("%q is refused", good)
		}
	}
	for _, bad := range []string{"", "play/1", "//elsewhere.example/play", "http://elsewhere.example/play", "/\\elsewhere.example",
		"/play/a b", "/play#here", "/play/\u00e9", "/play\n", strings.Repeat("/a", 600)} {
		if _, ok := domain.ReadPath(bad); ok {
			t.Errorf("%q is taken", bad)
		}
	}
}

func TestALanguageIsATag(t *testing.T) {
	for given, want := range map[string]string{"en": "en", "EN": "en", "pt-br": "pt-BR", "es-419": "es-419", "eng": "eng", "zh-TW": "zh-TW"} {
		if got, ok := domain.ReadLanguage(given); !ok || got != want {
			t.Errorf("%q: %q %v", given, got, ok)
		}
	}
	for _, bad := range []string{"", "e", "english", "en_US", "en-", "en-USA", "en-1", "1n", "zh-Hant-TW"} {
		if _, ok := domain.ReadLanguage(bad); ok {
			t.Errorf("%q is taken", bad)
		}
	}
}

func TestAVersionsNumbersHaveBounds(t *testing.T) {
	if !domain.ReadHeight(2160) || domain.ReadHeight(0) || domain.ReadHeight(10001) || domain.ReadHeight(-1) {
		t.Error("the height")
	}
	if !domain.ReadFileBytes(1) || domain.ReadFileBytes(0) || domain.ReadFileBytes(1<<50+1) {
		t.Error("the file's size")
	}
	if !domain.ReadHolders(0) || domain.ReadHolders(-1) || domain.ReadHolders(1_000_000_001) {
		t.Error("the holders")
	}
	for _, bad := range []float64{-1, math.NaN(), math.Inf(1), 24*60*60 + 1} {
		if domain.ReadSeconds(bad) {
			t.Errorf("%v seconds is taken", bad)
		}
	}
	if !domain.ReadSeconds(0) || !domain.ReadSeconds(1275.4) {
		t.Error("a moment in a file is refused")
	}
	if !domain.ReadYear(1922) || domain.ReadYear(1869) || domain.ReadYear(3000) {
		t.Error("the year")
	}
	for _, good := range []string{"new", "out-of-copyright", "2024"} {
		if _, ok := domain.ReadRowID(good); !ok {
			t.Errorf("the row %q is refused", good)
		}
	}
	for _, bad := range []string{"", "-new", "New", "a/b", "a b", strings.Repeat("a", 33)} {
		if _, ok := domain.ReadRowID(bad); ok {
			t.Errorf("the row %q is taken", bad)
		}
	}
}
