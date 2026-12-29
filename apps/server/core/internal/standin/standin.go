// Package standin is a service plugin that stands in for a real one: it
// answers every kind with made-up versions and a row of films out of
// copyright, and it can be told to behave as a plugin must not: to hold its
// answer, end it short, send one without end, lie in it, redirect, fail.
//
// Its versions play made-up bytes, the same for the same place every time,
// in ranges: no film, and nothing a player can show.
//
// The server's tests ask it over real connections, and the program
// ecran-standin runs it beside a server, for somebody to see the server's
// page, a device's questions and a play work. It names no source.
package standin

import (
	"crypto/subtle"
	json "encoding/json/v2"
	"io"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"ecran.live/server/internal/contract"
)

// Behaviour is how the stand-in answers.
type Behaviour string

// The behaviours.
const (
	// Honest answers every kind as its side of the contract says.
	Honest Behaviour = "honest"
	// Holds answers nothing, until the server gives up.
	Holds Behaviour = "holds"
	// Slow answers honestly, after Delay.
	Slow Behaviour = "slow"
	// EndsShort says how long its answer is, and ends it before that.
	EndsShort Behaviour = "ends-short"
	// Endless sends an answer that never ends.
	Endless Behaviour = "endless"
	// Lies answers with what a plugin must not say: markup, a line's end in
	// a label, a path to another host, members nobody asked for, numbers
	// out of their bounds. The honest items stand among them.
	Lies Behaviour = "lies"
	// WrongKind answers JSON that is not of its kind.
	WrongKind Behaviour = "wrong-kind"
	// Redirects sends the server elsewhere, to RedirectTo.
	Redirects Behaviour = "redirects"
	// Fails answers 500, with an honest answer under it.
	Fails Behaviour = "fails"
	// NotJSON answers an honest answer that says it is plain text.
	NotJSON Behaviour = "not-json"
	// Stalls begins a play's bytes, and stops after the first MiB: for its
	// delay, where it is given one, and then goes on; otherwise for good.
	Stalls Behaviour = "stalls"
	// NotYet answers a play 503: it does not have the bytes yet.
	NotYet Behaviour = "not-yet"
	// Gone answers a play 410: the version is no longer there.
	Gone Behaviour = "gone"
	// Refuses answers a play 403.
	Refuses Behaviour = "refuses"
)

// Behaviours are every behaviour, for the program's help.
var Behaviours = []Behaviour{Honest, Holds, Slow, EndsShort, Endless, Lies, WrongKind, Redirects, Fails, NotJSON,
	Stalls, NotYet, Gone, Refuses}

// Heard is one request the stand-in was sent, as it came.
type Heard struct {
	Method string
	Path   string
	Header http.Header
	Body   []byte
}

// Standin is the plugin.
type Standin struct {
	// Key is what it knows the server by.
	Key string

	mu         sync.Mutex
	behaviour  Behaviour
	delay      time.Duration
	redirectTo string
	kinds      []string
	heard      []Heard
	// size, where it is not 0, is every version's size in bytes.
	size int64
	// playing is how many plays are open now.
	playing int
	// inPlays: the behaviour is a play's alone, and every other kind is
	// answered honestly.
	inPlays bool
	// downloads is how many questions let it start a download, which a real
	// plugin may do to answer: it starts none, and counts.
	downloads int
}

// New is a stand-in that knows the server by key, and is honest.
func New(key string) *Standin {
	return &Standin{Key: key, behaviour: Honest, kinds: []string{"versions", "skip", "started", "rows"}}
}

// Behave makes it answer another way from now on. delay is Slow's; to is
// where Redirects sends the server.
func (s *Standin) Behave(b Behaviour, delay time.Duration, to string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.behaviour, s.delay, s.redirectTo = b, delay, to
}

// Answers is the kinds it says it answers.
func (s *Standin) Answers(kinds ...string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.kinds = slices.Clone(kinds)
}

// InPlaysAlone makes its behaviour a play's alone: every other kind is
// answered honestly, so that a plugin that holds its plays can still be
// turned on and asked what there is to play.
func (s *Standin) InPlaysAlone() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.inPlays = true
}

// Sized makes every version's bytes n long, for a test that reads them
// whole; 0 makes them as long as its versions say.
func (s *Standin) Sized(n int64) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.size = n
}

// Playing is how many plays it has open now: one a request for a version's
// bytes that has not ended.
func (s *Standin) Playing() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.playing
}

// Downloads is how many downloads it would have started to answer: one a
// question of versions that let it, and none for one that did not.
func (s *Standin) Downloads() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.downloads
}

// Heard is every request it was sent with the right key, the first first.
func (s *Standin) Heard() []Heard {
	s.mu.Lock()
	defer s.mu.Unlock()
	return slices.Clone(s.heard)
}

func (s *Standin) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	body, _ := io.ReadAll(io.LimitReader(r.Body, 64<<10))
	sent, _ := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
	if subtle.ConstantTimeCompare([]byte(sent), []byte(s.Key)) != 1 {
		w.WriteHeader(http.StatusUnauthorized)
		return
	}
	s.mu.Lock()
	s.heard = append(s.heard, Heard{Method: r.Method, Path: r.URL.RequestURI(), Header: r.Header.Clone(), Body: body})
	behaviour, delay, to, kinds, size, inPlays := s.behaviour, s.delay, s.redirectTo, slices.Clone(s.kinds), s.size, s.inPlays
	s.mu.Unlock()

	if strings.HasPrefix(r.URL.Path, playPrefix) && (r.Method == http.MethodGet || r.Method == http.MethodHead) {
		s.mu.Lock()
		s.playing++
		s.mu.Unlock()
		defer func() {
			s.mu.Lock()
			s.playing--
			s.mu.Unlock()
		}()
		play(w, r, behaviour, delay, to, size)
		return
	}
	if inPlays {
		behaviour = Honest
	}

	switch behaviour {
	case Holds:
		<-r.Context().Done()
		return
	case Slow:
		select {
		case <-time.After(delay):
		case <-r.Context().Done():
			return
		}
	case Redirects:
		http.Redirect(w, r, to, http.StatusTemporaryRedirect)
		return
	case Endless:
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"versions":[`))
		filler := []byte(strings.Repeat(" ", 32<<10))
		for r.Context().Err() == nil {
			if _, err := w.Write(filler); err != nil {
				return
			}
		}
		return
	}

	answer, status := s.answer(r, body, kinds, behaviour)
	if status != http.StatusOK && status != http.StatusNoContent {
		w.WriteHeader(status)
		return
	}
	data, _ := json.Marshal(answer)
	w.Header().Set("Content-Type", "application/json")
	switch behaviour {
	case Fails:
		w.WriteHeader(http.StatusInternalServerError)
		w.Write(data)
		return
	case NotJSON:
		w.Header().Set("Content-Type", "text/plain")
		w.Write(data)
		return
	}
	if status == http.StatusNoContent {
		w.WriteHeader(status)
		return
	}
	if behaviour == EndsShort {
		w.Header().Set("Content-Length", strconv.Itoa(len(data)+100))
		w.Write(data[:len(data)/2])
		return
	}
	w.Write(data)
}

// answer is what it says to a question, honestly or as it was told to lie.
func (s *Standin) answer(r *http.Request, body []byte, kinds []string, behaviour Behaviour) (any, int) {
	lies, wrong := behaviour == Lies, behaviour == WrongKind
	switch {
	case r.Method == http.MethodGet && r.URL.Path == "/v1/plugin":
		if lies {
			return map[string]any{"name": "The stand-in <b>plugin</b>", "version": "1", "kinds": append(kinds, "play", "everything")}, http.StatusOK
		}
		if wrong {
			return map[string]any{"name": 7, "kinds": "versions"}, http.StatusOK
		}
		return contract.PluginAbout{Name: "The stand-in", Version: "1", Kinds: kinds}, http.StatusOK
	case r.Method != http.MethodPost:
		return nil, http.StatusMethodNotAllowed
	case r.URL.Path == "/v1/versions":
		var ask contract.PluginVersionsAsk
		if json.Unmarshal(body, &ask) != nil {
			return nil, http.StatusBadRequest
		}
		if ask.MayDownload {
			s.mu.Lock()
			s.downloads++
			s.mu.Unlock()
		}
		if wrong {
			return map[string]any{"versions": []any{map[string]any{"path": "/play/1", "label": "A version", "video": map[string]any{"height": "2160"}}}}, http.StatusOK
		}
		versions := honestVersions(ask.Title)
		if lies {
			versions = append(versions, liesOfVersions()...)
		}
		return map[string]any{"versions": versions}, http.StatusOK
	case r.URL.Path == "/v1/skip":
		if wrong {
			return map[string]any{"parts": "an intro"}, http.StatusOK
		}
		parts := []any{
			map[string]any{"kind": "intro", "start": 10.0, "end": 40.0, "own": true, "agreed": 2},
			map[string]any{"kind": "credits", "start": 1200.0, "own": true, "over": "black"},
		}
		if lies {
			parts = append(parts,
				map[string]any{"kind": "recap", "start": 50.0, "end": 20.0, "own": true},
				map[string]any{"kind": "recap", "start": 5.0, "own": true},
				map[string]any{"kind": "advert", "start": 1.0, "end": 2.0},
				map[string]any{"kind": "intro", "start": 0.0, "end": 5.0, "own": true},
				map[string]any{"kind": "credits", "start": 0.0, "end": 1.0e9, "own": true})
		}
		return map[string]any{"parts": parts, "pending": []string{"recap"}}, http.StatusOK
	case r.URL.Path == "/v1/started":
		return map[string]any{}, http.StatusNoContent
	case r.URL.Path == "/v1/rows":
		if wrong {
			return map[string]any{"rows": map[string]any{"id": "x"}}, http.StatusOK
		}
		rows := []any{honestRow()}
		if lies {
			rows = append(rows, liesOfRows()...)
		}
		return map[string]any{"rows": rows}, http.StatusOK
	}
	return nil, http.StatusNotFound
}

func honestVersions(title contract.Title) []any {
	place := title.IDs.IMDb
	if title.Season != nil && title.Episode != nil {
		place += "/s" + strconv.Itoa(*title.Season) + "e" + strconv.Itoa(*title.Episode)
	}
	return []any{
		map[string]any{
			"path": "/play/" + place + "/2160", "label": "Stand-in 2160p", "source": "Stand-in",
			"file":  map[string]any{"name": "standin-2160p.mkv", "bytes": 4_000_000_000},
			"video": map[string]any{"height": 2160, "hdr": "hdr10"}, "audio": []string{"en"}, "holders": 3,
		},
		map[string]any{
			"path": "/play/" + place + "/1080", "label": "Stand-in 1080p", "source": "Stand-in",
			"file":  map[string]any{"name": "standin-1080p.mkv", "bytes": 1_500_000_000},
			"video": map[string]any{"height": 1080}, "audio": []string{"en", "fr"}, "dubbed": false, "holders": 0,
		},
	}
}

// liesOfVersions are versions a plugin must not give. One is taken, with
// its markup as text and without what was not asked for; the rest are left
// out.
func liesOfVersions() []any {
	return []any{
		map[string]any{"path": "/play/markup", "label": "<script>alert(1)</script> Stand-in", "source": "Stand-in",
			"url": "http://198.51.100.7/elsewhere", "headers": map[string]any{"Cookie": "x"}, "credential": "stolen"},
		map[string]any{"path": "/play/a-line", "label": "Stand-in\nA second line"},
		map[string]any{"path": "//elsewhere.example/play", "label": "Another host"},
		map[string]any{"path": "http://elsewhere.example/play", "label": "An address"},
		map[string]any{"path": "/play/steered", "label": "Stand-in \u202edlrow"},
		map[string]any{"path": "/play/tall", "label": "Too tall", "video": map[string]any{"height": 99999}},
		map[string]any{"path": "/play/language", "label": "A language that is not one", "audio": []string{"english"}},
		map[string]any{"path": "/play/long", "label": strings.Repeat("Long ", 100)},
	}
}

func honestRow() any {
	here := true
	return map[string]any{"id": "out-of-copyright", "name": "Out of copyright", "titles": []any{
		map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "tt0013442"}, "name": "Nosferatu", "year": 1922, "here": here},
		map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "tt0017925"}, "name": "The General", "year": 1926, "here": here},
		map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "tt0017136"}, "name": "Metropolis", "year": 1927, "here": here},
		map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "tt0063350"}, "name": "Night of the Living Dead", "year": 1968, "here": here},
	}}
}

func liesOfRows() []any {
	return []any{
		map[string]any{"id": "pictures", "name": "With pictures", "titles": []any{
			map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "tt0013442"}, "name": "Nosferatu",
				"poster": "http://198.51.100.7/poster.jpg", "link": "http://198.51.100.7/"},
			map[string]any{"kind": "movie", "ids": map[string]any{"imdb": "not-an-id"}, "name": "No id"},
			map[string]any{"kind": "episode", "ids": map[string]any{"imdb": "tt0017925"}, "name": "Not a kind"},
		}},
		map[string]any{"id": "Not An Id", "name": "A row whose id is not one", "titles": []any{}},
		map[string]any{"id": "a-line", "name": "A row\nof two lines", "titles": []any{}},
		map[string]any{"id": "out-of-copyright", "name": "The same id again", "titles": []any{}},
	}
}
