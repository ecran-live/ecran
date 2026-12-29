package plugins

import (
	"context"
	json "encoding/json/v2"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"strings"
	"sync/atomic"
	"testing"

	"ecran.live/server/internal/domain"
)

// The check every connection to a plugin passes, on the address dialled.
func TestEveryConnectionIsHeldToThisMachineOrTheHomesNetwork(t *testing.T) {
	for _, here := range [][2]string{{"tcp4", "127.0.0.1:7000"}, {"tcp6", "[::1]:7000"}, {"tcp4", "172.18.0.4:7000"}, {"tcp6", "[fd00::4]:7000"}} {
		if err := onThisMachine(context.Background(), here[0], here[1], nil); err != nil {
			t.Errorf("%v: %v", here, err)
		}
	}
	for _, elsewhere := range [][2]string{{"tcp4", "198.51.100.7:80"}, {"tcp4", "169.254.169.254:80"}, {"tcp6", "[2001:db8::1]:80"},
		{"tcp4", "100.64.0.1:80"}, {"tcp4", "0.0.0.0:80"}, {"udp4", "127.0.0.1:53"}, {"tcp4", "a name:80"}, {"tcp4", "127.0.0.1"}} {
		if err := onThisMachine(context.Background(), elsewhere[0], elsewhere[1], nil); !errors.Is(err, domain.ErrNotOnThisMachine) {
			t.Errorf("%v is dialled", elsewhere)
		}
	}
}

// T9: no proxy, whatever the environment says: a plugin's name would be
// sent to it, and the key with it. (Go reads the environment once, so this
// is held by the transport's own word.)
func TestNoProxyIsUsed(t *testing.T) {
	caller := New(DefaultTimes, "0.0.0")
	transport, is := caller.client.Transport.(*http.Transport)
	if !is || transport.Proxy != nil {
		t.Fatal("the transport takes a proxy")
	}
	if transport.DisableCompression != true || transport.MaxResponseHeaderBytes != headBytes {
		t.Fatal("the transport reads more than it counts")
	}
	if caller.client.CheckRedirect == nil {
		t.Fatal("a redirect is followed")
	}
}

// The plugin's side of the contract and what the server asks are the same
// paths with the same methods.
func TestThePluginsDocumentIsWhatTheServerAsks(t *testing.T) {
	data, err := os.ReadFile("../../../../../../packages/contract/plugin-openapi.json")
	if err != nil {
		t.Fatal(err)
	}
	var document struct {
		Paths map[string]map[string]any `json:"paths"`
	}
	if err := json.Unmarshal(data, &document); err != nil {
		t.Fatal(err)
	}
	var documented []string
	for path, operations := range document.Paths {
		for method := range operations {
			documented = append(documented, strings.ToUpper(method)+" "+path)
		}
	}
	asked := []string{"GET " + aboutPath, "POST " + versionsPath, "POST " + skipPath, "POST " + startedPath, "POST " + rowsPath}
	slices.Sort(documented)
	slices.Sort(asked)
	if !slices.Equal(documented, asked) {
		t.Fatalf("the document: %v\nasked:        %v", documented, asked)
	}
}

// A version's path is asked with the methods the plugin's side of the
// contract names for it, and with no other.
func TestAPlayIsAskedAsTheDocumentSays(t *testing.T) {
	data, err := os.ReadFile("../../../../../../packages/contract/plugin-openapi.json")
	if err != nil {
		t.Fatal(err)
	}
	var document struct {
		Components struct {
			PathItems map[string]map[string]any `json:"pathItems"`
		} `json:"components"`
	}
	if err := json.Unmarshal(data, &document); err != nil {
		t.Fatal(err)
	}
	var documented []string
	for key := range document.Components.PathItems["version"] {
		if key == "get" || key == "head" || key == "post" || key == "put" || key == "delete" || key == "patch" || key == "options" || key == "trace" {
			documented = append(documented, strings.ToUpper(key))
		}
	}
	asked := slices.Clone(playMethods)
	slices.Sort(documented)
	slices.Sort(asked)
	if len(asked) == 0 || !slices.Equal(documented, asked) {
		t.Fatalf("the document: %v\nasked:        %v", documented, asked)
	}
	var reached atomic.Int32
	plugin := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		reached.Add(1)
		w.Header().Set("Content-Type", "video/mp4")
		w.Header().Set("Content-Length", "1")
		w.Write([]byte{0})
	}))
	defer plugin.Close()
	player := NewPlayer(DefaultPlayTimes, "0.0.0")
	for _, method := range []string{http.MethodPost, http.MethodPut, http.MethodDelete} {
		if _, err := player.Play(context.Background(), domain.NamedPlugin{Name: "standin", Address: plugin.URL, Key: "k"},
			domain.Asker{}, method, "/play/x", ""); err == nil {
			t.Errorf("a play was asked with %s", method)
		}
	}
	if reached.Load() != 0 {
		t.Fatalf("the plugin was asked %d times", reached.Load())
	}
}

// A play's connections are held as a question's are: no proxy, nothing
// compressed, a head of its size, a head within its time, no redirect.
func TestAPlaysTransportIsAQuestionsRules(t *testing.T) {
	player := NewPlayer(DefaultPlayTimes, "0.0.0")
	transport, is := player.client.Transport.(*http.Transport)
	if !is || transport.Proxy != nil {
		t.Fatal("a play's transport takes a proxy")
	}
	if transport.DisableCompression != true || transport.MaxResponseHeaderBytes != headBytes {
		t.Fatal("a play's transport reads more than it counts")
	}
	if transport.ResponseHeaderTimeout != domain.PlayHeadWait {
		t.Fatalf("a play's head is waited for %s", transport.ResponseHeaderTimeout)
	}
	if player.client.CheckRedirect == nil {
		t.Fatal("a play's redirect is followed")
	}
}
