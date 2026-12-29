package web_test

import (
	json "encoding/json/v2"
	"net/http"
	"net/http/httptest"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// T1, from an app: a server that nobody owns is reached by whoever read its
// word, without the word or a password crossing the network in the clear.
// The app is paired as the first device and is no owner; nobody who does
// not hold the word is.

const firstStartAt = "/v1/first-start"

// stands is what a server says to an app of its first start.
func (b *bench) stands() string {
	b.t.Helper()
	answer := b.app(http.MethodGet, firstStartAt, nil, "")
	if answer.Code != http.StatusOK {
		b.t.Fatalf("where the first start stands: %d %s", answer.Code, answer.Body)
	}
	return read[contract.FirstStart](b.t, answer).State
}

// asksFirst is an app asking with the word it was typed, and whether the
// server's proof was the one due.
func (b *bench) asksFirst(device *doubles.Device) (status int, proved bool) {
	b.t.Helper()
	answer := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: device.Asked}, "")
	if answer.Code != http.StatusOK {
		if word(b.t, answer) != contract.Refused {
			b.t.Fatalf("asking: %d %s", answer.Code, answer.Body)
		}
		return answer.Code, false
	}
	said := read[contract.PairingAnswer](b.t, answer)
	if said.State != contract.Answered {
		b.t.Fatalf("a first start answered %q", said.State)
	}
	return answer.Code, device.Hear(said.Message, said.Proof)
}

// provesFirst is an app sending its proof and its name.
func (b *bench) provesFirst(device *doubles.Device, name string) *httptest.ResponseRecorder {
	b.t.Helper()
	said, _ := json.Marshal(contract.Introduction{Name: name, Platform: "macos"})
	return b.app(http.MethodPost, firstStartAt+"/proof", contract.PairingProof{
		Session: device.Session, Proof: device.Shared.DeviceProof(), Sealed: device.Shared.SealByDevice(said),
	}, "")
}

// handed opens what a proof was answered with.
func handed(t *testing.T, device *doubles.Device, answer *httptest.ResponseRecorder) contract.Handover {
	t.Helper()
	if answer.Code != http.StatusOK {
		t.Fatalf("the proof: %d %s", answer.Code, answer.Body)
	}
	opened, err := device.Shared.OpenFromServer(read[contract.PairingDone](t, answer).Sealed)
	if err != nil {
		t.Fatal(err)
	}
	var handover contract.Handover
	if err := json.Unmarshal(opened, &handover, json.RejectUnknownMembers(true)); err != nil {
		t.Fatal(err)
	}
	return handover
}

func TestAnAppIsToldWhereAFirstStartStands(t *testing.T) {
	shapes := held[contract.FirstStart](t, "first-start")
	b := unclaimed(t)
	if got := b.stands(); got != contract.FirstStartOpen {
		t.Fatalf("with no owner: %q", got)
	}
	var said any
	json.Unmarshal(b.app(http.MethodGet, firstStartAt, nil, "").Body.Bytes(), &said)
	if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(said)) }) {
		t.Fatalf("%v has the shape of no good example", said)
	}
	b.clock.Advance(domain.FirstStartLife)
	if got := b.stands(); got != contract.FirstStartClosed {
		t.Fatalf("after the minutes: %q", got)
	}
	owned, _ := owned(t)
	if got := owned.stands(); got != contract.FirstStartOwned {
		t.Fatalf("with an owner: %q", got)
	}
	// Asking changes nothing, and costs no try.
	fresh := unclaimed(t)
	for range 3 * domain.FirstStartTries {
		fresh.stands()
	}
	if fresh.recordsFile() != "" || fresh.stands() != contract.FirstStartOpen {
		t.Fatal("asking where it stands spent something")
	}
}

func TestTheWordTypedIntoAnAppPairsItAndMakesNoOwner(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(strings.ToLower(b.word))
	if status, proved := b.asksFirst(device); status != http.StatusOK || !proved {
		t.Fatalf("asking with the word: %d, the server's proof %v", status, proved)
	}
	if b.recordsFile() != "" {
		t.Fatal("an ask wrote the records")
	}
	handover := handed(t, device, b.provesFirst(device, "The laptop"))
	who := b.app(http.MethodGet, "/v1/device", nil, handover.Credential)
	if who.Code != http.StatusOK || read[contract.Device](t, who).Name != "The laptop" || read[contract.Device](t, who).Guest {
		t.Fatalf("the device: %d %s", who.Code, who.Body)
	}
	// It is a device, and no owner: the page still asks for the word, and
	// the word and a password still make the owner.
	if b.stands() != contract.FirstStartOpen || title(b.get("/", nil)) != "Make this server yours" {
		t.Fatalf("after the proof: %q, %q", b.stands(), title(b.get("/", nil)))
	}
	claimed := b.post("/claim", claimForm(b.word, password))
	if claimed.Code != http.StatusSeeOther {
		t.Fatalf("the claim after it: %d %s", claimed.Code, claimed.Body)
	}
	devices := b.get("/devices", cookieOf(t, claimed)).Body.String()
	if !strings.Contains(devices, "The laptop") {
		t.Fatal("the owner is not shown the device the word paired")
	}
	if b.stands() != contract.FirstStartOwned {
		t.Fatalf("with its owner: %q", b.stands())
	}
}

func TestAnotherWordProvesNothingAndIsATry(t *testing.T) {
	b := unclaimed(t)
	for i := range domain.FirstStartTries {
		device := doubles.NewDeviceWithWord("AAAA-AAAA-AAAA-AAAA-AAAA-AAAA-AAAA-AAAA")
		status, proved := b.asksFirst(device)
		if status != http.StatusOK || proved {
			t.Fatalf("try %d with another word: %d, proved %v", i, status, proved)
		}
		// Its own proof, of a session the server does not share.
		if answer := b.provesFirst(device, "A stranger's"); answer.Code != http.StatusForbidden || word(t, answer) != contract.Refused {
			t.Fatalf("the proof of another word: %d %s", answer.Code, answer.Body)
		}
	}
	if b.recordsFile() != "" {
		t.Fatal("another word wrote the records")
	}
	// The tries are the first start's own: the right word is taken no
	// longer, from an app or at the page.
	if status, _ := b.asksFirst(doubles.NewDeviceWithWord(b.word)); status != http.StatusForbidden {
		t.Fatalf("the right word after the tries: %d", status)
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusForbidden || b.stands() != contract.FirstStartClosed {
		t.Fatalf("the form after the tries: %d, %q", answer.Code, b.stands())
	}
}

func TestAnAppsTriesAndThePagesAreCountedTogether(t *testing.T) {
	b := unclaimed(t)
	for range domain.FirstStartTries / 2 {
		b.post("/claim", claimForm("not the word", password))
		b.asksFirst(doubles.NewDeviceWithWord("not the word"))
	}
	if b.stands() != contract.FirstStartClosed {
		t.Fatalf("after five of each: %q", b.stands())
	}
}

func TestTheRightWordInAnAppCostsNoTry(t *testing.T) {
	b := unclaimed(t)
	for range domain.FirstStartTries - 1 {
		b.asksFirst(doubles.NewDeviceWithWord("not the word"))
	}
	device := doubles.NewDeviceWithWord(b.word)
	if status, proved := b.asksFirst(device); status != http.StatusOK || !proved {
		t.Fatalf("the last try, with the word: %d %v", status, proved)
	}
	handed(t, device, b.provesFirst(device, "The laptop"))
	if b.stands() != contract.FirstStartOpen {
		t.Fatalf("after the proof: %q", b.stands())
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim after it: %d", answer.Code)
	}
}

func TestTheSameAskIsNoNewTry(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	first := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: device.Asked}, "")
	for range 3 * domain.FirstStartTries {
		again := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: device.Asked}, "")
		if again.Code != http.StatusOK || again.Body.String() != first.Body.String() {
			t.Fatalf("the same ask: %d %s", again.Code, again.Body)
		}
	}
	// The session with another message is not answered again.
	other := doubles.NewDeviceWithWord(b.word)
	if answer := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: other.Asked}, ""); answer.Code != http.StatusForbidden {
		t.Fatalf("a session with another message: %d", answer.Code)
	}
	// Nine tries are left of ten.
	for range domain.FirstStartTries - 1 {
		if b.stands() != contract.FirstStartOpen {
			t.Fatal("the same ask was counted more than once")
		}
		b.asksFirst(doubles.NewDeviceWithWord("not the word"))
	}
	if b.stands() != contract.FirstStartClosed {
		t.Fatalf("after ten: %q", b.stands())
	}
}

func TestAnAnswerIsForOneProof(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	b.asksFirst(device)
	said, _ := json.Marshal(contract.Introduction{Name: "The laptop"})
	wrong := contract.PairingProof{Session: device.Session, Proof: make([]byte, len(device.Shared.DeviceProof())), Sealed: device.Shared.SealByDevice(said)}
	if answer := b.app(http.MethodPost, firstStartAt+"/proof", wrong, ""); answer.Code != http.StatusForbidden {
		t.Fatalf("a proof that is not the one due: %d", answer.Code)
	}
	// The right one after it is too late: the answer was spent.
	if answer := b.provesFirst(device, "The laptop"); answer.Code != http.StatusForbidden || b.recordsFile() != "" {
		t.Fatalf("the right proof after a wrong one: %d", answer.Code)
	}
}

func TestAFirstStartPairsOneDevice(t *testing.T) {
	b := unclaimed(t)
	first, second := doubles.NewDeviceWithWord(b.word), doubles.NewDeviceWithWord(b.word)
	b.asksFirst(first)
	b.asksFirst(second)
	done := b.provesFirst(first, "The laptop")
	handover := handed(t, first, done)
	// Whoever else was answered is left with nothing, and nobody is
	// answered after it.
	if answer := b.provesFirst(second, "Another"); answer.Code != http.StatusForbidden {
		t.Fatalf("a second device's proof: %d", answer.Code)
	}
	if status, _ := b.asksFirst(doubles.NewDeviceWithWord(b.word)); status != http.StatusForbidden {
		t.Fatalf("a third device's ask: %d", status)
	}
	// The device that was paired, asking once more because the answer was
	// lost on the way, is told the same again; nothing is made twice.
	before := b.recordsFile()
	again := b.provesFirst(first, "The laptop")
	if again.Body.String() != done.Body.String() || b.recordsFile() != before {
		t.Fatal("the same proof again made something new")
	}
	// And only that device: its session, which crossed in the clear, with a
	// proof that is not its own is told nothing.
	said, _ := json.Marshal(contract.Introduction{Name: "The laptop"})
	stolen := contract.PairingProof{Session: first.Session, Proof: make([]byte, len(first.Shared.DeviceProof())), Sealed: first.Shared.SealByDevice(said)}
	if answer := b.app(http.MethodPost, firstStartAt+"/proof", stolen, ""); answer.Code != http.StatusForbidden {
		t.Fatalf("the paired session with another proof: %d", answer.Code)
	}
	claimed := b.post("/claim", claimForm(b.word, password))
	if got := strings.Count(b.get("/devices", cookieOf(t, claimed)).Body.String(), "The laptop"); got == 0 || strings.Contains(b.get("/devices", cookieOf(t, claimed)).Body.String(), "Another") {
		t.Fatalf("the devices after it: %d of the first", got)
	}
	if who := b.app(http.MethodGet, "/v1/device", nil, handover.Credential); who.Code != http.StatusOK {
		t.Fatalf("the first device after the claim: %d", who.Code)
	}
}

func TestAServerWithAnOwnerAnswersNoWord(t *testing.T) {
	b, _ := owned(t)
	before := b.recordsFile()
	device := doubles.NewDeviceWithWord(b.word)
	if status, _ := b.asksFirst(device); status != http.StatusForbidden {
		t.Fatalf("an ask at a server with its owner: %d", status)
	}
	// An owner made at the page while an app was between its two steps:
	// the proof comes too late.
	late := unclaimed(t)
	between := doubles.NewDeviceWithWord(late.word)
	late.asksFirst(between)
	late.post("/claim", claimForm(late.word, password))
	owner := late.recordsFile()
	if answer := late.provesFirst(between, "The laptop"); answer.Code != http.StatusForbidden || late.recordsFile() != owner {
		t.Fatalf("a proof after the owner was made: %d", answer.Code)
	}
	if b.recordsFile() != before {
		t.Fatal("the records changed")
	}
	// A server that started with its owner has no first start to ask.
	again := start(t, copyOf(t, b.dir), "")
	if status, _ := again.asksFirst(doubles.NewDeviceWithWord(b.word)); status != http.StatusForbidden || again.stands() != contract.FirstStartOwned {
		t.Fatalf("an ask at a server started with its owner: %d, %q", status, again.stands())
	}
	if answer := again.provesFirst(doubles.NewDeviceHeard(code), "The laptop"); answer.Code != http.StatusForbidden {
		t.Fatalf("a proof at a server started with its owner: %d", answer.Code)
	}
}

func TestAfterTheMinutesAnAppIsNotAnswered(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	b.asksFirst(device)
	b.clock.Advance(domain.FirstStartLife)
	if answer := b.provesFirst(device, "The laptop"); answer.Code != http.StatusForbidden || b.recordsFile() != "" {
		t.Fatalf("a proof after the minutes: %d", answer.Code)
	}
	if status, _ := b.asksFirst(doubles.NewDeviceWithWord(b.word)); status != http.StatusForbidden {
		t.Fatalf("an ask after the minutes: %d", status)
	}
}

// From outside the home nothing of a first start is answered, before
// anything of the request is read, and no try is spent.
func TestAFirstStartFromAnAppIsAtHomeAlone(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	message, _ := json.Marshal(contract.PairingAsk{Session: device.Session, Message: device.Asked})
	for range 3 * domain.FirstStartTries {
		for _, a := range []ask{
			{method: http.MethodGet, path: firstStartAt},
			{method: http.MethodPost, path: firstStartAt, body: string(message)},
			{method: http.MethodPost, path: firstStartAt + "/proof", body: "not read"},
		} {
			a.from, a.bare, a.headers = stranger, true, map[string]string{"Content-Type": "application/json"}
			if answer := b.do(a); answer.Code != http.StatusForbidden || word(t, answer) != contract.Refused {
				t.Fatalf("%s %s from outside: %d %s", a.method, a.path, answer.Code, answer.Body)
			}
		}
	}
	if status, proved := b.asksFirst(device); status != http.StatusOK || !proved {
		t.Fatalf("at home after it: %d %v", status, proved)
	}
}

func TestAFirstStartsStepIsReadOnlyAsJSON(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	message, _ := json.Marshal(contract.PairingAsk{Session: device.Session, Message: device.Asked})
	for _, kind := range []string{"", "text/plain", "application/x-www-form-urlencoded", "multipart/form-data; boundary=x"} {
		for _, path := range []string{firstStartAt, firstStartAt + "/proof"} {
			headers := map[string]string{"Sec-Fetch-Site": "cross-site", "Origin": "https://elsewhere.example"}
			if kind != "" {
				headers["Content-Type"] = kind
			}
			if answer := b.do(ask{method: http.MethodPost, path: path, body: string(message), bare: true, headers: headers}); answer.Code != http.StatusUnsupportedMediaType {
				t.Errorf("%s as %q: %d", path, kind, answer.Code)
			}
		}
	}
	// What is no message of the proof's is refused, and is no try.
	for range 3 * domain.FirstStartTries {
		if answer := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: make([]byte, 32)}, ""); answer.Code != http.StatusBadRequest {
			t.Fatalf("a point of low order: %d", answer.Code)
		}
		if answer := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session[:8], Message: device.Asked}, ""); answer.Code != http.StatusBadRequest {
			t.Fatalf("a short session: %d", answer.Code)
		}
	}
	if b.stands() != contract.FirstStartOpen {
		t.Fatal("what was no message spent the tries")
	}
}

// The word is in no answer and no line of the log, whatever was sent.
func TestNothingSaysTheWord(t *testing.T) {
	b := unclaimed(t)
	device := doubles.NewDeviceWithWord(b.word)
	asked := b.app(http.MethodPost, firstStartAt, contract.PairingAsk{Session: device.Session, Message: device.Asked}, "")
	b.asksFirst(device)
	done := b.provesFirst(device, "The laptop")
	plain := strings.ReplaceAll(b.word, "-", "")
	for _, text := range []string{asked.Body.String(), done.Body.String(), b.logText(), b.recordsFile()} {
		if strings.Contains(text, b.word) || strings.Contains(text, plain) {
			t.Fatal("the word is written where it has no place")
		}
	}
}
