package web_test

import (
	json "encoding/json/v2"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What is feared of a person's list and of what they chose, over HTTP: a
// guest's device is told the home's; what a device says is kept without
// being held; the owner's pages, the log or an address say what is on a
// list, or have a track's own name, which a file's maker wrote; a guest has
// the server write without end.

// listed is a film put on a list, or taken off it, so many seconds ago.
func listed(imdb, state string, ago int64) contract.ListLine {
	return contract.ListLine{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: imdb}}, State: state, Ago: &ago}
}

func (b *bench) lists(credential, profile string, lines ...contract.ListLine) *http.Response {
	b.t.Helper()
	return b.app(http.MethodPost, "/v1/profiles/"+profile+"/list", contract.ListTold{Lines: lines}, credential).Result()
}

func (b *bench) chooses(credential, profile string, told contract.ChoicesTold) *http.Response {
	b.t.Helper()
	return b.app(http.MethodPost, "/v1/profiles/"+profile+"/choices", told, credential).Result()
}

// since is what a device is told of something kept of a profile since a
// mark.
func since[T any](b *bench, credential, profile, what, mark string) T {
	b.t.Helper()
	path := "/v1/profiles/" + profile + "/" + what
	if mark != "" {
		path += "?since=" + url.QueryEscape(mark)
	}
	answer := b.app(http.MethodGet, path, nil, credential)
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the %s: %d %s", what, answer.Code, answer.Body)
	}
	return read[T](b.t, answer)
}

// onTheList is each line as its title and its state.
func onTheList(list contract.List) string {
	var all []string
	for _, line := range list.Lines {
		all = append(all, line.Title.IDs.IMDb+" "+line.State)
	}
	return strings.Join(all, ", ")
}

// commentary is the sound of a named track chosen for a film, with its
// subtitles chosen away.
func commentary(imdb string, ago int64) contract.TrackChoice {
	language, name, channels, off := "en", "Commentary", 2, true
	return contract.TrackChoice{IDs: contract.IDs{IMDb: imdb}, Audio: &contract.TrackWish{Language: &language, Name: &name, Channels: &channels}, Subtitles: &contract.TrackWish{Off: &off}, Ago: &ago}
}

// inLanguage is the subtitles of a language on by themselves.
func inLanguage(language string, ago int64) contract.ChoicesTold {
	return contract.ChoicesTold{Subtitles: &contract.SubtitlesChoice{Language: &language, Ago: &ago}}
}

func TestTheListAndTheChoicesAreTheContracts(t *testing.T) {
	held[contract.ListLine](t, "list-line")
	held[contract.ListTold](t, "list-told")
	held[contract.ChoicesTold](t, "choices-told")
	shapes := map[string][]any{"list": held[contract.List](t, "list"), "choices": held[contract.Choices](t, "choices")}
	has := func(what string, answer []byte) bool {
		var value any
		if err := json.Unmarshal(answer, &value); err != nil {
			t.Fatal(err)
		}
		return slices.ContainsFunc(shapes[what], func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}
	a := hosting(t, "media")
	a.keeps(a.credential, profileOf("everyone", "Everyone"))
	headers := map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}

	for what, nothing := range map[string]string{"list": `{"lines":[],"mark":"0","whole":true}`, "choices": `{"tracks":[],"mark":"0","whole":true}`} {
		path := "/v1/profiles/everyone/" + what
		// Nothing kept yet is a good example as it is written.
		if answer := a.app(http.MethodGet, path, nil, a.credential); answer.Code != http.StatusOK || strings.TrimSpace(answer.Body.String()) != nothing {
			t.Fatalf("no %s kept yet: %d %s", what, answer.Code, answer.Body)
		}
		// Every good example of what a device tells is taken as it is
		// written.
		for _, name := range examples(t, what+"-told", "good") {
			body, _ := os.ReadFile(filepath.Join(contractDir, name))
			if answer := a.do(ask{method: http.MethodPost, path: path, bare: true, body: string(body), headers: headers}); answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
				t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
			}
		}
	}
	// And what a device is then told has the shape of a good example:
	// everything, what changed, and nothing where nothing did.
	list := since[contract.List](a.bench, a.credential, "everyone", "list", "")
	if !list.Whole || len(list.Lines) == 0 {
		t.Fatalf("the whole list: %+v", list)
	}
	if answer := a.lists(a.credential, "everyone", listed(anotherFilm, "off", 0)); answer.StatusCode != http.StatusNoContent {
		t.Fatal(answer.StatusCode)
	}
	changed := a.app(http.MethodGet, "/v1/profiles/everyone/list?since="+list.Mark, nil, a.credential)
	if !has("list", changed.Body.Bytes()) || strings.Contains(changed.Body.String(), "whole") || len(read[contract.List](t, changed).Lines) != 1 {
		t.Errorf("what changed of the list: %s has the shape of no good example", changed.Body)
	}
	still := a.app(http.MethodGet, "/v1/profiles/everyone/list?since="+read[contract.List](t, changed).Mark, nil, a.credential)
	if !has("list", still.Body.Bytes()) || len(read[contract.List](t, still).Lines) != 0 {
		t.Errorf("nothing changed of the list: %s", still.Body)
	}

	// One of the examples clears what was chosen for the titles, and the
	// test's clock stands: every track of the examples was chosen no later
	// than that, and is gone.
	all := a.app(http.MethodGet, "/v1/profiles/everyone/choices", nil, a.credential)
	choices := read[contract.Choices](t, all)
	if !choices.Whole || choices.Subtitles == nil || choices.Look == nil || choices.Intros == nil || choices.Cleared == nil || len(choices.Tracks) != 0 {
		t.Fatalf("all the choices: %s", all.Body)
	}
	a.clock.Advance(time.Minute)
	told := inLanguage("ro", 0)
	told.Tracks = []contract.TrackChoice{commentary(anotherFilm, 0)}
	if answer := a.chooses(a.credential, "everyone", told); answer.StatusCode != http.StatusNoContent {
		t.Fatal(answer.StatusCode)
	}
	changed = a.app(http.MethodGet, "/v1/profiles/everyone/choices?since="+choices.Mark, nil, a.credential)
	if got := read[contract.Choices](t, changed); !has("choices", changed.Body.Bytes()) || strings.Contains(changed.Body.String(), "whole") || len(got.Tracks) != 1 || got.Look != nil {
		t.Errorf("what changed of the choices: %s has the shape of no good example", changed.Body)
	}
	// A track's words are told as they were said, its name among them.
	if got := read[contract.Choices](t, changed).Tracks[0]; !reflect.DeepEqual(got, commentary(anotherFilm, 0)) {
		t.Errorf("a track as it is told: %s", changed.Body)
	}
	still = a.app(http.MethodGet, "/v1/profiles/everyone/choices?since="+read[contract.Choices](t, changed).Mark, nil, a.credential)
	if !has("choices", still.Body.Bytes()) || strings.TrimSpace(still.Body.String()) != `{"tracks":[],"mark":"`+read[contract.Choices](t, changed).Mark+`"}` {
		t.Errorf("nothing changed of the choices: %s", still.Body)
	}

	// Every bad example is refused, a line that is none among good ones
	// too, and nothing of it is kept.
	before := a.peopleFiles()
	bad := map[string][2]string{}
	for _, what := range []string{"list", "choices"} {
		for _, name := range examples(t, what+"-told", "bad") {
			body, _ := os.ReadFile(filepath.Join(contractDir, name))
			bad[name] = [2]string{what, string(body)}
		}
	}
	for _, name := range examples(t, "list-line", "bad") {
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		good, _ := os.ReadFile(filepath.Join(contractDir, "examples/list-line/good/a-film-on.json"))
		bad[name] = [2]string{"list", `{"lines":[` + string(good) + `,` + string(body) + `]}`}
	}
	for name, c := range bad {
		if answer := a.do(ask{method: http.MethodPost, path: "/v1/profiles/everyone/" + c[0], bare: true, body: c[1], headers: headers}); answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if !reflect.DeepEqual(a.peopleFiles(), before) {
		t.Error("what was refused changed what is kept")
	}
}

// A device is told the list and the choices of a profile of whose it is and
// of no other, and what it says and asks is answered in the contract's
// words.
func TestADevicesListAndChoicesAreThoseOfWhoseItIsAlone(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Ana's"))
	for name, answer := range map[string]*http.Response{
		"the home's list":    a.lists(a.credential, "everyone", listed(oneFilm, "on", 0)),
		"a guest's list":     a.lists(anas, "everyone", listed(anotherFilm, "on", 0)),
		"the home's choices": a.chooses(a.credential, "everyone", inLanguage("ro", 0)),
		"a guest's choices":  a.chooses(anas, "everyone", inLanguage("de", 0)),
	} {
		if answer.StatusCode != http.StatusNoContent {
			t.Fatalf("%s: %d", name, answer.StatusCode)
		}
	}
	if got := onTheList(since[contract.List](a.bench, a.credential, "everyone", "list", "")) + " / " + onTheList(since[contract.List](a.bench, anas, "everyone", "list", "")); got != oneFilm+" on / "+anotherFilm+" on" {
		t.Fatalf("each their own list: %s", got)
	}
	if home, theirs := since[contract.Choices](a.bench, a.credential, "everyone", "choices", ""), since[contract.Choices](a.bench, anas, "everyone", "choices", ""); *home.Subtitles.Language != "ro" || *theirs.Subtitles.Language != "de" {
		t.Fatalf("each their own choices: %+v %+v", home.Subtitles, theirs.Subtitles)
	}
	bearer := map[string]string{"Authorization": "Bearer " + a.credential}
	sent := map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}
	for what, body := range map[string]string{
		"list":    `{"lines":[{"title":{"kind":"movie","ids":{"imdb":"tt0063350"}},"state":"on","ago":0}]}`,
		"choices": `{"intros":{"skip":true,"ago":0}}`,
	} {
		path := "/v1/profiles/everyone/" + what
		for name, c := range map[string]struct {
			code int
			word string
			ask  ask
		}{
			"the home's second profile, by a guest's device": {http.StatusNotFound, contract.NotFound,
				ask{method: http.MethodGet, path: "/v1/profiles/second/" + what, bare: true, headers: map[string]string{"Authorization": "Bearer " + anas}}},
			"told of the home's second profile, by a guest's device": {http.StatusNotFound, contract.NotFound,
				ask{method: http.MethodPost, path: "/v1/profiles/second/" + what, bare: true, body: body, headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + anas}}},
			"a profile nobody made":                {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/nobody/" + what, bare: true, headers: bearer}},
			"told of a profile nobody made":        {http.StatusNotFound, contract.NotFound, ask{method: http.MethodPost, path: "/v1/profiles/nobody/" + what, bare: true, body: body, headers: sent}},
			"a mark that has not the shape of one": {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: path + "?since=..%2Fx", bare: true, headers: bearer}},
			"a profile's id that is none":          {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: "/v1/profiles/every.one/" + what, bare: true, headers: bearer}},
			"no credential":                        {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: path, bare: true}},
			"told with no credential":              {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodPost, path: path, bare: true, body: body, headers: map[string]string{"Content-Type": "application/json"}}},
			"over plain HTTP":                      {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodGet, path: path, bare: true, plain: true, headers: bearer}},
			"told over plain HTTP":                 {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodPost, path: path, bare: true, plain: true, body: body, headers: sent}},
			"what is not JSON": {http.StatusUnsupportedMediaType, contract.Refused, ask{method: http.MethodPost, path: path, bare: true, body: "state=on",
				headers: map[string]string{"Content-Type": "application/x-www-form-urlencoded", "Authorization": "Bearer " + a.credential}}},
			"more than an app's message may be": {http.StatusRequestEntityTooLarge, contract.Refused, ask{method: http.MethodPost, path: path, bare: true,
				body: `{"lines":[` + strings.Repeat(" ", 8<<10) + `]}`, headers: sent}},
		} {
			if answer := a.do(c.ask); answer.Code != c.code || word(t, answer) != c.word {
				t.Errorf("the %s, %s: %d %s", what, name, answer.Code, answer.Body)
			}
		}
	}
	// As many as are told at once fit what is read of an app's message,
	// each as long as one may be written.
	longAgo := int64(domain.StandingAgoMost / time.Second)
	twenty := make([]contract.ListLine, domain.MyListToldMost)
	for i := range twenty {
		twenty[i] = contract.ListLine{Title: contract.Title{Kind: "series", IDs: contract.IDs{IMDb: fmt.Sprintf("tt99999999%02d", i)}}, State: "off", Ago: &longAgo}
	}
	if answer := a.lists(a.credential, "second", twenty...); answer.StatusCode != http.StatusNoContent {
		t.Errorf("as many lines as are told at once: %d", answer.StatusCode)
	}
	language, name, channels, so, not := "abc-12345678-12345678-12345678", strings.Repeat("\U0001F3AC", domain.TrackNameMaxCharacters), domain.TrackChannelsMost, true, false
	full := contract.ChoicesTold{
		Subtitles: &contract.SubtitlesChoice{Off: &so, Ago: &longAgo}, Look: &contract.LookChoice{Size: "medium", Background: &not, Ago: &longAgo},
		Intros: &contract.IntrosChoice{Skip: &not, Ago: &longAgo}, Cleared: &contract.Cleared{Ago: &longAgo},
	}
	recent := longAgo - 1
	for i := range domain.TrackChoicesToldMost {
		full.Tracks = append(full.Tracks, contract.TrackChoice{IDs: contract.IDs{IMDb: fmt.Sprintf("tt99999999%02d", i)}, Ago: &recent,
			Audio:     &contract.TrackWish{Language: &language, Name: &name, Channels: &channels},
			Subtitles: &contract.TrackWish{Language: &language, Name: &name, Forced: &so, Sounds: &so}})
	}
	if answer := a.chooses(a.credential, "second", full); answer.StatusCode != http.StatusNoContent {
		t.Errorf("as much as is chosen at once: %d", answer.StatusCode)
	}
	if got := since[contract.Choices](a.bench, a.credential, "second", "choices", ""); len(got.Tracks) != domain.TrackChoicesToldMost || !reflect.DeepEqual(got.Tracks[0].Audio, full.Tracks[0].Audio) || !reflect.DeepEqual(got.Tracks[0].Subtitles, full.Tracks[0].Subtitles) {
		t.Errorf("as much as is chosen at once, told again: %d titles", len(got.Tracks))
	}

	// A guest past what a guest may tell is told when to tell again: a
	// list's lines and choices are counted with their tells of places.
	// Two of theirs are spent above, and two more on the home's second
	// profile: a guest's word is counted before the profile is looked up.
	for i := range domain.StandingTells - 4 {
		var answer *http.Response
		switch i % 3 {
		case 0:
			answer = a.tells(anas, "everyone", leftAt(anotherFilm, float64(i+21), 0))
		case 1:
			answer = a.lists(anas, "everyone", listed(oneFilm, "on", 0))
		default:
			answer = a.chooses(anas, "everyone", inLanguage("fr", 0))
		}
		if answer.StatusCode != http.StatusNoContent {
			t.Fatalf("a guest's %d.: %d", i+5, answer.StatusCode)
		}
	}
	for what, body := range map[string]any{"list": contract.ListTold{Lines: []contract.ListLine{listed("tt0000009", "on", 0)}}, "choices": inLanguage("it", 0)} {
		busy := a.app(http.MethodPost, "/v1/profiles/everyone/"+what, body, anas)
		if busy.Code != http.StatusTooManyRequests || word(t, busy) != contract.Busy || busy.Header().Get("Retry-After") == "" {
			t.Errorf("the %s, past what a guest may tell: %d %s %q", what, busy.Code, busy.Body, busy.Header().Get("Retry-After"))
		}
	}
	if got := onTheList(since[contract.List](a.bench, anas, "everyone", "list", "")); strings.Contains(got, "tt0000009") {
		t.Errorf("what was told past the count was kept: %s", got)
	}
	if got := since[contract.Choices](a.bench, anas, "everyone", "choices", ""); *got.Subtitles.Language == "it" {
		t.Error("what was chosen past the count was kept")
	}
	if answer := a.lists(a.credential, "everyone", listed(oneFilm, "off", 0)); answer.StatusCode != http.StatusNoContent {
		t.Errorf("the home, while a guest waits: %d", answer.StatusCode)
	}

	// A guest who is taken back takes what was kept of them along, at once.
	if answer := a.postAs("/guests/take-back", url.Values{"id": {id}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	for _, what := range []string{"list", "choices"} {
		if gone := a.app(http.MethodGet, "/v1/profiles/everyone/"+what, nil, anas); gone.Code != http.StatusUnauthorized || word(t, gone) != contract.NotPaired {
			t.Errorf("the %s after the guest was taken back: %d %s", what, gone.Code, gone.Body)
		}
	}
	for name := range a.peopleFiles() {
		if !strings.HasPrefix(name, "home/") {
			t.Errorf("left of a guest who was taken back: %s", name)
		}
	}
}

// The owner's pages say how many titles are on a profile's list, and never
// which; of what was chosen they say nothing. No page of theirs, and no
// line of the log, has a title's id or a track's own name; and what is kept
// of a profile goes with it.
func TestTheOwnersPagesSayHowManyAreOnAListAndNothingOfWhatWasChosen(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Their own"))
	a.lists(a.credential, "everyone", listed(oneFilm, "on", 0), listed(anotherFilm, "on", 0), listed("tt0000001", "off", 0))
	a.lists(anas, "everyone", listed(oneFilm, "on", 0))
	a.chooses(a.credential, "everyone", contract.ChoicesTold{Tracks: []contract.TrackChoice{commentary(oneFilm, 0)}})
	a.chooses(anas, "everyone", inLanguage("ro", 0))
	page := a.get("/people", a.cookie).Body.String()
	for _, said := range []string{"2 titles on its list", "1 title on its list", "how many titles are on its list, and never which", "is said nowhere here"} {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q: %s", said, page)
		}
	}
	// Maria has no list, and nothing is said of it.
	if maria := page[strings.Index(page, "Maria"):]; strings.Index(maria, "on its list") < strings.Index(maria, "Forget") {
		t.Errorf("a profile with no list is said to have one: %s", page)
	}
	for _, path := range []string{"/", "/people", "/devices", "/guests", "/guests/" + id, "/server", "/plugins", "/collection"} {
		text := a.get(path, a.cookie).Body.String()
		for _, kept := range []string{oneFilm, anotherFilm, "tt0000001", "Commentary"} {
			if strings.Contains(text, kept) {
				t.Errorf("%s says %s", path, kept)
			}
		}
	}
	if log := a.logText(); strings.Contains(log, oneFilm) || strings.Contains(log, anotherFilm) || strings.Contains(log, "Commentary") || strings.Contains(log, "/list") || strings.Contains(log, "/choices") {
		t.Errorf("the log says what is on a list, or what was chosen: %s", log)
	}
	// It is in the files, for the profile's own devices.
	files := a.peopleFiles()
	if len(files) != 4 {
		t.Fatalf("the files: %v", files)
	}
	// Forgetting a profile takes its list and what it chose.
	if answer := a.postAs("/people/forget", url.Values{"guest": {id}, "id": {"everyone"}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if answer := a.app(http.MethodDelete, "/v1/profiles/everyone", nil, a.credential); answer.Code != http.StatusNoContent {
		t.Fatal(answer.Code)
	}
	if left := a.peopleFiles(); len(left) != 0 {
		t.Errorf("left of profiles that went: %v", left)
	}
	if after := a.get("/people", a.cookie).Body.String(); strings.Contains(after, "on its list<") || strings.Contains(after, "titles on its list") || strings.Contains(after, "title on its list") {
		t.Errorf("the page after: %s", after)
	}
}
