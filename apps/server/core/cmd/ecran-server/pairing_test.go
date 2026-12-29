package main

import (
	"bytes"
	"crypto/tls"
	json "encoding/json/v2"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/doubles"
)

// anyKey takes whatever certificate it is shown: what most tests here are
// about is not whose it is. TestADeviceIsPairedAndStaysSoOverAStart is.
var anyKey = &http.Transport{Proxy: nil, TLSClientConfig: &tls.Config{InsecureSkipVerify: true}}

// keyShown is the public key a server shows whoever connects encrypted.
func keyShown(t *testing.T, address string) []byte {
	t.Helper()
	conn, err := tls.Dial("tcp", address, anyKey.TLSClientConfig)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	return conn.ConnectionState().PeerCertificates[0].RawSubjectPublicKeyInfo
}

// send is one request over a real connection, and its answer's body.
func send(t *testing.T, method, address, path, kind, body string, headers map[string]string) (*http.Response, []byte) {
	t.Helper()
	scheme := "http://"
	if strings.HasPrefix(path, "/v1/") && path != "/v1/server" && !strings.HasPrefix(path, "/v1/pairing") {
		scheme = "https://"
	}
	request, err := http.NewRequest(method, scheme+address+path, strings.NewReader(body))
	if err != nil {
		t.Fatal(err)
	}
	if kind != "" {
		request.Header.Set("Content-Type", kind)
	}
	for name, value := range headers {
		request.Header.Set(name, value)
	}
	answer, err := anyKey.RoundTrip(request)
	if err != nil {
		t.Fatal(err)
	}
	defer answer.Body.Close()
	read, _ := io.ReadAll(answer.Body)
	return answer, read
}

// pairOver takes a device the whole way against a running program: the
// owner's browser types the code, the device asks, proves, and is handed
// its credential.
func pairOver(t *testing.T, address, cookie, code, name string) contract.Handover {
	t.Helper()
	device := doubles.NewDevice(code)
	ask, _ := json.Marshal(contract.PairingAsk{Session: device.Session, Message: device.Asked})
	_, waiting := send(t, http.MethodPost, address, "/v1/pairing", "application/json", string(ask), nil)
	if string(waiting) != `{"state":"waiting"}` {
		t.Fatalf("before a code: %s", waiting)
	}
	typed, _ := send(t, http.MethodPost, address, "/devices/pair", "application/x-www-form-urlencoded", "code="+code,
		map[string]string{"Origin": "http://" + address, "Cookie": cookie})
	if typed.StatusCode != http.StatusSeeOther {
		t.Fatalf("typing the code: %d", typed.StatusCode)
	}
	var answer contract.PairingAnswer
	_, answered := send(t, http.MethodPost, address, "/v1/pairing", "application/json", string(ask), nil)
	if err := json.Unmarshal(answered, &answer); err != nil || !device.Hear(answer.Message, answer.Proof) {
		t.Fatalf("the server's answer: %s %v", answered, err)
	}
	said, _ := json.Marshal(contract.Introduction{Name: name, Platform: "tvos"})
	proof, _ := json.Marshal(contract.PairingProof{Session: device.Session, Proof: device.Shared.DeviceProof(), Sealed: device.Shared.SealByDevice(said)})
	var done contract.PairingDone
	paired, body := send(t, http.MethodPost, address, "/v1/pairing/proof", "application/json", string(proof), nil)
	if err := json.Unmarshal(body, &done); err != nil || paired.StatusCode != http.StatusOK {
		t.Fatalf("the proof: %d %s", paired.StatusCode, body)
	}
	handed, err := device.Shared.OpenFromServer(done.Sealed)
	if err != nil {
		t.Fatal(err)
	}
	var handover contract.Handover
	if err := json.Unmarshal(handed, &handover); err != nil {
		t.Fatal(err)
	}
	return handover
}

// The whole of it with the program as it runs: a device is paired, the
// server writes nothing of it into its log, and a server started again on
// the same records knows the device and is still the server the device
// was handed the key of.
func TestADeviceIsPairedAndStaysSoOverAStart(t *testing.T) {
	dir := t.TempDir()
	address, out := started(t, dir)
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass,
		map[string]string{"Origin": "http://" + address})
	if claimed.StatusCode != http.StatusSeeOther || len(claimed.Cookies()) != 1 {
		t.Fatalf("the claim: %d", claimed.StatusCode)
	}
	cookie := claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value

	const code, name = "48291357", "The television"
	first := pairOver(t, address, cookie, code, name)
	// What it holds the server to from here on is the key it was handed.
	if !bytes.Equal(keyShown(t, address), first.Server.Key) {
		t.Fatal("the server shows another key than it handed over")
	}
	who, body := send(t, http.MethodGet, address, "/v1/device", "", "", map[string]string{"Authorization": "Bearer " + first.Credential})
	if who.StatusCode != http.StatusOK || !strings.Contains(string(body), name) {
		t.Fatalf("the device: %d %s", who.StatusCode, body)
	}
	_, secret, _ := strings.Cut(first.Credential, ".")
	for _, private := range []string{code, name, first.Credential, secret} {
		if strings.Contains(out.String(), private) {
			t.Fatalf("the log holds %q: %s", private, out.String())
		}
	}
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !bytes.Contains(kept, []byte(`"key"`)) || !bytes.Contains(kept, []byte(name)) || bytes.Contains(kept, []byte(secret)) || bytes.Contains(kept, []byte(code)) {
		t.Fatalf("the records: %s", kept)
	}

	// A second server, on a copy of the records, as after a move.
	moved := t.TempDir()
	if err := os.WriteFile(filepath.Join(moved, "records.json"), kept, 0o600); err != nil {
		t.Fatal(err)
	}
	again, _ := started(t, moved)
	who, _ = send(t, http.MethodGet, again, "/v1/device", "", "", map[string]string{"Authorization": "Bearer " + first.Credential})
	if who.StatusCode != http.StatusOK {
		t.Fatalf("the device at the server started again: %d", who.StatusCode)
	}
	if !bytes.Equal(keyShown(t, again), first.Server.Key) {
		t.Fatal("the server started again shows another key")
	}
	signedIn, _ := send(t, http.MethodPost, again, "/sign-in", "application/x-www-form-urlencoded", "password="+pass, map[string]string{"Origin": "http://" + again})
	if signedIn.StatusCode != http.StatusSeeOther {
		t.Fatalf("the owner at the server started again: %d", signedIn.StatusCode)
	}
	second := pairOver(t, again, signedIn.Cookies()[0].Name+"="+signedIn.Cookies()[0].Value, "48291358", "Another")
	if !bytes.Equal(first.Server.Key, second.Server.Key) {
		t.Fatal("the server started again has another key")
	}
}
