package web_test

import (
	"bufio"
	"context"
	"crypto/tls"
	json "encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
	"ecran.live/server/internal/web"
)

// A play, over real connections: T10's play half (a status, a type and the
// headers from short lists, no redirect sent on), T4 (a device taken back
// has its plays cut), T6 (a play's address carries no sign-in, and its route
// reads none), and what a pass-through meets: a head held, a plugin that
// ends short or stops, a device that stops reading or leaves.

// playing is a server with its owner, stand-ins turned on, a paired device,
// and a real listener.
type playing struct {
	*asking
	address string
	client  *http.Client
}

var playLimits = func() web.Limits {
	limits := web.DefaultLimits
	limits.Playing = 2 * time.Second
	return limits
}()

func withPlaying(t *testing.T, limits web.Limits, times plugins.PlayTimes, names ...string) *playing {
	t.Helper()
	named, stands := standins(t, names...)
	b := startPlaying(t, t.TempDir(), "", named, plugins.DefaultTimes, times, limits)
	a := ready(t, b, stands, names...)
	// Every request on a connection of its own, as the app makes them.
	return &playing{asking: a, address: "https://" + b.listens(limits), client: b.device()}
}

var (
	slowPlays  = plugins.PlayTimes{Head: time.Minute, Stall: time.Minute, Connect: time.Second}
	quickPlays = plugins.PlayTimes{Head: 500 * time.Millisecond, Stall: 500 * time.Millisecond, Connect: time.Second}
)

// references are the versions' references the device was handed, the
// 2160p's first.
func (p *playing) references(credential string) []string {
	p.t.Helper()
	var plays []string
	for _, version := range read[contract.Versions](p.t, p.versions(credential)).Versions {
		text, _ := version.Play.MarshalText()
		plays = append(plays, string(text))
	}
	return plays
}

// play asks for a version's bytes, with headers of its own.
func (p *playing) play(method, reference string, headers map[string]string) *http.Response {
	p.t.Helper()
	request, _ := http.NewRequest(method, p.address+"/v1/play/"+reference, nil)
	for name, value := range headers {
		request.Header.Set(name, value)
	}
	answer, err := p.client.Do(request)
	if err != nil {
		p.t.Fatal(err)
	}
	p.t.Cleanup(func() { answer.Body.Close() })
	return answer
}

func wordOf(t *testing.T, answer *http.Response) string {
	t.Helper()
	var failure contract.Failure
	if err := json.UnmarshalRead(answer.Body, &failure); err != nil {
		t.Fatal(err)
	}
	return failure.Error.Word
}

func madeUp(from, to int64) []byte {
	made := make([]byte, 0, to-from)
	for at := from; at < to; at++ {
		made = append(made, standin.MadeUp(at))
	}
	return made
}

func deviceID(credential string) string {
	id, _, _ := strings.Cut(credential, ".")
	return id
}

func TestAVersionPlaysFromItsAddress(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media")
	// What a plugin must not send on, beside honest bytes.
	p.stands["media"].Behave(standin.Lies, 0, "")
	reference := p.references(p.credential)[1]

	answer := p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=100-199"})
	body, err := io.ReadAll(answer.Body)
	if err != nil || answer.StatusCode != http.StatusPartialContent || !slices.Equal(body, madeUp(100, 200)) {
		t.Fatalf("%d, %d bytes, %v", answer.StatusCode, len(body), err)
	}
	for name, value := range map[string]string{
		"Content-Type": "video/x-matroska", "Content-Length": "100", "Content-Range": "bytes 100-199/1500000000",
		"Accept-Ranges": "bytes", "X-Content-Type-Options": "nosniff",
	} {
		if got := answer.Header.Get(name); got != value {
			t.Errorf("%s: %q", name, got)
		}
	}
	// The plugin's own headers go nowhere: no cookie, no redirect, no
	// policy of its own, nothing that names it.
	for _, name := range []string{"Set-Cookie", "Location", "Refresh", "Link", "Content-Disposition", "Access-Control-Allow-Origin",
		"Server", "Etag", "X-Stand-In"} {
		if got := answer.Header.Get(name); got != "" {
			t.Errorf("%s was sent on: %q", name, got)
		}
	}
	if got := answer.Header.Get("Content-Security-Policy"); !strings.HasPrefix(got, "default-src 'none'") {
		t.Errorf("the policy: %q", got)
	}

	answer = p.play(http.MethodHead, reference, map[string]string{"Range": "bytes=100-"})
	body, _ = io.ReadAll(answer.Body)
	if answer.StatusCode != http.StatusPartialContent || answer.Header.Get("Content-Length") != fmt.Sprint(1_500_000_000-100) || len(body) != 0 {
		t.Fatalf("HEAD: %d %v %d", answer.StatusCode, answer.Header, len(body))
	}
	if heard := p.stands["media"].Heard(); heard[len(heard)-1].Method != http.MethodHead {
		t.Fatal("HEAD was asked of the plugin as another method")
	}

	p.stands["media"].Behave(standin.Honest, 0, "")
	p.stands["media"].Sized(1000)
	answer = p.play(http.MethodGet, reference, nil)
	body, _ = io.ReadAll(answer.Body)
	if answer.StatusCode != http.StatusOK || answer.Header.Get("Content-Length") != "1000" || !slices.Equal(body, madeUp(0, 1000)) {
		t.Fatalf("the whole: %d %v", answer.StatusCode, answer.Header)
	}
	answer = p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=2000-"})
	if answer.StatusCode != http.StatusRequestedRangeNotSatisfiable || answer.Header.Get("Content-Range") != "bytes */1000" {
		t.Fatalf("past the end: %d %v", answer.StatusCode, answer.Header)
	}
}

// T6: a play's address carries the reference and no sign-in, and its route
// reads none: the owner's cookie and a device's credential open nothing
// there.
func TestAPlaysAddressReadsNoSignIn(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media")
	reference := p.references(p.credential)[1]
	signedIn := map[string]string{"Cookie": p.cookie.Name + "=" + p.cookie.Value, "Authorization": "Bearer " + p.credential}
	for name, given := range map[string]string{
		"a byte changed": reference[:10] + map[bool]string{true: "B", false: "A"}[reference[10] == 'A'] + reference[11:],
		"nothing":        "-",
		"not base64":     "a!b",
		"too long":       strings.Repeat("A", 4097),
	} {
		answer := p.play(http.MethodGet, given, signedIn)
		if answer.StatusCode != http.StatusForbidden || wordOf(t, answer) != contract.Refused || answer.Header.Get("Set-Cookie") != "" {
			t.Errorf("%s: %d", name, answer.StatusCode)
		}
	}
	if answer := p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=0-9"}); answer.StatusCode != http.StatusPartialContent {
		t.Fatalf("with no sign-in: %d", answer.StatusCode)
	}
}

// A reference is looked up at every play: its device still paired, its day
// not over, its plugin on; and a range is one range, or nothing is asked.
func TestAReferenceIsLookedUpAtEveryPlay(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media", "library")
	references := p.references(p.credential)
	asked := len(p.stands["media"].Heard())
	for _, bad := range []string{"bytes=0-1,5-6", "items=0-", "bytes=9-1"} {
		if answer := p.play(http.MethodGet, references[1], map[string]string{"Range": bad}); answer.StatusCode != http.StatusBadRequest || wordOf(t, answer) != contract.Refused {
			t.Errorf("%q: %d", bad, answer.StatusCode)
		}
	}
	if len(p.stands["media"].Heard()) != asked {
		t.Fatal("the plugin was asked for a range that is not one")
	}

	p.clock.Advance(domain.ReferenceLife)
	if answer := p.play(http.MethodGet, references[1], nil); answer.StatusCode != http.StatusGone || wordOf(t, answer) != contract.Ended {
		t.Fatalf("a day after: %d", answer.StatusCode)
	}
	references = p.references(p.credential)
	if answer := p.postAs("/plugins/take-out", url.Values{"name": {"media"}}, p.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking out: %d", answer.Code)
	}
	if answer := p.play(http.MethodGet, references[1], nil); answer.StatusCode != http.StatusGone || wordOf(t, answer) != contract.Ended {
		t.Fatalf("its plugin taken out: %d", answer.StatusCode)
	}
	// The other plugin's versions play on.
	library := references[3]
	if answer := p.play(http.MethodGet, library, map[string]string{"Range": "bytes=0-0"}); answer.StatusCode != http.StatusPartialContent {
		t.Fatalf("another plugin's: %d", answer.StatusCode)
	}
	if answer := p.postAs("/devices/take-back", url.Values{"id": {deviceID(p.credential)}}, p.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking back: %d", answer.Code)
	}
	if answer := p.play(http.MethodGet, library, nil); answer.StatusCode != http.StatusForbidden || wordOf(t, answer) != contract.Refused {
		t.Fatalf("its device taken back: %d", answer.StatusCode)
	}
}

// A plugin's failure is a word of the contract's, never its own text, and a
// word to ask again after says when.
func TestAPlaysFailureIsAWord(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media")
	reference := p.references(p.credential)[1]
	for behaviour, want := range map[standin.Behaviour]struct {
		status int
		word   string
		retry  bool
	}{
		standin.NotYet:    {http.StatusServiceUnavailable, contract.NotYet, true},
		standin.Gone:      {http.StatusGone, contract.Ended, false},
		standin.Refuses:   {http.StatusForbidden, contract.Refused, false},
		standin.Fails:     {http.StatusServiceUnavailable, contract.Unavailable, true},
		standin.WrongKind: {http.StatusServiceUnavailable, contract.Unavailable, true},
		standin.Redirects: {http.StatusServiceUnavailable, contract.Unavailable, true},
		standin.Endless:   {http.StatusServiceUnavailable, contract.Unavailable, true},
		standin.Holds:     {http.StatusServiceUnavailable, contract.Unavailable, true},
	} {
		p.stands["media"].Behave(behaviour, 0, "http://198.51.100.7/elsewhere")
		answer := p.play(http.MethodGet, reference, nil)
		retry := answer.Header.Get("Retry-After")
		if answer.StatusCode != want.status || wordOf(t, answer) != want.word || (retry == "5") != want.retry ||
			answer.Header.Get("Location") != "" || answer.Header.Get("Content-Type") != "application/json" {
			t.Errorf("%s: %d %q %v", behaviour, answer.StatusCode, retry, answer.Header)
		}
	}
	if !strings.Contains(p.logText(), "the plugin media") {
		t.Fatal("the log does not say which plugin failed")
	}
}

// Two versions play at once a device. A version's own connections are let
// in; a third version is told busy until one has nothing flowing.
func TestADevicePlaysTwoAtOnce(t *testing.T) {
	p := withPlaying(t, playLimits, slowPlays, "media")
	p.stands["media"].Behave(standin.Stalls, 0, "")
	first := p.references(p.credential)
	second := p.references(p.credential)
	one := p.play(http.MethodGet, first[0], nil)
	p.play(http.MethodGet, first[1], nil)
	again := p.play(http.MethodGet, first[0], map[string]string{"Range": "bytes=0-"})
	if again.StatusCode != http.StatusOK {
		t.Fatalf("a version's second connection: %d", again.StatusCode)
	}
	answer := p.play(http.MethodGet, second[0], nil)
	if answer.StatusCode != http.StatusTooManyRequests || wordOf(t, answer) != contract.Busy || answer.Header.Get("Retry-After") != "5" {
		t.Fatalf("a third: %d %v", answer.StatusCode, answer.Header)
	}
	plays := 0
	for _, heard := range p.stands["media"].Heard() {
		if strings.HasPrefix(heard.Path, "/play/") {
			plays++
		}
	}
	if plays != 3 {
		t.Fatalf("the plugin was asked for %d plays", plays)
	}
	// Another device is counted apart.
	other := p.paired(p.cookie, otherCode, "The laptop").Credential
	if answer := p.play(http.MethodGet, p.references(other)[0], nil); answer.StatusCode != http.StatusOK {
		t.Fatalf("another device's: %d", answer.StatusCode)
	}

	// The first version's connections end; a moment after, it gives its
	// place.
	one.Body.Close()
	again.Body.Close()
	waitUntil(t, "the first's connections to end", func() bool { return p.stands["media"].Playing() == 2 })
	waitUntil(t, "the third to get in", func() bool {
		p.clock.Advance(domain.PlayHold)
		answer := p.play(http.MethodGet, second[0], nil)
		answer.Body.Close()
		return answer.StatusCode == http.StatusOK
	})
}

// A play that flows has no end: it goes on past the server's own limit for
// an answer.
func TestAPlayFlowsPastTheServersLimits(t *testing.T) {
	limits := playLimits
	limits.Write = 700 * time.Millisecond
	limits.PlayHead = 700 * time.Millisecond
	p := withPlaying(t, limits, quickPlays, "media")
	answer := p.play(http.MethodGet, p.references(p.credential)[1], nil)
	buffer := make([]byte, 64<<10)
	began := time.Now()
	var got int64
	for time.Since(began) < 2*time.Second {
		n, err := io.ReadFull(answer.Body, buffer)
		if err != nil {
			t.Fatalf("after %s and %d bytes: %v", time.Since(began), got, err)
		}
		got += int64(n)
		time.Sleep(20 * time.Millisecond)
	}
}

// A play's head may be held by its plugin past the server's own limit for an
// answer: Go would otherwise end the connection under it.
func TestAPlaysHeadOutlivesTheServersLimits(t *testing.T) {
	limits := playLimits
	limits.Write = 700 * time.Millisecond
	p := withPlaying(t, limits, plugins.PlayTimes{Head: 5 * time.Second, Stall: 5 * time.Second, Connect: time.Second}, "media")
	p.stands["media"].Behave(standin.Slow, 1500*time.Millisecond, "")
	reference := p.references(p.credential)[1]
	answer := p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=0-99"})
	body, err := io.ReadAll(answer.Body)
	if err != nil || answer.StatusCode != http.StatusPartialContent || !slices.Equal(body, madeUp(0, 100)) {
		t.Fatalf("%d, %d bytes, %v", answer.StatusCode, len(body), err)
	}
	// An answer with no bytes after it is written when the head has come:
	// past the server's own limit too.
	request, _ := http.NewRequest(http.MethodHead, p.address+"/v1/play/"+reference, nil)
	head, err := p.client.Do(request)
	if err != nil || head.StatusCode != http.StatusOK || head.Header.Get("Content-Length") != "1500000000" {
		t.Fatalf("HEAD: %v %v", head, err)
	}
	head.Body.Close()
}

// A device that stops taking its bytes is let go after the time given, and
// the plugin's side with it.
func TestADeviceThatStopsReadingIsLetGo(t *testing.T) {
	limits := playLimits
	limits.Playing = 500 * time.Millisecond
	limits.PlayHead = 500 * time.Millisecond
	p := withPlaying(t, limits, slowPlays, "media")
	reference := p.references(p.credential)[1]
	at := strings.TrimPrefix(p.address, "https://")
	conn, err := tls.Dial("tcp", at, p.holding())
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	fmt.Fprintf(conn, "GET /v1/play/%s HTTP/1.1\r\nHost: %s\r\n\r\n", reference, at)
	if line, _ := bufio.NewReader(conn).ReadString('\n'); !strings.Contains(line, "200") {
		t.Fatalf("%q", line)
	}
	waitUntil(t, "the plugin's side to end", func() bool { return p.stands["media"].Playing() == 0 })
}

// A device that leaves ends the plugin's side at once.
func TestADeviceThatLeavesEndsThePluginsSide(t *testing.T) {
	p := withPlaying(t, playLimits, slowPlays, "media")
	p.stands["media"].Behave(standin.Stalls, 0, "")
	answer := p.play(http.MethodGet, p.references(p.credential)[1], nil)
	io.ReadFull(answer.Body, make([]byte, 1<<20))
	if p.stands["media"].Playing() != 1 {
		t.Fatal("the play is not open at the plugin")
	}
	answer.Body.Close()
	waitUntil(t, "the plugin's side to end", func() bool { return p.stands["media"].Playing() == 0 })
}

// Once bytes have begun, a plugin that ends short or stops has the device's
// connection cut, short of the length it was told: never an end that looks
// whole.
func TestAPlayEndedShortIsCut(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media")
	reference := p.references(p.credential)[1]
	for _, behaviour := range []standin.Behaviour{standin.EndsShort, standin.Stalls} {
		p.stands["media"].Behave(behaviour, 0, "")
		answer := p.play(http.MethodGet, reference, nil)
		got, err := io.ReadAll(answer.Body)
		if !errors.Is(err, io.ErrUnexpectedEOF) || len(got) != 1<<20 || answer.ContentLength != 1_500_000_000 {
			t.Errorf("%s: %d bytes of %d, %v", behaviour, len(got), answer.ContentLength, err)
		}
	}
	if !strings.Contains(p.logText(), "the plugin media") {
		t.Fatal("the log does not say the plugin failed")
	}
}

// T4: a device taken back has its plays cut at once, and a plugin taken out
// its own.
func TestATakingBackCutsItsPlays(t *testing.T) {
	for _, taking := range []struct{ path, field string }{{"/devices/take-back", "id"}, {"/plugins/take-out", "name"}} {
		p := withPlaying(t, playLimits, slowPlays, "media")
		p.stands["media"].Behave(standin.Stalls, 0, "")
		answer := p.play(http.MethodGet, p.references(p.credential)[1], nil)
		io.ReadFull(answer.Body, make([]byte, 1<<20))
		value := map[string]string{"id": deviceID(p.credential), "name": "media"}[taking.field]
		taken := time.Now()
		if form := p.postAs(taking.path, url.Values{taking.field: {value}}, p.cookie); form.Code != http.StatusSeeOther {
			t.Fatalf("%s: %d", taking.path, form.Code)
		}
		if _, err := io.ReadAll(answer.Body); !errors.Is(err, io.ErrUnexpectedEOF) || time.Since(taken) > time.Second {
			t.Errorf("%s: the play went on for %s: %v", taking.path, time.Since(taken), err)
		}
		waitUntil(t, "the plugin's side to end", func() bool { return p.stands["media"].Playing() == 0 })
	}
}

// A reference whose day ends while it plays lets the flowing range run on;
// its next range is ended.
func TestADaysEndLetsAFlowingRangeRunOn(t *testing.T) {
	p := withPlaying(t, playLimits, slowPlays, "media")
	reference := p.references(p.credential)[1]
	answer := p.play(http.MethodGet, reference, nil)
	buffer := make([]byte, 1<<20)
	io.ReadFull(answer.Body, buffer)
	p.clock.Advance(domain.ReferenceLife)
	if _, err := io.ReadFull(answer.Body, buffer); err != nil {
		t.Fatalf("the flowing range: %v", err)
	}
	if next := p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=0-"}); next.StatusCode != http.StatusGone {
		t.Fatalf("the next range: %d", next.StatusCode)
	}
}

// A play is told what a question is of the device, from the connection; and
// nothing of a play is kept, or written into the log.
func TestAPlayLeavesNothingBehind(t *testing.T) {
	p := withPlaying(t, playLimits, quickPlays, "media")
	reference := p.references(p.credential)[1]
	before := p.recordsFile()
	p.play(http.MethodGet, reference, map[string]string{"Range": "bytes=0-9"})
	p.play(http.MethodGet, reference[:20], nil)
	p.stands["media"].Behave(standin.Fails, 0, "")
	p.play(http.MethodGet, reference, nil)
	if p.recordsFile() != before {
		t.Fatal("a play changed the records")
	}
	heard := p.stands["media"].Heard()
	played := heard[len(heard)-2]
	if played.Header.Get("Ecran-Device-Address") != "127.0.0.1" || played.Header.Get("Ecran-Device-Player") != "tvos" ||
		len(played.Header.Get("Ecran-Device-Mark")) != 22 || played.Header.Get("X-Forwarded-For") != "" {
		t.Fatalf("the plugin was told %v", played.Header)
	}
	for _, private := range []string{reference, reference[:20], played.Path, "tt0063350"} {
		if strings.Contains(p.logText(), private) {
			t.Fatalf("the log holds %q", private)
		}
	}
}

func waitUntil(t *testing.T, what string, done func() bool) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	for !done() {
		select {
		case <-ctx.Done():
			t.Fatalf("waited for %s", what)
		case <-time.After(10 * time.Millisecond):
		}
	}
}
