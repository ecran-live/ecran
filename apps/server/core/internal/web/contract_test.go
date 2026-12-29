package web_test

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/x509"
	json "encoding/json/v2"
	"net/http"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/cpace"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// The contract's package, as every app's tests read it too.
const contractDir = "../../../../../packages/contract"

func readJSON(t *testing.T, name string, into any, options ...json.Options) error {
	t.Helper()
	data, err := os.ReadFile(filepath.Join(contractDir, name))
	if err != nil {
		t.Fatal(err)
	}
	return json.Unmarshal(data, into, options...)
}

func examples(t *testing.T, kind, which string) []string {
	t.Helper()
	found, err := filepath.Glob(filepath.Join(contractDir, "examples", kind, which, "*.json"))
	if err != nil || len(found) == 0 {
		t.Fatalf("no %s examples of %s", which, kind)
	}
	for i := range found {
		found[i], _ = filepath.Rel(contractDir, found[i])
	}
	return found
}

// The document and the server's routes say the same: what is under /v1 in
// one is in the other, with the same method.
func TestTheDocumentAndTheRoutesAreEqual(t *testing.T) {
	var document struct {
		Paths map[string]map[string]any `json:"paths"`
	}
	if err := readJSON(t, "openapi.json", &document); err != nil {
		t.Fatal(err)
	}
	var documented []string
	for path, operations := range document.Paths {
		for method := range operations {
			// What a path holds beside its operations (its shared
			// parameters) is no route.
			if method != "parameters" && method != "summary" && method != "description" {
				documented = append(documented, strings.ToUpper(method)+" "+path)
			}
		}
	}
	var routed []string
	for _, route := range unclaimed(t).server.Routes() {
		if strings.HasPrefix(route.Path, "/v1/") {
			routed = append(routed, route.Method+" "+route.Path)
		}
	}
	slices.Sort(documented)
	slices.Sort(routed)
	if len(routed) == 0 || !slices.Equal(documented, routed) {
		t.Fatalf("the document: %v\nthe routes:   %v", documented, routed)
	}
}

// shape is a JSON value with its values taken out: the names and the kinds.
func shape(value any) any {
	switch v := value.(type) {
	case map[string]any:
		out := map[string]any{}
		for name, member := range v {
			out[name] = shape(member)
		}
		return out
	case []any:
		if len(v) == 0 {
			return []any{}
		}
		return []any{shape(v[0])}
	case string:
		return "string"
	case float64:
		return "number"
	case bool:
		return "bool"
	}
	return nil
}

// held reads every good example of a kind into the server's own type, with
// no member passed over, and writes it out again the same.
func held[T any](t *testing.T, kind string) (shapes []any) {
	t.Helper()
	for _, name := range examples(t, kind, "good") {
		var typed T
		if err := readJSON(t, name, &typed, json.RejectUnknownMembers(true)); err != nil {
			t.Errorf("%s does not fit the server's type: %v", name, err)
			continue
		}
		var want, got any
		readJSON(t, name, &want)
		written, _ := json.Marshal(typed)
		json.Unmarshal(written, &got)
		if !reflect.DeepEqual(want, got) {
			t.Errorf("%s read and written again:\n got  %s\n want %v", name, written, want)
		}
		shapes = append(shapes, shape(want))
	}
	return shapes
}

func answerOf(t *testing.T, b *bench, path string, status int) any {
	t.Helper()
	answer := b.get(path, nil)
	if answer.Code != status || answer.Header().Get("Content-Type") != "application/json" {
		t.Fatalf("%s: %d %s", path, answer.Code, answer.Header().Get("Content-Type"))
	}
	var value any
	if err := json.Unmarshal(answer.Body.Bytes(), &value); err != nil {
		t.Fatalf("%s: %v", path, err)
	}
	return value
}

func TestTheServersAnswerIsTheContracts(t *testing.T) {
	shapes := held[contract.Server](t, "server")
	answer := answerOf(t, unclaimed(t), "/v1/server", http.StatusOK)
	if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(answer)) }) {
		t.Fatalf("the answer %v has the shape of no good example", answer)
	}
	if answer.(map[string]any)["product"] != "ecran" {
		t.Fatalf("%v", answer)
	}
}

func TestAFailureIsTheContracts(t *testing.T) {
	shapes := held[contract.Failure](t, "failure")
	b := unclaimed(t)
	for path, want := range map[string]struct {
		status int
		word   string
	}{
		"/v1/nothing": {http.StatusNotFound, contract.NotFound},
		"/v1/":        {http.StatusNotFound, contract.NotFound},
	} {
		answer := answerOf(t, b, path, want.status)
		if !slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(answer)) }) {
			t.Errorf("%s: the answer %v has the shape of no good example", path, answer)
		}
		if word := answer.(map[string]any)["error"].(map[string]any)["word"]; word != want.word {
			t.Errorf("%s: the word %v", path, word)
		}
	}
	// Under a name that is not the server's, the refusal is the contract's too.
	refused := b.do(ask{method: http.MethodGet, path: "/v1/server", host: "rebound.example"})
	if refused.Code != http.StatusForbidden || !strings.Contains(refused.Body.String(), `"word":"`+contract.Refused+`"`) {
		t.Fatalf("%d %s", refused.Code, refused.Body)
	}
}

// What the server says of itself tells nobody whether it has an owner.
func TestTheServersAnswerSaysNothingOfItsOwner(t *testing.T) {
	fresh := unclaimed(t).get("/v1/server", nil).Body.String()
	b, cookie := owned(t)
	if got := b.get("/v1/server", nil).Body.String(); got != fresh {
		t.Fatalf("with an owner: %s; without: %s", got, fresh)
	}
	if got := b.get("/v1/server", cookie).Body.String(); got != fresh {
		t.Fatalf("to the owner: %s; without: %s", got, fresh)
	}
}

// Every kind of a pairing is the contract's: the server's types read the
// good examples whole and write them out the same, and what the server
// really answers has an example's shape.
func TestAPairingsWordsAreTheContracts(t *testing.T) {
	held[contract.PairingAsk](t, "pairing-ask")
	answers := held[contract.PairingAnswer](t, "pairing-answer")
	held[contract.PairingProof](t, "pairing-proof")
	done := held[contract.PairingDone](t, "pairing-done")
	held[contract.Introduction](t, "introduction")
	handovers := held[contract.Handover](t, "handover")
	devices := held[contract.Device](t, "device")
	has := func(shapes []any, value any) bool {
		return slices.ContainsFunc(shapes, func(s any) bool { return reflect.DeepEqual(s, shape(value)) })
	}
	parsed := func(body []byte) any {
		var value any
		if err := json.Unmarshal(body, &value); err != nil {
			t.Fatal(err)
		}
		return value
	}

	b, cookie := owned(t)
	device := doubles.NewDevice(code)
	ask := contract.PairingAsk{Session: device.Session, Message: device.Asked}
	waiting := b.app(http.MethodPost, "/v1/pairing", ask, "")
	if !has(answers, parsed(waiting.Body.Bytes())) {
		t.Errorf("waiting: %s has the shape of no good example", waiting.Body)
	}
	b.types(cookie, code)
	answered := b.app(http.MethodPost, "/v1/pairing", ask, "")
	if !has(answers, parsed(answered.Body.Bytes())) || parsed(answered.Body.Bytes()).(map[string]any)["state"] != "answered" {
		t.Errorf("answered: %s has the shape of no good example", answered.Body)
	}
	if _, proved := b.asks(device); !proved {
		t.Fatal("the server's proof")
	}
	proved := b.proves(device, "The television")
	if !has(done, parsed(proved.Body.Bytes())) {
		t.Errorf("done: %s has the shape of no good example", proved.Body)
	}
	handed, err := device.Shared.OpenFromServer(read[contract.PairingDone](t, proved).Sealed)
	if err != nil {
		t.Fatal(err)
	}
	if !has(handovers, parsed(handed)) {
		t.Errorf("the handover: %s has the shape of no good example", handed)
	}
	var handover contract.Handover
	json.Unmarshal(handed, &handover)
	who := b.app(http.MethodGet, "/v1/device", nil, handover.Credential)
	if !has(devices, parsed(who.Body.Bytes())) {
		t.Errorf("the device: %s has the shape of no good example", who.Body)
	}
	// The key that is handed over is a key as a certificate carries one,
	// of the kind every system's own TLS takes.
	key, err := x509.ParsePKIXPublicKey(handover.Server.Key)
	if public, is := key.(*ecdsa.PublicKey); err != nil || !is || public.Curve != elliptic.P256() {
		t.Fatalf("the server's key: %T %v", key, err)
	}
	// A device without its credential is refused in the contract's words.
	failures := held[contract.Failure](t, "failure")
	refused := b.app(http.MethodGet, "/v1/device", nil, "")
	if !has(failures, parsed(refused.Body.Bytes())) {
		t.Errorf("not paired: %s has the shape of no good example", refused.Body)
	}
}

// What the contract says a credential and a code look like is what the
// server makes and takes.
func TestTheExamplesAreWhatTheServerTakes(t *testing.T) {
	var handover contract.Handover
	if err := readJSON(t, "examples/handover/good/a-key-and-a-credential.json", &handover); err != nil {
		t.Fatal(err)
	}
	if _, _, ok := domain.ReadCredential(handover.Credential); !ok {
		t.Fatalf("the example's credential is none to the server: %q", handover.Credential)
	}
	if _, err := x509.ParsePKIXPublicKey(handover.Server.Key); err != nil {
		t.Fatalf("the example's key: %v", err)
	}
	var introduction contract.Introduction
	if err := readJSON(t, "examples/introduction/good/a-television.json", &introduction); err != nil {
		t.Fatal(err)
	}
	if _, err := domain.ReadDeviceName(introduction.Name); err != nil {
		t.Fatal(err)
	}
	if _, err := domain.ReadPlatform(introduction.Platform); err != nil {
		t.Fatal(err)
	}
	for _, bad := range examples(t, "introduction", "bad") {
		var introduction contract.Introduction
		if err := readJSON(t, bad, &introduction); err != nil {
			continue
		}
		_, nameErr := domain.ReadDeviceName(introduction.Name)
		_, platformErr := domain.ReadPlatform(introduction.Platform)
		if nameErr == nil && platformErr == nil {
			t.Errorf("%s is taken by the server", bad)
		}
	}
	for _, bad := range examples(t, "pairing-ask", "bad") {
		var ask contract.PairingAsk
		if err := readJSON(t, bad, &ask); err != nil {
			continue
		}
		if len(ask.Session) == cpace.SessionBytes && len(ask.Message) == cpace.MessageBytes {
			t.Errorf("%s is taken by the server", bad)
		}
	}
}
