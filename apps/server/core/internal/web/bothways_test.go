package web_test

import (
	"bufio"
	"bytes"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/serverkey"
	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/web"
)

// T7: somebody on the network listens, or answers in the server's place.

// listens is the server on the loopback, taking both ways on its one port,
// as the program does.
func (b *bench) listens(limits web.Limits) string {
	b.t.Helper()
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		b.t.Fatal(err)
	}
	server := web.NewHTTPServer(b.handler, limits, nil)
	go server.Serve(web.BothWays(listener, serverkey.NewCertificates(b.kept).Certificate, limits))
	b.t.Cleanup(func() { server.Close() })
	return listener.Addr().String()
}

// holding is how a device that was paired holds its server to the key it was
// handed, and to nothing else.
func (b *bench) holding() *tls.Config {
	b.t.Helper()
	private, has := b.kept.ServerKey()
	if !has {
		b.t.Fatal("the server has no key")
	}
	public, err := serverkey.Maker{}.Public(private)
	if err != nil {
		b.t.Fatal(err)
	}
	return &tls.Config{InsecureSkipVerify: true, VerifyConnection: func(state tls.ConnectionState) error {
		if !bytes.Equal(state.PeerCertificates[0].RawSubjectPublicKeyInfo, public) {
			return errors.New("another server's key")
		}
		return nil
	}}
}

// device is a paired device's client, every request on a connection of its
// own.
func (b *bench) device() *http.Client {
	b.t.Helper()
	return &http.Client{Transport: &http.Transport{DisableKeepAlives: true, DisableCompression: true, TLSClientConfig: b.holding()}}
}

func TestOnePortTakesBothWays(t *testing.T) {
	b, cookie := owned(t)
	credential := b.paired(cookie, code, "The television").Credential
	address := b.listens(web.DefaultLimits)

	plain, err := http.Get("http://" + address + "/v1/server")
	if err != nil || plain.StatusCode != http.StatusOK || plain.TLS != nil {
		t.Fatalf("plain: %v %v", plain, err)
	}
	plain.Body.Close()
	request, _ := http.NewRequest(http.MethodGet, "https://"+address+"/v1/device", nil)
	request.Header.Set("Authorization", "Bearer "+credential)
	answer, err := b.device().Do(request)
	if err != nil || answer.StatusCode != http.StatusOK || answer.TLS.Version != tls.VersionTLS13 {
		t.Fatalf("encrypted: %v %v", answer, err)
	}
	answer.Body.Close()
	if answer.ProtoMajor != 1 {
		t.Fatalf("the server speaks %s", answer.Proto)
	}
	if _, err := tls.Dial("tcp", address, &tls.Config{InsecureSkipVerify: true, MaxVersion: tls.VersionTLS12}); err == nil {
		t.Fatal("an older TLS was taken")
	}
}

// A device's credential and a play's reference open something to whoever
// reads them: neither is taken over plain HTTP, whoever sends it and
// whatever it says of a proxy. Through the operator's own proxy, under the
// name it has in ECRAN_ORIGINS, both are; under that name from anywhere
// else, neither.
func TestADeviceIsAnsweredEncryptedAlone(t *testing.T) {
	b, cookie := ownedAt(t, "https://ecran.example.com,http://nas.example.net:32726")
	credential := b.paired(cookie, code, "The television").Credential
	before := b.recordsFile()
	b.clock.Advance(48 * time.Hour)
	seen := 0
	for _, route := range b.server.Routes() {
		if route.Door != web.ADevice && route.Door != web.APlay {
			continue
		}
		seen++
		a := ask{method: route.Method, path: strings.Replace(route.Path, "{play}", "AAAA", 1), bare: true, plain: true, headers: map[string]string{
			"Authorization": "Bearer " + credential, "Content-Type": "application/json"}}
		for _, at := range []string{host, "localhost:32726", "nas.example.net:32726"} {
			a.host = at
			if answer := b.do(a); answer.Code != http.StatusForbidden || word(t, answer) != contract.NotEncrypted {
				t.Errorf("%s %s at %s: %d %s", route.Method, route.Path, at, answer.Code, answer.Body)
			}
		}
		// Whoever says the name is not the proxy for that.
		a.host, a.straight = "ecran.example.com", true
		for _, from := range []string{atHome, stranger, "127.0.0.1"} {
			a.from = from
			if answer := b.do(a); answer.Code != http.StatusForbidden || word(t, answer) != contract.Refused {
				t.Errorf("%s %s under the name, from %s: %d %s", route.Method, route.Path, from, answer.Code, answer.Body)
			}
		}
		if b.recordsFile() != before {
			t.Fatalf("%s %s: the credential was looked up", route.Method, route.Path)
		}
		a.straight, a.from = false, stranger
		if answer := b.do(a); answer.Code == http.StatusForbidden && word(t, answer) == contract.NotEncrypted {
			t.Errorf("%s %s through the operator's proxy: not-encrypted", route.Method, route.Path)
		}
		before = b.recordsFile()
		b.clock.Advance(48 * time.Hour)
	}
	if seen == 0 {
		t.Fatal("no route is a device's")
	}
	// What opens nothing is answered either way: a device that is not
	// paired holds no key to hold the server to.
	if answer := b.do(ask{method: http.MethodGet, path: "/v1/server", bare: true, plain: true}); answer.Code != http.StatusOK {
		t.Errorf("what the server is: %d", answer.Code)
	}
}

// The key is made when the first device is paired. Until then the server
// shows one that is nobody's, so that a device paired with it before its
// records were lost sees another server, and not one that is down; from then
// on it shows its own, without a start.
func TestAServerThatPairedNobodyShowsAKeyOfNobodys(t *testing.T) {
	b, cookie := owned(t)
	address := b.listens(web.DefaultLimits)
	shown := func() []byte {
		conn, err := tls.Dial("tcp", address, &tls.Config{InsecureSkipVerify: true})
		if err != nil {
			t.Fatal(err)
		}
		defer conn.Close()
		return conn.ConnectionState().PeerCertificates[0].RawSubjectPublicKeyInfo
	}
	before, again := shown(), shown()
	if _, has := b.kept.ServerKey(); has || !bytes.Equal(before, again) {
		t.Fatal("the key of nobody's is kept, or another at each connection")
	}
	handed := b.paired(cookie, code, "The television").Server.Key
	if bytes.Equal(before, handed) {
		t.Fatal("the key of nobody's was handed over")
	}
	conn, err := tls.Dial("tcp", address, b.holding())
	if err != nil {
		t.Fatal(err)
	}
	conn.Close()
}

// A device keeps nothing of one connection that would spare the server
// showing its key at the next.
func TestEveryConnectionShowsTheKey(t *testing.T) {
	b, cookie := owned(t)
	b.paired(cookie, code, "The television")
	address := b.listens(web.DefaultLimits)
	config := b.holding()
	config.ServerName = "ecran.invalid"
	config.ClientSessionCache = tls.NewLRUClientSessionCache(4)
	for i := range 3 {
		conn, err := tls.Dial("tcp", address, config)
		if err != nil {
			t.Fatal(err)
		}
		// A ticket comes after the handshake, with the first answer.
		fmt.Fprint(conn, "GET /v1/server HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
		answer, err := http.ReadResponse(bufio.NewReader(conn), nil)
		if err != nil || answer.StatusCode != http.StatusOK {
			t.Fatal(answer, err)
		}
		io.Copy(io.Discard, answer.Body)
		if conn.ConnectionState().DidResume {
			t.Fatalf("connection %d was resumed", i+1)
		}
		conn.Close()
	}
}

// A connection that says nothing, or begins a handshake and stops, is ended;
// and holds up nobody meanwhile.
func TestASilentConnectionHoldsUpNobody(t *testing.T) {
	b, cookie := owned(t)
	b.paired(cookie, code, "The television")
	limits := web.DefaultLimits
	limits.ReadHeader = 700 * time.Millisecond
	address := b.listens(limits)
	var held []net.Conn
	for _, says := range []string{"", "", "", "\x16", "\x16\x03\x01"} {
		conn, err := net.Dial("tcp", address)
		if err != nil {
			t.Fatal(err)
		}
		defer conn.Close()
		io.WriteString(conn, says)
		held = append(held, conn)
	}
	began := time.Now()
	answer, err := b.device().Get("https://" + address + "/v1/server")
	if err != nil || answer.StatusCode != http.StatusOK {
		t.Fatal(answer, err)
	}
	answer.Body.Close()
	if took := time.Since(began); took > 500*time.Millisecond {
		t.Fatalf("a device waited %s behind them", took)
	}
	for _, conn := range held {
		endsWithin(t, conn, 3*time.Second)
	}
}

// A listener that is closed gives no more connections, and ends the ones
// that had said nothing yet.
func TestAListenerClosedEndsWhatItHeld(t *testing.T) {
	inner, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	both := web.BothWays(inner, func() (*tls.Certificate, error) { return nil, errors.New("none") }, web.Limits{ReadHeader: time.Minute})
	conn, err := net.Dial("tcp", inner.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close()
	time.Sleep(50 * time.Millisecond)
	both.Close()
	endsWithin(t, conn, 3*time.Second)
	if _, err := both.Accept(); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("%v", err)
	}
	if err := both.Close(); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("closed twice: %v", err)
	}
}

// What the certificate says beside the key is nothing a device could be
// misled by, and nothing that ends.
func TestTheCertificateCarriesTheKeyAndNoMore(t *testing.T) {
	b, cookie := owned(t)
	b.paired(cookie, code, "The television")
	made, err := serverkey.NewCertificates(b.kept).Certificate()
	if err != nil {
		t.Fatal(err)
	}
	read, err := x509.ParseCertificate(made.Certificate[0])
	if err != nil {
		t.Fatal(err)
	}
	if len(read.IPAddresses) != 0 || len(read.DNSNames) != 1 || read.DNSNames[0] != "ecran.invalid" || read.Subject.CommonName != "Ecran" ||
		read.NotAfter.Year() != 9999 || read.NotBefore.Year() != 2020 || read.IsCA {
		t.Fatalf("%+v", read)
	}
}
