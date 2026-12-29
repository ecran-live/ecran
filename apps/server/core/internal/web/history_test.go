package web_test

import (
	"encoding/hex"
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

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What is feared of the history of a person's plays, over HTTP: a guest's
// device reads what the home played; a line says more of a device than its
// name; the owner's pages, the log or an address say what somebody played,
// when or on what; a guest has the server write without end.

const thirdCode = "48291359"

// playsAt is a film that the device plays itself, left at a second.
func playsAt(imdb string, position float64) contract.Place {
	place, here := leftAt(imdb, position, 0), true
	place.Here = &here
	return place
}

// historyOf is a page of a profile's history, as a device is told it.
func (b *bench) historyOf(credential, profile, before string) contract.History {
	b.t.Helper()
	path := "/v1/profiles/" + profile + "/history"
	if before != "" {
		path += "?before=" + url.QueryEscape(before)
	}
	answer := b.app(http.MethodGet, path, nil, credential)
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the history: %d %s", answer.Code, answer.Body)
	}
	return read[contract.History](b.t, answer)
}

// playedOn is each line as its title, how far it went, and its device.
func playedOn(history contract.History) string {
	var all []string
	for _, line := range history.Lines {
		on := "a device that is gone"
		if line.Device != nil {
			on = line.Device.Name
		}
		if line.Here {
			on += " (here)"
		}
		far := fmt.Sprintf("%g", line.Position)
		if line.State == "watched" {
			far = "watched"
		}
		all = append(all, fmt.Sprintf("%s %s on %s", line.Title.IDs.IMDb, far, on))
	}
	return strings.Join(all, ", ")
}

func TestTheHistoryIsTheContracts(t *testing.T) {
	held[contract.HistoryLine](t, "history-line")
	pages := held[contract.History](t, "history")
	has := func(answer []byte) bool {
		var value any
		if err := json.Unmarshal(answer, &value); err != nil {
			t.Fatal(err)
		}
		return slices.ContainsFunc(pages, func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}
	a := hosting(t, "media")
	a.keeps(a.credential, profileOf("everyone", "Everyone"))
	path := "/v1/profiles/everyone/history"

	// Nothing played yet is a good example as it is written.
	nothing := a.app(http.MethodGet, path, nil, a.credential)
	if nothing.Code != http.StatusOK || strings.TrimSpace(nothing.Body.String()) != `{"lines":[]}` {
		t.Fatalf("nothing played yet: %d %s", nothing.Code, nothing.Body)
	}
	// What a device knew before is no line; what it plays is one, and what
	// it is then told has the shape of a good example.
	for _, told := range []struct {
		name  string
		lines int
	}{{"examples/places-told/good/what-a-device-knew-before.json", 0}, {"examples/places-told/good/as-a-play-goes.json", 1}} {
		name, lines := told.name, told.lines
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		if answer := a.do(ask{method: http.MethodPost, path: "/v1/profiles/everyone/places", bare: true, body: string(body),
			headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}}); answer.Code != http.StatusNoContent {
			t.Fatalf("%s: %d %s", name, answer.Code, answer.Body)
		}
		if got := len(a.historyOf(a.credential, "everyone", "").Lines); got != lines {
			t.Fatalf("after %s: %d lines", name, got)
		}
	}
	one := a.app(http.MethodGet, path, nil, a.credential)
	if !has(one.Body.Bytes()) || strings.Contains(one.Body.String(), "more") {
		t.Errorf("one play: %s has the shape of no good example", one.Body)
	}
	// A line says the device's name and what it runs, and nothing else of
	// it: its id is in no answer.
	id, _, _ := domain.ReadCredential(a.credential)
	if line := a.historyOf(a.credential, "everyone", "").Lines[0]; !line.Here || line.Device == nil || line.Device.Name != "The television" || line.Device.Platform != "tvos" || !domain.IsLineID(line.ID) || strings.Contains(one.Body.String(), id) {
		t.Errorf("the line: %s", one.Body)
	}

	// More than a page: the newest first, and the mark for the ones before.
	for from := 0; from < domain.HistoryToldMost+5; from += domain.StandingsToldMost {
		var some []contract.Place
		for n := from; n < min(from+domain.StandingsToldMost, domain.HistoryToldMost+5); n++ {
			season, number, here, ago := 1, n+1, true, int64(100000-n)
			some = append(some, contract.Place{Title: contract.Title{Kind: "series", IDs: contract.IDs{IMDb: "tt0108778"}, Season: &season, Episode: &number},
				State: "watched", Duration: 1320, Ago: &ago, Here: &here})
		}
		if answer := a.tells(a.credential, "everyone", some...); answer.StatusCode != http.StatusNoContent {
			t.Fatalf("the episodes from %d: %d", from, answer.StatusCode)
		}
	}
	first := a.app(http.MethodGet, path, nil, a.credential)
	page := read[contract.History](t, first)
	if !has(first.Body.Bytes()) || len(page.Lines) != domain.HistoryToldMost || page.More == "" || page.Lines[0].Title.IDs.IMDb != oneFilm {
		t.Fatalf("the first page: %d lines, %q: %s", len(page.Lines), page.More, first.Body)
	}
	rest := a.historyOf(a.credential, "everyone", page.More)
	if len(rest.Lines) != 6 || rest.More != "" || *rest.Lines[5].Title.Episode != 1 || rest.Lines[5].Duration != 1320 {
		t.Fatalf("the rest: %+v", rest)
	}

	// One is forgotten, twice; then all of them, twice.
	for range 2 {
		if answer := a.app(http.MethodDelete, path+"/"+page.Lines[0].ID, nil, a.credential); answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
			t.Fatalf("forgetting a line: %d %s", answer.Code, answer.Body)
		}
	}
	if after := a.historyOf(a.credential, "everyone", ""); after.Lines[0].ID == page.Lines[0].ID || after.Lines[0].Title.Kind != "series" {
		t.Errorf("after a line was forgotten: %+v", after.Lines[0])
	}
	if got := stood(a.placesOf(a.credential, "everyone", "")); !strings.Contains(got, oneFilm+" left 2710.5") {
		t.Errorf("where the film stands, after its line was forgotten: %s", got)
	}
	for range 2 {
		if answer := a.app(http.MethodDelete, path, nil, a.credential); answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
			t.Fatalf("forgetting them all: %d %s", answer.Code, answer.Body)
		}
	}
	if answer := a.app(http.MethodGet, path, nil, a.credential); strings.TrimSpace(answer.Body.String()) != `{"lines":[]}` {
		t.Errorf("after all were forgotten: %s", answer.Body)
	}
	if got := len(a.placesOf(a.credential, "everyone", "").Places); got < domain.HistoryToldMost {
		t.Errorf("where the films stand, after the history was forgotten: %d places", got)
	}
}

func TestADevicesHistoryIsThatOfWhoseItIsAlone(t *testing.T) {
	a := hosting(t, "media")
	// The home's second device is paired while nobody else's could be meant.
	second := a.paired(a.cookie, thirdCode, "The other screen").Credential
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Ana's"))
	if home, theirs := a.tells(second, "everyone", playsAt(oneFilm, 1000)), a.tells(anas, "everyone", playsAt(anotherFilm, 20)); home.StatusCode != http.StatusNoContent || theirs.StatusCode != http.StatusNoContent {
		t.Fatalf("%d %d", home.StatusCode, theirs.StatusCode)
	}
	if got := playedOn(a.historyOf(a.credential, "everyone", "")) + " / " + playedOn(a.historyOf(second, "everyone", "")) + " / " + playedOn(a.historyOf(anas, "everyone", "")); got != oneFilm+" 1000 on The other screen / "+oneFilm+" 1000 on The other screen (here) / "+anotherFilm+" 20 on Ana's (here)" && !strings.HasPrefix(got, oneFilm+" 1000 on The other screen / "+oneFilm+" 1000 on The other screen (here) / "+anotherFilm+" 20 on ") {
		t.Fatalf("each their own: %s", got)
	}
	line := a.historyOf(a.credential, "everyone", "").Lines[0].ID
	path := "/v1/profiles/everyone/history"
	bearer := map[string]string{"Authorization": "Bearer " + a.credential}
	guests := map[string]string{"Authorization": "Bearer " + anas}
	for name, c := range map[string]struct {
		code int
		word string
		ask  ask
	}{
		"the home's second profile, by a guest's device":   {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/second/history", bare: true, headers: guests}},
		"the home's second profile forgotten by a guest's": {http.StatusNotFound, contract.NotFound, ask{method: http.MethodDelete, path: "/v1/profiles/second/history", bare: true, headers: guests}},
		"a profile nobody made":                            {http.StatusNotFound, contract.NotFound, ask{method: http.MethodGet, path: "/v1/profiles/nobody/history", bare: true, headers: bearer}},
		"a line of a profile nobody made":                  {http.StatusNotFound, contract.NotFound, ask{method: http.MethodDelete, path: "/v1/profiles/nobody/history/" + line, bare: true, headers: bearer}},
		"a mark that has not the shape of one":             {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: path + "?before=..%2Fx", bare: true, headers: bearer}},
		"a mark that is no place in a history":             {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: path + "?before=page-2", bare: true, headers: bearer}},
		"a profile's id that is none":                      {http.StatusBadRequest, contract.Refused, ask{method: http.MethodGet, path: "/v1/profiles/every.one/history", bare: true, headers: bearer}},
		"a line's id that is none":                         {http.StatusBadRequest, contract.Refused, ask{method: http.MethodDelete, path: path + "/the-first-play", bare: true, headers: bearer}},
		"forgotten of a profile's id that is none":         {http.StatusBadRequest, contract.Refused, ask{method: http.MethodDelete, path: "/v1/profiles/every.one/history", bare: true, headers: bearer}},
		"no credential":                                    {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodGet, path: path, bare: true}},
		"forgotten with no credential":                     {http.StatusUnauthorized, contract.NotPaired, ask{method: http.MethodDelete, path: path, bare: true}},
		"over plain HTTP":                                  {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodGet, path: path, bare: true, plain: true, headers: bearer}},
		"a line forgotten over plain HTTP":                 {http.StatusForbidden, contract.NotEncrypted, ask{method: http.MethodDelete, path: path + "/" + line, bare: true, plain: true, headers: bearer}},
	} {
		if answer := a.do(c.ask); answer.Code != c.code || word(t, answer) != c.word {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	// The home's line is the home's to forget: a guest's device that says
	// its id takes nothing out, of the home's or of its own.
	if answer := a.app(http.MethodDelete, path+"/"+line, nil, anas); answer.Code != http.StatusNoContent {
		t.Fatalf("a guest's device, with the id of a line of the home's: %d", answer.Code)
	}
	if got := len(a.historyOf(a.credential, "everyone", "").Lines) + len(a.historyOf(anas, "everyone", "").Lines); got != 2 {
		t.Fatalf("after a guest's device said the id of a line of the home's: %d lines", got)
	}

	// A device that is taken back leaves no name in its lines.
	secondID, _, _ := domain.ReadCredential(second)
	if answer := a.postAs("/devices/take-back", url.Values{"id": {secondID}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatalf("taking a device back: %d %s", answer.Code, answer.Body)
	}
	gone := a.app(http.MethodGet, path, nil, a.credential)
	if got := playedOn(read[contract.History](t, gone)); got != oneFilm+" 1000 on a device that is gone" || strings.Contains(gone.Body.String(), "The other screen") || strings.Contains(gone.Body.String(), "device") {
		t.Errorf("after the device was taken back: %s", gone.Body)
	}

	// A guest past what a guest may tell is told when to forget again, and
	// the home is not kept waiting by it; asking is not counted.
	// Three were counted above: a play told, a forgetting of a profile
	// that is none of theirs, and one of a line that is.
	for i := range domain.StandingTells - 3 {
		if answer := a.app(http.MethodDelete, path, nil, anas); answer.Code != http.StatusNoContent {
			t.Fatalf("a guest's %d.: %d", i+4, answer.Code)
		}
	}
	busy := a.app(http.MethodDelete, path+"/"+line, nil, anas)
	if busy.Code != http.StatusTooManyRequests || word(t, busy) != contract.Busy || busy.Header().Get("Retry-After") == "" {
		t.Errorf("past what a guest may: %d %s %q", busy.Code, busy.Body, busy.Header().Get("Retry-After"))
	}
	if answer := a.app(http.MethodGet, path, nil, anas); answer.Code != http.StatusOK {
		t.Errorf("a guest asking, past the count: %d", answer.Code)
	}
	if answer := a.app(http.MethodDelete, path, nil, a.credential); answer.Code != http.StatusNoContent {
		t.Errorf("the home, while a guest waits: %d", answer.Code)
	}

	// A guest who is taken back takes their history along, at once.
	if answer := a.tells(a.credential, "everyone", playsAt(oneFilm, 1100)); answer.StatusCode != http.StatusNoContent {
		t.Fatal(answer.StatusCode)
	}
	if answer := a.postAs("/guests/take-back", url.Values{"id": {id}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if gone := a.app(http.MethodGet, path, nil, anas); gone.Code != http.StatusUnauthorized || word(t, gone) != contract.NotPaired {
		t.Errorf("after the guest was taken back: %d %s", gone.Code, gone.Body)
	}
	left := a.peopleFiles()
	for name := range left {
		if !strings.HasPrefix(name, "home/") {
			t.Errorf("left of a guest who was taken back: %s", name)
		}
	}
	if _, kept := left["home/"+hex.EncodeToString([]byte("everyone"))+".history.json"]; !kept {
		t.Errorf("the home's history went with a guest: %v", left)
	}
}

// The owner's pages say how many plays a profile's history has, and never
// which, when or on what: no page of theirs, and no line of the log, has a
// title's id or a line's; and a history goes with its profile.
func TestTheOwnersPagesSayHowManyPlaysAndNeverWhich(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "Maria"))
	a.keeps(anas, profileOf("everyone", "Their own"))
	a.tells(a.credential, "everyone", playsAt(oneFilm, 1000), playsAt(anotherFilm, 20), leftAt("tt0000001", 5, 0))
	a.tells(anas, "everyone", playsAt(oneFilm, 300))
	lines := a.historyOf(a.credential, "everyone", "").Lines
	page := a.get("/people", a.cookie).Body.String()
	for _, said := range []string{"3 films and episodes left or watched · 2 plays in its history", "1 film or episode left or watched · 1 play in its history", "how many plays its history has and how many titles are on its list, and never which"} {
		if !strings.Contains(page, said) {
			t.Errorf("the page does not say %q: %s", said, page)
		}
	}
	// Maria played nothing, and nothing is said of it.
	if maria := page[strings.Index(page, "Maria"):]; strings.Index(maria, "in its history") < strings.Index(maria, "Forget") {
		t.Errorf("a profile with no play is said to have some: %s", page)
	}
	for _, path := range []string{"/", "/people", "/devices", "/guests", "/guests/" + id, "/server", "/plugins", "/collection"} {
		text := a.get(path, a.cookie).Body.String()
		for _, said := range []string{oneFilm, anotherFilm, "tt0000001", lines[0].ID, lines[1].ID} {
			if strings.Contains(text, said) {
				t.Errorf("%s names %s", path, said)
			}
		}
	}
	if answer := a.app(http.MethodDelete, "/v1/profiles/everyone/history/"+lines[0].ID, nil, a.credential); answer.Code != http.StatusNoContent {
		t.Fatal(answer.Code)
	}
	if log := a.logText(); strings.Contains(log, oneFilm) || strings.Contains(log, anotherFilm) || strings.Contains(log, "/history") || strings.Contains(log, lines[0].ID) {
		t.Errorf("the log says what somebody played: %s", log)
	}
	// What is written of a play names a device by its id, and nothing by
	// a name.
	for name, text := range a.peopleFiles() {
		if strings.Contains(text, "The television") || strings.Contains(text, "Maria") || strings.Contains(text, "name") {
			t.Errorf("%s names somebody or something: %s", name, text)
		}
	}
	// Forgetting a profile takes its history.
	if answer := a.postAs("/people/forget", url.Values{"guest": {id}, "id": {"everyone"}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if answer := a.app(http.MethodDelete, "/v1/profiles/everyone", nil, a.credential); answer.Code != http.StatusNoContent {
		t.Fatal(answer.Code)
	}
	if left := a.peopleFiles(); len(left) != 0 {
		t.Errorf("left of profiles that went: %v", left)
	}
	if after := a.get("/people", a.cookie).Body.String(); strings.Contains(after, "in its history") {
		t.Errorf("the page after: %s", after)
	}
}
