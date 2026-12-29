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

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What is feared of the profiles, over HTTP: a guest's device is shown the
// home's people or writes among them; what a device says is kept without
// being held; a name a device chose is drawn on the owner's page as more
// than text; the owner's page says more of a person than who they are.

func profileOf(id, name string) contract.Profile {
	colour := 1
	return contract.Profile{ID: id, Name: name, Colour: &colour}
}

func (b *bench) keeps(credential string, profile contract.Profile) *http.Response {
	b.t.Helper()
	return b.app(http.MethodPut, "/v1/profiles/"+profile.ID, profile, credential).Result()
}

// shown are the names of the profiles a device is shown, in their order.
func (b *bench) shown(credential string) string {
	b.t.Helper()
	answer := b.app(http.MethodGet, "/v1/profiles", nil, credential)
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the profiles: %d %s", answer.Code, answer.Body)
	}
	var names []string
	for _, profile := range read[contract.Profiles](b.t, answer).Profiles {
		names = append(names, profile.Name)
	}
	return strings.Join(names, ",")
}

// guestOf is a guest with one device, which sees one plugin: the guest's
// id and the device's credential.
func (a *asking) guestOf(name, shown string) (string, string) {
	a.t.Helper()
	id := a.letsIn(a.cookie, url.Values{"name": {name}, "plugin": {"media"}})
	return id, a.joins(a.links(a.cookie, id), shown)
}

func TestTheProfilesAreTheContracts(t *testing.T) {
	lists := held[contract.Profiles](t, "profiles")
	held[contract.Profile](t, "profile")
	devices := held[contract.Device](t, "device")
	has := func(shapes []any, answer []byte) bool {
		var value any
		if err := json.Unmarshal(answer, &value); err != nil {
			t.Fatal(err)
		}
		return slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}
	a := hosting(t, "media")
	if nobody := a.app(http.MethodGet, "/v1/profiles", nil, a.credential); nobody.Code != http.StatusOK || strings.TrimSpace(nobody.Body.String()) != `{"profiles":[]}` {
		t.Fatalf("nobody yet: %d %s", nobody.Code, nobody.Body)
	}
	// Every good example of a profile is one a device may say, as it is
	// written; and the list is then a good example's shape.
	for _, name := range examples(t, "profile", "good") {
		var profile contract.Profile
		if err := readJSON(t, name, &profile); err != nil {
			t.Fatal(err)
		}
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		answer := a.do(ask{method: http.MethodPut, path: "/v1/profiles/" + profile.ID, bare: true, body: string(body),
			headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}})
		if answer.Code != http.StatusNoContent || answer.Body.Len() != 0 {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	kept := a.app(http.MethodGet, "/v1/profiles", nil, a.credential)
	if !has(lists, kept.Body.Bytes()) || !strings.Contains(kept.Body.String(), `"picture":"fox"`) {
		t.Errorf("the list: %s has the shape of no good example", kept.Body)
	}
	// And every bad one is refused, whatever its address says, and nothing
	// of it is kept.
	before := a.recordsFile()
	for _, name := range examples(t, "profile", "bad") {
		var profile struct {
			ID string `json:"id"`
		}
		readJSON(t, name, &profile)
		body, _ := os.ReadFile(filepath.Join(contractDir, name))
		for _, id := range []string{profile.ID, "everyone", "another"} {
			if id == "" || strings.Contains(id, "/") {
				continue
			}
			answer := a.do(ask{method: http.MethodPut, path: "/v1/profiles/" + id, bare: true, body: string(body),
				headers: map[string]string{"Content-Type": "application/json", "Authorization": "Bearer " + a.credential}})
			if answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
				t.Errorf("%s at %s: %d %s", name, id, answer.Code, answer.Body)
			}
		}
	}
	if a.recordsFile() != before {
		t.Error("a profile that was refused changed the records")
	}

	// A device is told whether it is a guest's, and one of the home's own is
	// told nothing of it.
	_, theirs := a.guestOf("Ana", otherCode)
	own, guests := a.app(http.MethodGet, "/v1/device", nil, a.credential), a.app(http.MethodGet, "/v1/device", nil, theirs)
	if !has(devices, own.Body.Bytes()) || strings.Contains(own.Body.String(), "guest") {
		t.Errorf("a device of the home's: %s", own.Body)
	}
	if !has(devices, guests.Body.Bytes()) || !read[contract.Device](t, guests).Guest {
		t.Errorf("a guest's device: %s", guests.Body)
	}
}

// A device is shown the profiles of whose it is and no others, and what it
// says and takes out is among those: every device calls its first profile
// by the same id.
func TestADeviceIsShownTheProfilesOfWhoseItIsAlone(t *testing.T) {
	a := hosting(t, "media")
	_, anas := a.guestOf("Ana", otherCode)
	for _, c := range []struct {
		credential string
		profile    contract.Profile
	}{{a.credential, profileOf("everyone", "The home")}, {a.credential, profileOf("second", "Maria")}, {anas, profileOf("everyone", "Ana's")}} {
		if answer := a.keeps(c.credential, c.profile); answer.StatusCode != http.StatusNoContent {
			t.Fatalf("%+v: %d", c.profile, answer.StatusCode)
		}
	}
	if got := a.shown(a.credential) + "/" + a.shown(anas); got != "The home,Maria/Ana's" {
		t.Fatalf("shown: %s", got)
	}
	// The guest's device names the home's second profile, to change it and
	// to take it out: it makes and removes one of its own.
	if answer := a.keeps(anas, profileOf("second", "Maria")); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("a name the home has, under a guest: %d", answer.StatusCode)
	}
	for _, id := range []string{"second", "everyone", "nobody"} {
		if answer := a.app(http.MethodDelete, "/v1/profiles/"+id, nil, anas); answer.Code != http.StatusNoContent {
			t.Fatalf("taking %s out: %d %s", id, answer.Code, answer.Body)
		}
	}
	if got := a.shown(a.credential) + "/" + a.shown(anas); got != "The home,Maria/" {
		t.Fatalf("after a guest's changes: %s", got)
	}
}

// What a device says of a profile is answered in the contract's words.
func TestAChangeToAProfileIsAnsweredInTheContractsWords(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	said := func(credential string, at string, profile contract.Profile, more ask) (int, string) {
		t.Helper()
		answer := a.app(http.MethodPut, "/v1/profiles/"+at, profile, credential)
		if more.method != "" {
			answer = a.do(more)
		}
		return answer.Code, word(t, answer)
	}
	for i := range domain.ProfilesMost {
		if answer := a.keeps(a.credential, profileOf(fmt.Sprint("p", i), fmt.Sprint("Person ", i))); answer.StatusCode != http.StatusNoContent {
			t.Fatal(answer.StatusCode)
		}
	}
	for name, c := range map[string]struct {
		code int
		word string
		got  func() (int, string)
	}{
		"another's id in the address": {http.StatusBadRequest, contract.Refused, func() (int, string) { return said(a.credential, "p1", profileOf("p0", "Person 0"), ask{}) }},
		"another's name":              {http.StatusConflict, contract.Taken, func() (int, string) { return said(a.credential, "p0", profileOf("p0", "PERSON 1"), ask{}) }},
		"one more than a home has":    {http.StatusConflict, contract.Full, func() (int, string) { return said(a.credential, "p9", profileOf("p9", "One more"), ask{}) }},
		"no credential":               {http.StatusUnauthorized, contract.NotPaired, func() (int, string) { return said("", "p0", profileOf("p0", "Person 0"), ask{}) }},
		"a credential made up": {http.StatusUnauthorized, contract.NotPaired, func() (int, string) {
			return said(strings.Repeat("A", 22)+"."+strings.Repeat("A", 43), "p0", profileOf("p0", "Person 0"), ask{})
		}},
		"over plain HTTP": {http.StatusForbidden, contract.NotEncrypted, func() (int, string) {
			return said("", "", contract.Profile{}, ask{method: http.MethodGet, path: "/v1/profiles", bare: true, plain: true, headers: map[string]string{"Authorization": "Bearer " + a.credential}})
		}},
		"what is not JSON": {http.StatusUnsupportedMediaType, contract.Refused, func() (int, string) {
			return said("", "", contract.Profile{}, ask{method: http.MethodPut, path: "/v1/profiles/p0", bare: true, body: "id=p0&name=Ana&colour=1",
				headers: map[string]string{"Content-Type": "application/x-www-form-urlencoded", "Authorization": "Bearer " + a.credential}})
		}},
	} {
		if code, word := c.got(); code != c.code || word != c.word {
			t.Errorf("%s: %d %s", name, code, word)
		}
	}

	// A guest past what a guest may change is told when to ask again, and
	// the home is not kept waiting by it.
	for i := range domain.ProfileChanges {
		if answer := a.keeps(anas, profileOf("everyone", fmt.Sprint("Name ", i))); answer.StatusCode != http.StatusNoContent {
			t.Fatalf("a guest's %d.: %d", i, answer.StatusCode)
		}
	}
	for _, method := range []string{http.MethodPut, http.MethodDelete} {
		var message any
		if method == http.MethodPut {
			message = profileOf("everyone", "One more")
		}
		busy := a.app(method, "/v1/profiles/everyone", message, anas)
		if busy.Code != http.StatusTooManyRequests || word(t, busy) != contract.Busy || busy.Header().Get("Retry-After") == "" {
			t.Errorf("%s past what a guest may: %d %s %q", method, busy.Code, busy.Body, busy.Header().Get("Retry-After"))
		}
	}
	if answer := a.keeps(a.credential, profileOf("p0", "The home still")); answer.StatusCode != http.StatusNoContent {
		t.Errorf("the home, while a guest waits: %d", answer.StatusCode)
	}
	// A guest who was taken back is nobody.
	if answer := a.postAs("/guests/take-back", url.Values{"id": {id}}, a.cookie); answer.Code != http.StatusSeeOther {
		t.Fatal(answer.Code)
	}
	if gone := a.app(http.MethodGet, "/v1/profiles", nil, anas); gone.Code != http.StatusUnauthorized || word(t, gone) != contract.NotPaired {
		t.Errorf("after the guest was taken back: %d %s", gone.Code, gone.Body)
	}
}

// The owner's page says who is kept, under whose they are, and forgets one;
// a name is a device's own word and is drawn as text.
func TestTheOwnersPageSaysWhoIsKeptAndForgetsOne(t *testing.T) {
	a := hosting(t, "media")
	id, anas := a.guestOf("Ana", otherCode)
	empty := a.get("/people", a.cookie)
	if empty.Code != http.StatusOK || !strings.Contains(empty.Body.String(), "Nobody is kept yet.") || !strings.Contains(empty.Body.String(), `<a href="/people" aria-current="page">`) {
		t.Fatalf("with nobody kept: %d %s", empty.Code, empty.Body)
	}
	a.keeps(a.credential, profileOf("everyone", "The home"))
	a.keeps(a.credential, profileOf("second", "<b>Maria</b>"))
	a.keeps(anas, profileOf("everyone", "Their own"))
	page := a.get("/people", a.cookie).Body.String()
	home, theirs := strings.Index(page, "At home"), strings.Index(page, `Under <a href="/guests/`+id+`">Ana</a>, your guest`)
	if home < 0 || theirs < home || strings.Index(page, "The home") < home || strings.Index(page, "The home") > theirs || strings.Index(page, "Their own") < theirs {
		t.Fatalf("who is under whom: %s", page)
	}
	if strings.Contains(page, "<b>Maria") || !strings.Contains(page, "&lt;b&gt;Maria&lt;/b&gt;") {
		t.Fatalf("a name is drawn as more than text: %s", page)
	}
	// Forgetting wants a sign-in, and takes one out under whose it is.
	forget := url.Values{"guest": {id}, "id": {"everyone"}}
	if answer := a.post("/people/forget", forget); answer.Code != http.StatusForbidden {
		t.Errorf("forgetting without a sign-in: %d", answer.Code)
	}
	if a.shown(anas) != "Their own" {
		t.Fatal("a profile was forgotten without a sign-in")
	}
	if answer := a.postAs("/people/forget", forget, a.cookie); answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/people" {
		t.Fatalf("forgetting: %d %s", answer.Code, answer.Body)
	}
	if got := a.shown(a.credential) + "/" + a.shown(anas); got != "The home,<b>Maria</b>/" {
		t.Fatalf("after one was forgotten: %s", got)
	}
	if twice := a.postAs("/people/forget", forget, a.cookie); twice.Code != http.StatusNotFound || !strings.Contains(twice.Body.String(), "There is no such profile.") {
		t.Errorf("twice: %d %s", twice.Code, twice.Body)
	}
	if after := a.get("/people", a.cookie).Body.String(); strings.Contains(after, "Their own") || strings.Contains(after, "your guest") {
		t.Errorf("the page after: %s", after)
	}
}

// A guest is told what the server keeps of them before they type anything:
// on the page their link opens.
func TestAGuestIsToldWhatIsKeptOfThemBeforeTheyJoin(t *testing.T) {
	a := hosting(t, "media")
	link := a.links(a.cookie, a.letsIn(a.cookie, url.Values{"plugin": {"media"}}))
	page := a.opens(link).Body.String()
	told, form := strings.Index(page, "This server keeps the names of the profiles made on your devices, and for each what it watched, where it stopped, a list of what was played, when and on which of your devices, what is on its list, and the sound and the subtitles it chose. Its owner's pages show the names and how many titles and plays, never which. The server's own files hold them unencrypted."), strings.Index(page, "<form")
	if told < 0 || form < told {
		t.Fatalf("the link's page: %s", page)
	}
}
