package plugins_test

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"slices"
	"strconv"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
)

// T10's play half, against the stand-in over real connections: a version's
// bytes are asked of the plugin it is of, and what it answers is sent on
// only as the server's short list, or not at all.

var quick = plugins.PlayTimes{Head: 500 * time.Millisecond, Stall: 500 * time.Millisecond, Connect: time.Second}

const aVersion = "/play/tt0063350/1080"

func madeUp(from, to int64) []byte {
	made := make([]byte, 0, to-from)
	for at := from; at < to; at++ {
		made = append(made, standin.MadeUp(at))
	}
	return made
}

func TestAnHonestPlayIsPassedOn(t *testing.T) {
	stand := standin.New(key)
	plugin := serve(t, stand)
	player := plugins.NewPlayer(quick, "0.0.0")
	ctx := context.Background()

	answer, err := player.Play(ctx, plugin, asker, http.MethodGet, aVersion, "bytes=1000-1999")
	if err != nil || answer.Status != http.StatusPartialContent || answer.Length != 1000 ||
		answer.Range != "bytes 1000-1999/1500000000" || answer.Type != "video/x-matroska" {
		t.Fatalf("%+v %v", answer, err)
	}
	got, err := io.ReadAll(answer.Body)
	answer.Body.Close()
	if err != nil || !slices.Equal(got, madeUp(1000, 2000)) {
		t.Fatalf("the bytes: %d %v", len(got), err)
	}

	answer, err = player.Play(ctx, plugin, asker, http.MethodHead, aVersion, "bytes=1000-")
	if err != nil || answer.Status != http.StatusPartialContent || answer.Length != 1_500_000_000-1000 || answer.Body != nil {
		t.Fatalf("HEAD: %+v %v", answer, err)
	}

	stand.Sized(4096)
	answer, err = player.Play(ctx, plugin, asker, http.MethodGet, aVersion, "")
	if err != nil || answer.Status != http.StatusOK || answer.Length != 4096 || answer.Range != "" {
		t.Fatalf("the whole: %+v %v", answer, err)
	}
	got, _ = io.ReadAll(answer.Body)
	answer.Body.Close()
	if !slices.Equal(got, madeUp(0, 4096)) {
		t.Fatal("the whole's bytes")
	}
	answer, err = player.Play(ctx, plugin, asker, http.MethodGet, aVersion, "bytes=5000-")
	if err != nil || answer.Status != http.StatusRequestedRangeNotSatisfiable || answer.Range != "bytes */4096" || answer.Body != nil {
		t.Fatalf("past the end: %+v %v", answer, err)
	}
	if heard := stand.Heard(); heard[len(heard)-1].Method != http.MethodGet || heard[len(heard)-2].Method != http.MethodGet ||
		heard[1].Method != http.MethodHead {
		t.Fatal("the plugin was not asked as the device asked")
	}
}

// A plugin is told of a play what every question tells it, and the range:
// never anything of the device's own, and no header the server did not
// choose.
func TestAPluginIsToldTheLeastOfAPlay(t *testing.T) {
	stand := standin.New(key)
	plugin := serve(t, stand)
	answer, err := plugins.NewPlayer(quick, "0.0.0").Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "bytes=0-9")
	if err != nil {
		t.Fatal(err)
	}
	answer.Body.Close()
	heard := stand.Heard()[0]
	want := map[string]string{
		"Authorization": "Bearer " + key, "User-Agent": "Ecran-server/0.0.0", "Accept-Encoding": "identity", "Range": "bytes=0-9",
		"Ecran-Device-Mark": asker.Mark, "Ecran-Device-Address": asker.Address, "Ecran-Device-Player": asker.Player,
	}
	for name, value := range want {
		if heard.Header.Get(name) != value {
			t.Errorf("%s: %q", name, heard.Header.Get(name))
		}
	}
	for name := range heard.Header {
		if _, chosen := want[name]; !chosen {
			t.Errorf("the plugin was told %s", name)
		}
	}
	if heard.Path != aVersion {
		t.Fatalf("asked at %s", heard.Path)
	}
}

// What a play may not be is no answer: a redirect (not followed), another
// status, a type that is not a film's, no length, a length that is not its
// range's, bytes compressed out of their count.
func TestWhatAPlayMayNotBeIsNoAnswer(t *testing.T) {
	var elsewhere sync.Mutex
	var reached int
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		elsewhere.Lock()
		reached++
		elsewhere.Unlock()
	}))
	defer other.Close()
	player := plugins.NewPlayer(quick, "0.0.0")
	for _, behaviour := range []standin.Behaviour{standin.Redirects, standin.Fails, standin.WrongKind, standin.Endless} {
		stand := standin.New(key)
		stand.Behave(behaviour, 0, other.URL+"/elsewhere")
		if answer, err := player.Play(context.Background(), serve(t, stand), asker, http.MethodGet, aVersion, "bytes=0-"); !errors.Is(err, domain.ErrPluginWrong) {
			t.Errorf("%s: %+v %v", behaviour, answer, err)
		}
	}
	elsewhere.Lock()
	if reached != 0 {
		t.Errorf("a redirect was followed")
	}
	elsewhere.Unlock()

	for name, answer := range map[string]func(http.ResponseWriter){
		"compressed": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Encoding", "gzip")
			w.Header().Set("Content-Length", "10")
			w.Write(make([]byte, 10))
		},
		"a range whose length is not its span": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Range", "bytes 0-99/1000")
			w.Header().Set("Content-Length", "10")
			w.WriteHeader(http.StatusPartialContent)
			w.Write(make([]byte, 10))
		},
		"a range with no size": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Range", "bytes 0-9/*")
			w.Header().Set("Content-Length", "10")
			w.WriteHeader(http.StatusPartialContent)
			w.Write(make([]byte, 10))
		},
		"a range with none named": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Length", "10")
			w.WriteHeader(http.StatusPartialContent)
			w.Write(make([]byte, 10))
		},
		"a range of one byte with none named": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Length", "1")
			w.WriteHeader(http.StatusPartialContent)
			w.Write(make([]byte, 1))
		},
		"past the end with no size": func(w http.ResponseWriter) {
			w.WriteHeader(http.StatusRequestedRangeNotSatisfiable)
		},
		"a playlist": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "application/vnd.apple.mpegurl")
			w.Header().Set("Content-Length", "7")
			w.Write([]byte("#EXTM3U"))
		},
		"a status of its own": func(w http.ResponseWriter) {
			w.Header().Set("Location", other.URL)
			w.WriteHeader(http.StatusFound)
		},
		"a status of its own, dressed as a film": func(w http.ResponseWriter) {
			w.Header().Set("Content-Type", "video/mp4")
			w.Header().Set("Content-Length", "10")
			w.WriteHeader(http.StatusTeapot)
			w.Write(make([]byte, 10))
		},
		"nothing": func(w http.ResponseWriter) {
			w.WriteHeader(http.StatusNoContent)
		},
	} {
		plugin := serve(t, http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { answer(w) }))
		if got, err := player.Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "bytes=0-"); !errors.Is(err, domain.ErrPluginWrong) {
			t.Errorf("%s: %+v %v", name, got, err)
		}
	}
}

// A plugin says what went wrong with a play in four statuses, each the
// device's word.
func TestAPluginsWordsForAPlay(t *testing.T) {
	player := plugins.NewPlayer(quick, "0.0.0")
	for behaviour, want := range map[standin.Behaviour]error{
		standin.NotYet: domain.ErrNotYet, standin.Gone: domain.ErrVersionGone, standin.Refuses: domain.ErrPlayRefused,
	} {
		stand := standin.New(key)
		stand.Behave(behaviour, 0, "")
		if _, err := player.Play(context.Background(), serve(t, stand), asker, http.MethodGet, aVersion, ""); !errors.Is(err, want) {
			t.Errorf("%s: %v", behaviour, err)
		}
	}
	if _, err := player.Play(context.Background(), serve(t, standin.New(key)), asker, http.MethodGet, "/play/no-such-version", ""); !errors.Is(err, domain.ErrVersionGone) {
		t.Errorf("404: %v", err)
	}
}

// A play's head is waited for its time, and no longer; a head that comes
// within it is taken.
func TestAPlaysHeadIsWaitedForItsTime(t *testing.T) {
	player := plugins.NewPlayer(quick, "0.0.0")
	stand := standin.New(key)
	stand.Behave(standin.Holds, 0, "")
	plugin := serve(t, stand)
	began := time.Now()
	if _, err := player.Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "bytes=0-9"); !errors.Is(err, domain.ErrPluginSlow) {
		t.Fatalf("a head held: %v", err)
	}
	if took := time.Since(began); took < quick.Head || took > quick.Head+time.Second {
		t.Fatalf("a head held was waited for %s", took)
	}
	waitFor(t, "the plugin's side to end", func() bool { return stand.Playing() == 0 })

	stand.Behave(standin.Slow, quick.Head/2, "")
	answer, err := player.Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "bytes=0-9")
	if err != nil {
		t.Fatalf("a head within its time: %v", err)
	}
	answer.Body.Close()
}

// Once bytes have begun, a plugin that ends short of its length, or stops,
// is a failure the device's side is cut for; and the plugin's side ends.
func TestAPlayThatEndsShortOrStopsFails(t *testing.T) {
	player := plugins.NewPlayer(quick, "0.0.0")
	for behaviour, want := range map[standin.Behaviour]error{standin.EndsShort: domain.ErrPluginWrong, standin.Stalls: domain.ErrPluginSlow} {
		stand := standin.New(key)
		stand.Behave(behaviour, 0, "")
		answer, err := player.Play(context.Background(), serve(t, stand), asker, http.MethodGet, aVersion, "")
		if err != nil || answer.Length != 1_500_000_000 {
			t.Fatalf("%s: %+v %v", behaviour, answer, err)
		}
		got, err := io.ReadAll(answer.Body)
		answer.Body.Close()
		if !errors.Is(err, want) || len(got) != 1<<20 {
			t.Errorf("%s: %d bytes, %v", behaviour, len(got), err)
		}
		waitFor(t, "the plugin's side to end", func() bool { return stand.Playing() == 0 })
	}

	// A head, and then not one byte.
	plugin := serve(t, http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "video/mp4")
		w.Header().Set("Content-Length", "10")
		w.WriteHeader(http.StatusOK)
		http.NewResponseController(w).Flush()
		<-r.Context().Done()
	}))
	answer, err := player.Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "")
	if err != nil {
		t.Fatal(err)
	}
	began := time.Now()
	_, err = io.ReadAll(answer.Body)
	answer.Body.Close()
	if !errors.Is(err, domain.ErrPluginSlow) || time.Since(began) > quick.Stall+time.Second {
		t.Fatalf("no byte after the head: %v after %s", err, time.Since(began))
	}
}

// A device that leaves ends the plugin's side, with the reason it left for.
func TestTheDeviceLeavingEndsThePluginsSide(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Stalls, 0, "")
	player := plugins.NewPlayer(plugins.PlayTimes{Head: time.Minute, Stall: time.Minute, Connect: time.Second}, "0.0.0")
	ctx, leave := context.WithCancelCause(context.Background())
	answer, err := player.Play(ctx, serve(t, stand), asker, http.MethodGet, aVersion, "")
	if err != nil {
		t.Fatal(err)
	}
	defer answer.Body.Close()
	buffer := make([]byte, 1<<20)
	io.ReadFull(answer.Body, buffer)
	gone := errors.New("the device left")
	leave(gone)
	if _, err := answer.Body.Read(buffer); !errors.Is(err, gone) {
		t.Fatalf("%v", err)
	}
	waitFor(t, "the plugin's side to end", func() bool { return stand.Playing() == 0 })
}

// A play is reached on this machine or the home's network alone, as a
// question is.
func TestAPlayElsewhereIsNeverDialled(t *testing.T) {
	player := plugins.NewPlayer(quick, "0.0.0")
	for _, address := range []string{"http://198.51.100.7:80", "http://169.254.169.254:80", "http://[2001:db8::1]:80", "http://100.64.0.1:80"} {
		_, err := player.Play(context.Background(), domain.NamedPlugin{Name: "elsewhere", Address: address, Key: key}, asker, http.MethodGet, aVersion, "")
		if !errors.Is(err, domain.ErrNotOnThisMachine) {
			t.Errorf("%s: %v", address, err)
		}
	}
}

// Plays are not among a plugin's questions: with as many plays open as its
// questions at once, and more, a plugin is still asked what there is to
// play.
func TestPlaysAreNotAmongAPluginsQuestions(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Stalls, 0, "")
	plugin := serve(t, stand)
	player := plugins.NewPlayer(plugins.PlayTimes{Head: time.Minute, Stall: time.Minute, Connect: time.Second}, "0.0.0")
	for i := range domain.PluginQuestionsAtOnce + 4 {
		answer, err := player.Play(context.Background(), plugin, asker, http.MethodGet, aVersion, "bytes="+strconv.Itoa(i)+"-")
		if err != nil {
			t.Fatalf("play %d: %v", i, err)
		}
		defer answer.Body.Close()
	}
	stand.Behave(standin.Honest, 0, "")
	if _, err := plugins.New(short, "0.0.0").Versions(context.Background(), plugin, asker, film); err != nil {
		t.Fatalf("versions, with plays open: %v", err)
	}
}

func waitFor(t *testing.T, what string, done func() bool) {
	t.Helper()
	for range 200 {
		if done() {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
	t.Fatalf("waited for %s", what)
}
