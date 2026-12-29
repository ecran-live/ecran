package plugins_test

import (
	"context"
	json "encoding/json/v2"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
)

const key = "a key the server and the stand-in share, long enough"

var (
	asker = domain.Asker{Mark: "Ptm-2_m4e5EfS2CmQThvRg", Address: "192.0.2.20", Player: "tvos", MayDownload: true}
	film  = domain.Asked{Title: domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}}
	short = plugins.Times{Versions: 700 * time.Millisecond, Rows: 700 * time.Millisecond, Skip: 700 * time.Millisecond,
		Started: 700 * time.Millisecond, About: 700 * time.Millisecond, Connect: time.Second}
)

// serve is a plugin listening on the loopback, as the operator named it.
func serve(t *testing.T, handler http.Handler) domain.NamedPlugin {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)
	return domain.NamedPlugin{Name: "standin", Address: server.URL, Key: key}
}

func episode(season, number int) domain.Asked {
	return domain.Asked{Title: domain.Title{Kind: domain.Series, IMDb: "tt0108778"}, Season: season, Episode: number}
}

func TestAnHonestPluginIsCopiedWhole(t *testing.T) {
	stand := standin.New(key)
	plugin := serve(t, stand)
	caller := plugins.New(plugins.DefaultTimes, "0.0.0")
	ctx := context.Background()

	about, err := caller.About(ctx, plugin)
	if err != nil || about.Name != "The stand-in" || about.Version != "1" || len(about.Kinds) != 4 {
		t.Fatalf("about: %+v %v", about, err)
	}
	offers, err := caller.Versions(ctx, plugin, asker, episode(10, 1))
	if err != nil || len(offers) != 2 {
		t.Fatalf("versions: %+v %v", offers, err)
	}
	first := offers[0]
	if first.Path != "/play/tt0108778/s10e1/2160" || first.Label != "Stand-in 2160p" || first.Source != "Stand-in" ||
		first.FileName != "standin-2160p.mkv" || first.FileBytes != 4_000_000_000 || first.Height != 2160 || first.HDR != "hdr10" ||
		!slices.Equal(first.Audio, []string{"en"}) || first.Dubbed || first.Holders == nil || *first.Holders != 3 {
		t.Fatalf("the first version: %+v", first)
	}
	if second := offers[1]; second.HDR != "" || second.Holders == nil || *second.Holders != 0 || !slices.Equal(second.Audio, []string{"en", "fr"}) {
		t.Fatalf("the second version: %+v", second)
	}
	skip, err := caller.Skip(ctx, plugin, asker, episode(10, 1), first.Path)
	if err != nil || len(skip.Parts) != 2 || skip.Parts[0].Kind != domain.Intro || *skip.Parts[0].End != 40 || *skip.Parts[0].Agreed != 2 ||
		skip.Parts[1].Kind != domain.Credits || skip.Parts[1].End != nil || skip.Parts[1].Over != "black" || !slices.Equal(skip.Pending, []domain.PartKind{domain.Recap}) {
		t.Fatalf("skip: %+v %v", skip, err)
	}
	if err := caller.Started(ctx, plugin, asker, episode(10, 1), first.Path); err != nil {
		t.Fatalf("started: %v", err)
	}
	rows, err := caller.Rows(ctx, plugin, asker)
	if err != nil || len(rows) != 1 || rows[0].ID != "out-of-copyright" || len(rows[0].Titles) != 4 ||
		rows[0].Titles[0].IMDb != "tt0013442" || rows[0].Titles[0].Name != "Nosferatu" || rows[0].Titles[0].Year != 1922 || !*rows[0].Titles[0].Here {
		t.Fatalf("rows: %+v %v", rows, err)
	}
}

// T8: a plugin is told the question, the device's mark, its address and its
// player, and whether it may start a download. Nothing else: no cookie, no
// credential of a device's, no word of the owner's.
func TestAPluginIsToldTheLeast(t *testing.T) {
	stand := standin.New(key)
	plugin := serve(t, stand)
	caller := plugins.New(plugins.DefaultTimes, "0.0.0")
	ctx := context.Background()
	offers, _ := caller.Versions(ctx, plugin, asker, film)
	caller.Skip(ctx, plugin, asker, film, offers[0].Path)
	caller.Started(ctx, plugin, asker, film, offers[0].Path)
	caller.Rows(ctx, plugin, asker)
	caller.About(ctx, plugin)

	want := map[string][]string{
		"POST /v1/versions": {"device", "mayDownload", "title"},
		"POST /v1/skip":     {"device", "path", "title"},
		"POST /v1/started":  {"device", "path", "title"},
		"POST /v1/rows":     {"device"},
		"GET /v1/plugin":    nil,
	}
	heard := stand.Heard()
	if len(heard) != len(want) {
		t.Fatalf("%d requests", len(heard))
	}
	for _, request := range heard {
		members, known := want[request.Method+" "+request.Path]
		if !known {
			t.Fatalf("asked %s %s", request.Method, request.Path)
		}
		var headers []string
		for name := range request.Header {
			headers = append(headers, name)
		}
		slices.Sort(headers)
		allowed := []string{"Accept", "Authorization", "Content-Length", "Content-Type", "User-Agent"}
		if request.Method == http.MethodGet {
			allowed = []string{"Accept", "Authorization", "User-Agent"}
		}
		if !slices.Equal(headers, allowed) {
			t.Errorf("%s: the headers %v", request.Path, headers)
		}
		if request.Header.Get("Authorization") != "Bearer "+key || request.Header.Get("User-Agent") != "Ecran-server/0.0.0" {
			t.Errorf("%s: %v", request.Path, request.Header)
		}
		if members == nil {
			if len(request.Body) != 0 {
				t.Errorf("%s: a body %s", request.Path, request.Body)
			}
			continue
		}
		var body map[string]any
		if err := json.Unmarshal(request.Body, &body); err != nil {
			t.Fatal(err)
		}
		var got []string
		for name := range body {
			got = append(got, name)
		}
		slices.Sort(got)
		if !slices.Equal(got, members) {
			t.Errorf("%s: told %v", request.Path, got)
		}
		device := body["device"].(map[string]any)
		if len(device) != 3 || device["mark"] != asker.Mark || device["address"] != asker.Address || device["player"] != asker.Player {
			t.Errorf("%s: the device %v", request.Path, device)
		}
	}
}

// T9: the key goes to the plugin and to nothing else. A redirect is no
// answer, and nothing is sent where it points.
func TestTheKeyGoesToThePluginAlone(t *testing.T) {
	var elsewhere sync.Mutex
	var reached []string
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		elsewhere.Lock()
		reached = append(reached, r.Header.Get("Authorization"))
		elsewhere.Unlock()
	}))
	defer other.Close()
	stand := standin.New(key)
	stand.Behave(standin.Redirects, 0, other.URL+"/elsewhere")
	plugin := serve(t, stand)
	caller := plugins.New(short, "0.0.0")
	if _, err := caller.Versions(context.Background(), plugin, asker, film); !errors.Is(err, domain.ErrPluginWrong) {
		t.Fatalf("a redirect: %v", err)
	}
	if _, err := caller.About(context.Background(), plugin); !errors.Is(err, domain.ErrPluginWrong) {
		t.Fatalf("a redirect: %v", err)
	}
	elsewhere.Lock()
	defer elsewhere.Unlock()
	if len(reached) != 0 {
		t.Fatalf("the redirect was followed, with %q", reached)
	}
}

// T11: an answer is read within its time.
func TestAnAnswerThatHoldsIsEnded(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Holds, 0, "")
	plugin := serve(t, stand)
	caller := plugins.New(short, "0.0.0")
	began := time.Now()
	for kind, ask := range map[string]func() error{
		"versions": func() error { _, err := caller.Versions(context.Background(), plugin, asker, film); return err },
		"skip":     func() error { _, err := caller.Skip(context.Background(), plugin, asker, film, "/play/1"); return err },
		"started":  func() error { return caller.Started(context.Background(), plugin, asker, film, "/play/1") },
		"rows":     func() error { _, err := caller.Rows(context.Background(), plugin, asker); return err },
		"about":    func() error { _, err := caller.About(context.Background(), plugin); return err },
	} {
		if err := ask(); !errors.Is(err, domain.ErrPluginSlow) {
			t.Errorf("%s: %v", kind, err)
		}
	}
	if took := time.Since(began); took > 5*time.Second {
		t.Fatalf("five held answers took %v", took)
	}
	stand.Behave(standin.Slow, 100*time.Millisecond, "")
	if _, err := caller.Versions(context.Background(), plugin, asker, film); err != nil {
		t.Fatalf("an answer within its time: %v", err)
	}
}

// T11: an answer that never ends is cut at its size, not read on.
func TestAnAnswerWithoutEndIsCut(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Endless, 0, "")
	plugin := serve(t, stand)
	caller := plugins.New(plugins.Times{Versions: 5 * time.Second, Connect: time.Second}, "0.0.0")
	began := time.Now()
	if _, err := caller.Versions(context.Background(), plugin, asker, film); !errors.Is(err, domain.ErrPluginWrong) {
		t.Fatalf("%v", err)
	}
	if took := time.Since(began); took > 10*time.Second {
		t.Fatalf("it was read for %v", took)
	}
}

// T11: an answer larger than its most is refused, though what was read of it
// would have been one.
func TestAnAnswerLargerThanItsMostIsRefused(t *testing.T) {
	plugin := serve(t, http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"versions":[]}` + strings.Repeat(" ", domain.PluginAnswerMaxBytes)))
	}))
	caller := plugins.New(plugins.DefaultTimes, "0.0.0")
	if _, err := caller.Versions(context.Background(), plugin, asker, film); !errors.Is(err, domain.ErrPluginWrong) {
		t.Fatalf("%v", err)
	}
}

// T11: an answer that is not one of its kind is no answer: cut short, of
// other members, with a status that is not 200, or saying it is not JSON.
func TestAnAnswerNotOfItsKindIsNone(t *testing.T) {
	stand := standin.New(key)
	plugin := serve(t, stand)
	caller := plugins.New(short, "0.0.0")
	ctx := context.Background()
	for _, behaviour := range []standin.Behaviour{standin.EndsShort, standin.WrongKind, standin.Fails, standin.NotJSON} {
		stand.Behave(behaviour, 0, "")
		for kind, ask := range map[string]func() error{
			"versions": func() error { _, err := caller.Versions(ctx, plugin, asker, film); return err },
			"skip":     func() error { _, err := caller.Skip(ctx, plugin, asker, film, "/play/1"); return err },
			"rows":     func() error { _, err := caller.Rows(ctx, plugin, asker); return err },
			"about":    func() error { _, err := caller.About(ctx, plugin); return err },
		} {
			if err := ask(); !errors.Is(err, domain.ErrPluginWrong) {
				t.Errorf("%s, %s: %v", behaviour, kind, err)
			}
		}
	}
	stand.Behave(standin.Fails, 0, "")
	if err := caller.Started(ctx, plugin, asker, film, "/play/1"); !errors.Is(err, domain.ErrPluginWrong) {
		t.Errorf("a play began, and it failed: %v", err)
	}
	// Without the key, the stand-in answers nothing, and that is no answer.
	if _, err := caller.Versions(ctx, domain.NamedPlugin{Name: plugin.Name, Address: plugin.Address, Key: "another key, long enough to be one at all"}, asker, film); !errors.Is(err, domain.ErrPluginWrong) {
		t.Errorf("another key: %v", err)
	}
}

// T10 and T11: what a plugin must not say is left out, item by item, and
// the rest stands: markup stays text; a line's end, a path to another host,
// a number out of its bounds or a word that is not a tag leaves its item
// out; what was not asked for is not copied.
func TestWhatAPluginMustNotSayIsLeftOut(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Lies, 0, "")
	plugin := serve(t, stand)
	caller := plugins.New(plugins.DefaultTimes, "0.0.0")
	ctx := context.Background()

	offers, err := caller.Versions(ctx, plugin, asker, film)
	if err != nil {
		t.Fatal(err)
	}
	var paths []string
	for _, offer := range offers {
		paths = append(paths, offer.Path)
	}
	want := []string{"/play/tt0063350/2160", "/play/tt0063350/1080", "/play/markup", "/play/long"}
	if !slices.Equal(paths, want) {
		t.Fatalf("the versions taken: %v", paths)
	}
	if offers[2].Label != "<script>alert(1)</script> Stand-in" {
		t.Fatalf("markup: %q", offers[2].Label)
	}
	if long := []rune(offers[3].Label); len(long) != domain.LabelMost || long[len(long)-1] != '\u2026' {
		t.Fatalf("a long label: %d characters", len(long))
	}

	skip, err := caller.Skip(ctx, plugin, asker, film, "/play/1")
	if err != nil || len(skip.Parts) != 2 || skip.Parts[0].Kind != domain.Intro || *skip.Parts[0].End != 40 || skip.Parts[1].Kind != domain.Credits ||
		!slices.Equal(skip.Pending, []domain.PartKind{domain.Recap}) {
		t.Fatalf("skip: %+v %v", skip, err)
	}

	rows, err := caller.Rows(ctx, plugin, asker)
	if err != nil {
		t.Fatal(err)
	}
	if len(rows) != 2 || rows[0].ID != "out-of-copyright" || rows[1].ID != "pictures" || len(rows[1].Titles) != 1 || rows[1].Titles[0].IMDb != "tt0013442" {
		t.Fatalf("rows: %+v", rows)
	}

	about, err := caller.About(ctx, plugin)
	if err != nil || about.Name != "The stand-in <b>plugin</b>" || len(about.Kinds) != 4 {
		t.Fatalf("about: %+v %v", about, err)
	}
}

// T11: what is beyond the most of a kind is left out.
func TestBeyondTheMostIsLeftOut(t *testing.T) {
	plugin := serve(t, http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		var answer strings.Builder
		switch r.URL.Path {
		case "/v1/versions":
			answer.WriteString(`{"versions":[`)
			for i := range 150 {
				if i > 0 {
					answer.WriteString(",")
				}
				fmt.Fprintf(&answer, `{"path":"/play/%d","label":"Version %d"}`, i, i)
			}
			answer.WriteString(`]}`)
		case "/v1/rows":
			answer.WriteString(`{"rows":[`)
			for i := range 30 {
				if i > 0 {
					answer.WriteString(",")
				}
				fmt.Fprintf(&answer, `{"id":"row-%d","name":"Row %d","titles":[`, i, i)
				for j := range 150 {
					if j > 0 {
						answer.WriteString(",")
					}
					fmt.Fprintf(&answer, `{"kind":"movie","ids":{"imdb":"tt%07d"}}`, j+1)
				}
				answer.WriteString(`]}`)
			}
			answer.WriteString(`]}`)
		}
		w.Write([]byte(answer.String()))
	}))
	caller := plugins.New(plugins.DefaultTimes, "0.0.0")
	offers, err := caller.Versions(context.Background(), plugin, asker, film)
	if err != nil || len(offers) != domain.MaxVersions || offers[99].Path != "/play/99" {
		t.Fatalf("versions: %d %v", len(offers), err)
	}
	rows, err := caller.Rows(context.Background(), plugin, asker)
	if err != nil || len(rows) != domain.MaxRows || len(rows[0].Titles) != domain.MaxRowTitles {
		t.Fatalf("rows: %d %v", len(rows), err)
	}
}

// A plugin is asked so many questions at once and no more: one that holds
// its answers cannot gather the server's requests behind it.
func TestAPluginIsAskedSoManyAtOnce(t *testing.T) {
	stand := standin.New(key)
	stand.Behave(standin.Holds, 0, "")
	plugin := serve(t, stand)
	caller := plugins.New(plugins.Times{Versions: 10 * time.Second, Connect: time.Second}, "0.0.0")
	ctx, cancel := context.WithCancel(context.Background())
	var held sync.WaitGroup
	for range domain.PluginQuestionsAtOnce {
		held.Go(func() { caller.Versions(ctx, plugin, asker, film) })
	}
	for deadline := time.Now().Add(5 * time.Second); len(stand.Heard()) < domain.PluginQuestionsAtOnce; {
		if time.Now().After(deadline) {
			t.Fatalf("%d questions reached it", len(stand.Heard()))
		}
		time.Sleep(10 * time.Millisecond)
	}
	began := time.Now()
	if _, err := caller.Versions(context.Background(), plugin, asker, film); !errors.Is(err, domain.ErrPluginBusy) {
		t.Fatalf("one more: %v", err)
	}
	if time.Since(began) > time.Second {
		t.Fatal("one more waited")
	}
	cancel()
	held.Wait()
	stand.Behave(standin.Honest, 0, "")
	if _, err := caller.Versions(context.Background(), plugin, asker, film); err != nil {
		t.Fatalf("after: %v", err)
	}
}

func TestAPluginThatIsNotThereIsSilent(t *testing.T) {
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	address := listener.Addr().String()
	listener.Close()
	caller := plugins.New(short, "0.0.0")
	if _, err := caller.Versions(context.Background(), domain.NamedPlugin{Name: "gone", Address: "http://" + address, Key: key}, asker, film); !errors.Is(err, domain.ErrPluginSilent) {
		t.Fatalf("%v", err)
	}
}

// T9: whatever a name says, the server connects to this machine or the
// home's network alone. An address elsewhere is never dialled.
func TestAnAddressElsewhereIsNeverDialled(t *testing.T) {
	caller := plugins.New(short, "0.0.0")
	for _, address := range []string{"http://198.51.100.7:80", "http://169.254.169.254:80", "http://[2001:db8::1]:80", "http://100.64.0.1:80"} {
		_, err := caller.Versions(context.Background(), domain.NamedPlugin{Name: "elsewhere", Address: address, Key: key}, asker, film)
		if !errors.Is(err, domain.ErrNotOnThisMachine) {
			t.Errorf("%s: %v", address, err)
		}
	}
}
