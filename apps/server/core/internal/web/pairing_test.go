package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
	"ecran.live/server/internal/web"
)

const (
	code      = "48291357"
	otherCode = "48291358"
)

// app is a request as an app sends it: JSON, a credential when it has one,
// and nothing a browser would add.
func (b *bench) app(method, path string, message any, credential string) *httptest.ResponseRecorder {
	b.t.Helper()
	a := ask{method: method, path: path, bare: true, headers: map[string]string{}}
	if message != nil {
		body, err := json.Marshal(message)
		if err != nil {
			b.t.Fatal(err)
		}
		a.body = string(body)
		a.headers["Content-Type"] = "application/json"
	}
	if credential != "" {
		a.headers["Authorization"] = "Bearer " + credential
	}
	return b.do(a)
}

func read[T any](t *testing.T, answer *httptest.ResponseRecorder) T {
	t.Helper()
	var value T
	if answer.Header().Get("Content-Type") != "application/json" {
		t.Fatalf("%d %s: %s", answer.Code, answer.Header().Get("Content-Type"), answer.Body)
	}
	if err := json.Unmarshal(answer.Body.Bytes(), &value, json.RejectUnknownMembers(true)); err != nil {
		t.Fatalf("%s: %v", answer.Body, err)
	}
	return value
}

func word(t *testing.T, answer *httptest.ResponseRecorder) string {
	t.Helper()
	return read[contract.Failure](t, answer).Error.Word
}

// asks is a device asking over HTTP, and whether the server's proof was the
// one due.
func (b *bench) asks(device *doubles.Device) (answered, proved bool) {
	b.t.Helper()
	answer := b.app(http.MethodPost, "/v1/pairing", contract.PairingAsk{Session: device.Session, Message: device.Asked}, "")
	if answer.Code != http.StatusOK {
		b.t.Fatalf("asking: %d %s", answer.Code, answer.Body)
	}
	said := read[contract.PairingAnswer](b.t, answer)
	if said.State == contract.Waiting {
		if said.Message != nil || said.Proof != nil {
			b.t.Fatalf("waiting, with more: %s", answer.Body)
		}
		return false, false
	}
	return true, device.Hear(said.Message, said.Proof)
}

// proves is a device sending its proof and its name over HTTP.
func (b *bench) proves(device *doubles.Device, name string) *httptest.ResponseRecorder {
	b.t.Helper()
	said, _ := json.Marshal(contract.Introduction{Name: name, Platform: "tvos"})
	return b.app(http.MethodPost, "/v1/pairing/proof", contract.PairingProof{
		Session: device.Session, Proof: device.Shared.DeviceProof(), Sealed: device.Shared.SealByDevice(said)}, "")
}

func (b *bench) types(cookie *http.Cookie, typed string) *httptest.ResponseRecorder {
	b.t.Helper()
	return b.postAs("/devices/pair", url.Values{"code": {typed}}, cookie)
}

// paired is a device that went the whole way over HTTP, and what it was
// handed.
func (b *bench) paired(cookie *http.Cookie, shown, name string) contract.Handover {
	b.t.Helper()
	device := doubles.NewDevice(shown)
	if answer := b.types(cookie, shown); answer.Code != http.StatusSeeOther {
		b.t.Fatalf("typing the code: %d %s", answer.Code, answer.Body)
	}
	if answered, proved := b.asks(device); !answered || !proved {
		b.t.Fatalf("answered %v, proved %v", answered, proved)
	}
	answer := b.proves(device, name)
	if answer.Code != http.StatusOK {
		b.t.Fatalf("the proof: %d %s", answer.Code, answer.Body)
	}
	handed, err := device.Shared.OpenFromServer(read[contract.PairingDone](b.t, answer).Sealed)
	if err != nil {
		b.t.Fatal(err)
	}
	var handover contract.Handover
	if err := json.Unmarshal(handed, &handover, json.RejectUnknownMembers(true)); err != nil {
		b.t.Fatal(err)
	}
	return handover
}

func TestADeviceIsPairedByTheCodeItsOwnerTypes(t *testing.T) {
	b, cookie := owned(t)
	device := doubles.NewDevice(code)
	before := b.recordsFile()
	for range 20 {
		if answered, _ := b.asks(device); answered {
			t.Fatal("a device was answered before any code was typed")
		}
	}
	if b.recordsFile() != before {
		t.Fatal("a device that asks changed the records")
	}
	page := b.get("/devices/pair", cookie)
	if title(page) != "Pair a device" || strings.Contains(page.Body.String(), "http-equiv") {
		t.Fatalf("the page before a code: %q", title(page))
	}
	typed := b.types(cookie, "4829 1357")
	if typed.Code != http.StatusSeeOther || typed.Header().Get("Location") != "/devices/pair" {
		t.Fatalf("typing the code: %d to %q", typed.Code, typed.Header().Get("Location"))
	}
	page = b.get("/devices/pair", cookie)
	if !strings.Contains(page.Body.String(), "Waiting for the device") || !strings.Contains(page.Body.String(), `<meta http-equiv="refresh" content="2">`) {
		t.Fatalf("the page while the code stands: %s", page.Body)
	}
	if answered, proved := b.asks(device); !answered || !proved {
		t.Fatalf("answered %v, the server's proof %v", answered, proved)
	}
	if b.recordsFile() != before {
		t.Fatal("the records changed before the device proved itself")
	}
	answer := b.proves(device, "The television")
	if answer.Code != http.StatusOK {
		t.Fatalf("the proof: %d %s", answer.Code, answer.Body)
	}
	handed, err := device.Shared.OpenFromServer(read[contract.PairingDone](t, answer).Sealed)
	if err != nil {
		t.Fatal(err)
	}
	var handover contract.Handover
	if err := json.Unmarshal(handed, &handover, json.RejectUnknownMembers(true)); err != nil {
		t.Fatal(err)
	}
	if strings.Contains(answer.Body.String(), handover.Credential) {
		t.Fatal("the credential went in the clear")
	}
	_, secret, _ := strings.Cut(handover.Credential, ".")
	if kept := b.recordsFile(); !strings.Contains(kept, `"name": "The television"`) || strings.Contains(kept, secret) || strings.Contains(kept, code) {
		t.Fatalf("the records: %s", kept)
	}
	who := b.app(http.MethodGet, "/v1/device", nil, handover.Credential)
	if who.Code != http.StatusOK {
		t.Fatalf("the credential: %d %s", who.Code, who.Body)
	}
	if got := read[contract.Device](t, who); got.Name != "The television" || got.Platform != "tvos" || !got.Since.Equal(b.clock.Now()) {
		t.Fatalf("%+v", got)
	}
	page = b.get("/devices/pair", cookie)
	if !strings.Contains(page.Body.String(), "Paired: <strong>The television</strong>") || strings.Contains(page.Body.String(), "http-equiv") {
		t.Fatalf("the page after the pairing: %s", page.Body)
	}
	list := b.get("/devices", cookie).Body.String()
	if !strings.Contains(list, "The television") || !strings.Contains(list, `paired <time datetime="2030-01-01T12:00:00Z">today</time>`) || !strings.Contains(list, `used <time datetime="2030-01-01">today</time>`) {
		t.Fatalf("the list: %s", list)
	}
	// No step of it handed anybody a cookie.
	for _, a := range []*httptest.ResponseRecorder{answer, who} {
		if len(a.Result().Cookies()) != 0 {
			t.Fatal("an app was handed a cookie")
		}
	}
}

// T3: with another code typed, the device sees that the server does not
// hold its code, the server takes no proof of the device's, and the page
// says that no device showed the code.
func TestAnotherCodePairsNothing(t *testing.T) {
	b, cookie := owned(t)
	device := doubles.NewDevice(code)
	before := b.recordsFile()
	b.types(cookie, otherCode)
	answered, proved := b.asks(device)
	if !answered || proved {
		t.Fatalf("answered %v, and the server's proof passed: %v", answered, proved)
	}
	refusal := b.proves(device, "A device")
	if refusal.Code != http.StatusForbidden || word(t, refusal) != contract.Refused {
		t.Fatalf("the device's proof under another code: %d %s", refusal.Code, refusal.Body)
	}
	// What is refused looks the same whatever was wrong with it.
	unknown := b.proves(doubles.NewDeviceHeard(otherCode), "A device")
	if unknown.Code != refusal.Code || unknown.Body.String() != refusal.Body.String() {
		t.Fatalf("a session never answered: %d %s", unknown.Code, unknown.Body)
	}
	if b.recordsFile() != before {
		t.Fatal("the records changed")
	}
	b.clock.Advance(domain.TypedCodeLife)
	if page := b.get("/devices/pair", cookie).Body.String(); !strings.Contains(page, "No device showed that code") || strings.Contains(page, "http-equiv") {
		t.Fatalf("the page after the code's moment: %s", page)
	}
}

func TestTypingACodeAsksForThePasswordAgain(t *testing.T) {
	b, cookie := owned(t)
	device := doubles.NewDevice(code)
	b.clock.Advance(domain.AskedLife)
	page := b.get("/devices/pair", cookie)
	if page.Code != http.StatusSeeOther || page.Header().Get("Location") != "/confirm?then=%2Fdevices%2Fpair" {
		t.Fatalf("the page: %d to %q", page.Code, page.Header().Get("Location"))
	}
	if answer := b.types(cookie, code); answer.Code != http.StatusForbidden {
		t.Fatalf("a code typed long after the password: %d", answer.Code)
	}
	if answer := b.types(nil, code); answer.Code != http.StatusForbidden {
		t.Fatalf("a code typed by nobody: %d", answer.Code)
	}
	if answered, _ := b.asks(device); answered {
		t.Fatal("a code that was refused answered a device")
	}
	again := b.postAs("/confirm", url.Values{"password": {password}, "then": {"/devices/pair"}}, cookie)
	if again.Code != http.StatusSeeOther || again.Header().Get("Location") != "/devices/pair" {
		t.Fatalf("the password given again: %d to %q", again.Code, again.Header().Get("Location"))
	}
	if answer := b.types(cookie, code); answer.Code != http.StatusSeeOther {
		t.Fatalf("the code after the password: %d", answer.Code)
	}
	if answered, proved := b.asks(device); !answered || !proved {
		t.Fatal("the device was not answered")
	}
}

func TestWhatIsNotACodeIsSaidSo(t *testing.T) {
	b, cookie := owned(t)
	b.types(cookie, code)
	answer := b.types(cookie, "1234")
	page := answer.Body.String()
	if answer.Code != http.StatusBadRequest || !strings.Contains(page, `role="alert"`) || strings.Contains(page, "http-equiv") || strings.Contains(page, "Waiting") {
		t.Fatalf("%d %s", answer.Code, page)
	}
}

// The code is a secret for as long as it stands: no page shows it again.
func TestNoPageShowsTheCode(t *testing.T) {
	b, cookie := owned(t)
	b.types(cookie, "4829 1357")
	for _, path := range []string{"/devices/pair", "/devices", "/"} {
		// The first page names the folder of the records, which a test's
		// own folder numbers by chance: that number is no code.
		page := strings.ReplaceAll(b.get(path, cookie).Body.String(), b.dir, "")
		for _, shown := range []string{"48291357", "4829 1357", "4829", "1357"} {
			if strings.Contains(page, shown) {
				t.Errorf("%s shows %q", path, shown)
			}
		}
	}
}

// T4: a device's route is opened by a device's credential, in its header,
// and by nothing else: not the owner's sign-in, not a credential in the
// address.
func TestADevicesRouteAsksForItsCredential(t *testing.T) {
	b, cookie := owned(t)
	handover := b.paired(cookie, code, "A device")
	id, secret, _ := strings.Cut(handover.Credential, ".")
	for name, a := range map[string]ask{
		"nothing":                         {},
		"the owner's sign-in":             {cookie: cookie},
		"the credential as a cookie":      {cookie: &http.Cookie{Name: "ecran", Value: handover.Credential}},
		"the credential in the address":   {path: "/v1/device?credential=" + handover.Credential},
		"the credential as access_token":  {path: "/v1/device?access_token=" + handover.Credential},
		"the credential without its word": {headers: map[string]string{"Authorization": handover.Credential}},
		"the credential as a password":    {headers: map[string]string{"Authorization": "Basic " + handover.Credential}},
		"the id alone":                    {headers: map[string]string{"Authorization": "Bearer " + id}},
		"another secret":                  {headers: map[string]string{"Authorization": "Bearer " + id + "." + strings.Repeat("A", len(secret))}},
		"a credential without end":        {headers: map[string]string{"Authorization": "Bearer " + strings.Repeat("A", 4096)}},
	} {
		a.method, a.bare = http.MethodGet, true
		if a.path == "" {
			a.path = "/v1/device"
		}
		answer := b.do(a)
		if answer.Code != http.StatusUnauthorized || word(t, answer) != contract.NotPaired || answer.Header().Get("WWW-Authenticate") != "Bearer" {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	if answer := b.app(http.MethodGet, "/v1/device", nil, handover.Credential); answer.Code != http.StatusOK {
		t.Fatalf("the credential in its header: %d", answer.Code)
	}
	// The word before it is taken in any case, as the header's own rules say.
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/device", bare: true, headers: map[string]string{"Authorization": "bearer " + handover.Credential}}); answer.Code != http.StatusOK {
		t.Fatalf("the word in small letters: %d", answer.Code)
	}
}

// T4: a device lists and plays and changes nothing: its credential opens
// no route of the owner's, however it is sent.
func TestADevicesCredentialOpensNothingOfTheOwners(t *testing.T) {
	b, cookie := owned(t)
	handover := b.paired(cookie, code, "A device")
	before := b.recordsFile()
	tried := 0
	for _, route := range b.server.Routes() {
		if route.Door != web.TheOwner && route.Door != web.TheOwnerJustAsked {
			continue
		}
		for name, a := range map[string]ask{
			"in its header": {headers: map[string]string{"Authorization": "Bearer " + handover.Credential}},
			"as the cookie": {cookie: &http.Cookie{Name: "ecran", Value: handover.Credential}},
		} {
			tried++
			a.method, a.path = route.Method, path(route)
			a.form = url.Values{"password": {password}, "again": {password}, "code": {otherCode}, "id": {strings.Split(handover.Credential, ".")[0]}}
			answer := b.do(a)
			if route.Method == http.MethodGet && answer.Code != http.StatusSeeOther || route.Method != http.MethodGet && answer.Code != http.StatusForbidden {
				t.Errorf("%s %s with a device's credential %s: %d", route.Method, route.Path, name, answer.Code)
			}
		}
	}
	if tried < 8 || b.recordsFile() != before {
		t.Fatalf("%d tries; the records changed: %v", tried, b.recordsFile() != before)
	}
	if answer := b.app(http.MethodGet, "/v1/device", nil, handover.Credential); answer.Code != http.StatusOK {
		t.Fatalf("the device after all that: %d", answer.Code)
	}
}

// T4: taken back, a device is refused at its next request.
func TestADeviceTakenBackIsRefusedAtOnce(t *testing.T) {
	b, cookie := owned(t)
	first := b.paired(cookie, code, "The first")
	second := b.paired(cookie, otherCode, "The second")
	id, _, _ := strings.Cut(first.Credential, ".")
	if answer := b.postAs("/devices/take-back", url.Values{"id": {id}}, nil); answer.Code != http.StatusForbidden {
		t.Fatalf("taken back by nobody: %d", answer.Code)
	}
	if answer := b.app(http.MethodGet, "/v1/device", nil, first.Credential); answer.Code != http.StatusOK {
		t.Fatalf("before: %d", answer.Code)
	}
	answer := b.postAs("/devices/take-back", url.Values{"id": {id}}, cookie)
	if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/devices" {
		t.Fatalf("taking back: %d", answer.Code)
	}
	if answer := b.app(http.MethodGet, "/v1/device", nil, first.Credential); answer.Code != http.StatusUnauthorized || word(t, answer) != contract.NotPaired {
		t.Fatalf("the device taken back: %d %s", answer.Code, answer.Body)
	}
	if answer := b.app(http.MethodGet, "/v1/device", nil, second.Credential); answer.Code != http.StatusOK {
		t.Fatalf("the other device: %d", answer.Code)
	}
	list := b.get("/devices", cookie).Body.String()
	if strings.Contains(list, "The first") || !strings.Contains(list, "The second") || strings.Contains(b.recordsFile(), id) {
		t.Fatalf("the list after: %s", list)
	}
	if answer := b.postAs("/devices/take-back", url.Values{"id": {id}}, cookie); answer.Code != http.StatusNotFound {
		t.Fatalf("taking back twice: %d", answer.Code)
	}
	// A server started again on the same records refuses it still.
	again := start(t, copyOf(t, b.dir), "")
	if answer := again.app(http.MethodGet, "/v1/device", nil, first.Credential); answer.Code != http.StatusUnauthorized {
		t.Fatalf("after a start: %d", answer.Code)
	}
	if answer := again.app(http.MethodGet, "/v1/device", nil, second.Credential); answer.Code != http.StatusOK {
		t.Fatalf("the other device after a start: %d", answer.Code)
	}
}

// The one thing a device's request leaves behind is the day it was made.
func TestADevicesRequestNotesTheDayAndNothingElse(t *testing.T) {
	b, cookie := owned(t)
	handover := b.paired(cookie, code, "A device")
	fresh := b.recordsFile()
	if strings.Contains(fresh, `"used"`) {
		t.Fatalf("used before its first request: %s", fresh)
	}
	b.app(http.MethodGet, "/v1/device", nil, handover.Credential)
	noted := b.recordsFile()
	if noted != strings.Replace(fresh, `"since": "2030-01-01T12:00:00Z"`+"\n    }", `"since": "2030-01-01T12:00:00Z",`+"\n      \"used\": \"2030-01-01\"\n    }", 1) {
		t.Fatalf("after the first request:\n%s\nbefore it:\n%s", noted, fresh)
	}
	for range 5 {
		b.app(http.MethodGet, "/v1/device", nil, handover.Credential)
	}
	if b.recordsFile() != noted {
		t.Fatal("a later request of the same day changed the records")
	}
}

// T6: a pairing's steps are an app's, and are read only as JSON: what a
// page in a browser can send to another site without asking first (a form,
// plain text) is not read.
func TestAPairingsStepIsReadOnlyAsJSON(t *testing.T) {
	b, cookie := owned(t)
	b.types(cookie, code)
	device := doubles.NewDevice(code)
	message, _ := json.Marshal(contract.PairingAsk{Session: device.Session, Message: device.Asked})
	for _, kind := range []string{"", "text/plain", "application/x-www-form-urlencoded", "multipart/form-data; boundary=x", "application/jsonx"} {
		for _, path := range []string{"/v1/pairing", "/v1/pairing/proof"} {
			headers := map[string]string{"Sec-Fetch-Site": "cross-site", "Origin": "https://elsewhere.example"}
			if kind != "" {
				headers["Content-Type"] = kind
			}
			answer := b.do(ask{method: http.MethodPost, path: path, body: string(message), bare: true, headers: headers, cookie: cookie})
			if answer.Code != http.StatusUnsupportedMediaType || word(t, answer) != contract.Refused {
				t.Errorf("%s as %q: %d", path, kind, answer.Code)
			}
		}
	}
	// None of them used up an answer: the device is answered.
	if answered, proved := b.asks(device); !answered || !proved {
		t.Fatal("the device was not answered")
	}
	// The server answers no asking-first: there is nothing at OPTIONS.
	if answer := b.do(ask{method: http.MethodOptions, path: "/v1/pairing", bare: true, headers: map[string]string{"Origin": "https://elsewhere.example", "Access-Control-Request-Method": "POST"}}); answer.Code != http.StatusNotFound || answer.Header().Get("Access-Control-Allow-Origin") != "" {
		t.Fatalf("asked first: %d", answer.Code)
	}
}

// T2: what an app sends has an end, and what is not a message is refused
// before anything is done with it.
func TestAnAppsMessageHasAnEndAndAForm(t *testing.T) {
	b, cookie := owned(t)
	b.types(cookie, code)
	device := doubles.NewDevice(code)
	send := func(path, body string) *httptest.ResponseRecorder {
		return b.do(ask{method: http.MethodPost, path: path, body: body, bare: true, headers: map[string]string{"Content-Type": "application/json"}})
	}
	session, _ := contract.Bytes(device.Session).MarshalText()
	asked, _ := contract.Bytes(device.Asked).MarshalText()
	long := send("/v1/pairing", `{"session":"`+string(session)+`","message":"`+string(asked)+`","more":"`+strings.Repeat("a", 8<<10)+`"}`)
	if long.Code != http.StatusRequestEntityTooLarge || word(t, long) != contract.Refused {
		t.Fatalf("a message without end: %d", long.Code)
	}
	for name, body := range map[string]string{
		"nothing":                         ``,
		"not JSON":                        `session=1`,
		"a list":                          `[]`,
		"no message":                      `{"session":"` + string(session) + `"}`,
		"a session in hex":                `{"session":"000102030405060708090a0b0c0d0e0f","message":"` + string(asked) + `"}`,
		"a message with padding":          `{"session":"` + string(session) + `","message":"` + string(asked) + `="}`,
		"a message cut short":             `{"session":"` + string(session) + `","message":"` + string(asked[:42]) + `"}`,
		"a message in the other alphabet": `{"session":"` + string(session) + `","message":"` + strings.Repeat("+", 43) + `"}`,
		"a number for a message":          `{"session":"` + string(session) + `","message":7}`,
		"a point of low order":            `{"session":"` + string(session) + `","message":"` + strings.Repeat("A", 43) + `"}`,
	} {
		if answer := send("/v1/pairing", body); answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("%s: %d %s", name, answer.Code, answer.Body)
		}
	}
	for name, body := range map[string]string{
		"nothing":              ``,
		"not JSON":             `session=1`,
		"a list":               `[]`,
		"a proof with padding": `{"session":"` + string(session) + `","proof":"AAAA==","sealed":"AAAA"}`,
		"a number for a proof": `{"session":"` + string(session) + `","proof":7,"sealed":"AAAA"}`,
		"something not sealed": `{"session":"` + string(session) + `","proof":"AAAA","sealed":{"name":"A device"}}`,
	} {
		if answer := send("/v1/pairing/proof", body); answer.Code != http.StatusBadRequest || word(t, answer) != contract.Refused {
			t.Errorf("a proof: %s: %d %s", name, answer.Code, answer.Body)
		}
	}
	// A member the server does not know is passed over: the contract grows.
	more := send("/v1/pairing", `{"session":"`+string(session)+`","message":"`+string(asked)+`","new":true}`)
	if more.Code != http.StatusOK || read[contract.PairingAnswer](t, more).State != contract.Answered {
		t.Fatalf("a member not known: %d %s", more.Code, more.Body)
	}
}

// T11's first case: a name a device gave is drawn as text.
func TestADevicesNameIsDrawnAsText(t *testing.T) {
	b, cookie := owned(t)
	b.paired(cookie, code, `<script>alert(1)</script><img src=x>`)
	for _, path := range []string{"/devices", "/devices/pair"} {
		page := b.get(path, cookie).Body.String()
		if strings.Contains(page, "<script>") || strings.Contains(page, "<img") || !strings.Contains(page, "&lt;script&gt;") {
			t.Errorf("%s: %s", path, page)
		}
	}
}
