package main

import (
	"context"
	json "encoding/json/v2"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/standin"
)

const pluginKey = "a-key-the-operator-made-for-the-server-and-the-stand-in"

// keys is a folder of plugins' keys: a file a plugin, named as the plugin.
func keys(t *testing.T, files map[string]string) string {
	t.Helper()
	dir := t.TempDir()
	for name, key := range files {
		if err := os.WriteFile(filepath.Join(dir, name), []byte(key), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	return dir
}

// T9: whoever runs the server names a plugin, its address and its key, and a
// server told something it cannot take does not start.
func TestTheServerRefusesPluginsItCannotRead(t *testing.T) {
	folder := keys(t, map[string]string{"media": pluginKey + "\n", "short": "too short\n"})
	for name, c := range map[string]struct{ plugins, keys, says string }{
		"no keys' folder":           {"media=http://127.0.0.1:32727", "", "ECRAN_PLUGIN_KEYS is not set"},
		"no key":                    {"lists=http://127.0.0.1:32727", folder, "the key of lists"},
		"a key too short":           {"short=http://127.0.0.1:32727", folder, "the key of short"},
		"a name that is not one":    {"Media=http://127.0.0.1:32727", folder, "ECRAN_PLUGINS"},
		"a name that is a path":     {"../media=http://127.0.0.1:32727", folder, "ECRAN_PLUGINS"},
		"an address elsewhere":      {"media=http://198.51.100.7:80", folder, "ECRAN_PLUGINS: media"},
		"a cloud's own address":     {"media=http://169.254.169.254:80", folder, "ECRAN_PLUGINS: media"},
		"an address over HTTPS":     {"media=https://127.0.0.1:32727", folder, "ECRAN_PLUGINS: media"},
		"an address with a path":    {"media=http://127.0.0.1:32727/v1", folder, "ECRAN_PLUGINS: media"},
		"no address":                {"media", folder, "ECRAN_PLUGINS"},
		"a name twice":              {"media=http://127.0.0.1:1,media=http://127.0.0.1:2", folder, "named twice"},
		"an address without a port": {"media=http://127.0.0.1", folder, "ECRAN_PLUGINS: media"},
	} {
		err := run(context.Background(), env(map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_PLUGINS": c.plugins, "ECRAN_PLUGIN_KEYS": c.keys}), io.Discard, nil)
		if err == nil || !strings.Contains(err.Error(), c.says) {
			t.Errorf("%s: %v", name, err)
		}
		if err != nil && strings.Contains(err.Error(), pluginKey) {
			t.Errorf("%s: the key is in what the server says", name)
		}
	}
}

// The whole of it with the program as it runs and the stand-in beside it:
// the operator names the plugin, the owner turns it on, a paired device
// asks, and the plugin answers. Nothing of it is written into the log, and
// the key is kept nowhere but its file.
func TestAPluginBesideTheServer(t *testing.T) {
	stand := standin.New(pluginKey)
	plugin := httptest.NewServer(stand)
	defer plugin.Close()
	dir := t.TempDir()
	address, out := startedWith(t, map[string]string{
		"ECRAN_DATA_DIR": dir, "ECRAN_LISTEN": "127.0.0.1:0",
		"ECRAN_PLUGINS": " standin = " + plugin.URL + " ", "ECRAN_PLUGIN_KEYS": keys(t, map[string]string{"standin": pluginKey + "\n"}),
	})
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	page := map[string]string{"Origin": "http://" + address}
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass, page)
	page["Cookie"] = claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value
	if on, _ := send(t, http.MethodPost, address, "/plugins/on", "application/x-www-form-urlencoded", "name=standin", page); on.StatusCode != http.StatusSeeOther {
		t.Fatalf("turning it on: %d", on.StatusCode)
	}
	const name = "The television"
	credential := pairOver(t, address, page["Cookie"], "48291357", name).Credential
	device := map[string]string{"Authorization": "Bearer " + credential}

	asked, _ := json.Marshal(contract.VersionsAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}}})
	answer, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked), device)
	var versions contract.Versions
	if err := json.Unmarshal(body, &versions); err != nil || answer.StatusCode != http.StatusOK || len(versions.Versions) != 2 || versions.Partial {
		t.Fatalf("versions: %d %s", answer.StatusCode, body)
	}
	play, _ := json.Marshal(contract.Reference{Play: versions.Versions[0].Play})
	if answer, body := send(t, http.MethodPost, address, "/v1/skip", "application/json", string(play), device); answer.StatusCode != http.StatusOK || !strings.Contains(string(body), `"intro"`) {
		t.Fatalf("skip: %d %s", answer.StatusCode, body)
	}
	if answer, _ := send(t, http.MethodPost, address, "/v1/started", "application/json", string(play), device); answer.StatusCode != http.StatusNoContent {
		t.Fatalf("started: %d", answer.StatusCode)
	}
	if answer, body := send(t, http.MethodGet, address, "/v1/rows", "", "", device); answer.StatusCode != http.StatusOK || !strings.Contains(string(body), `"standin/out-of-copyright"`) {
		t.Fatalf("rows: %d %s", answer.StatusCode, body)
	}
	reference, _ := versions.Versions[1].Play.MarshalText()
	answer, body = send(t, http.MethodGet, address, "/v1/play/"+string(reference), "", "", map[string]string{"Range": "bytes=1000-1099"})
	if answer.StatusCode != http.StatusPartialContent || len(body) != 100 || body[0] != standin.MadeUp(1000) || body[99] != standin.MadeUp(1099) {
		t.Fatalf("a play: %d %d", answer.StatusCode, len(body))
	}

	_, secret, _ := strings.Cut(credential, ".")
	for _, private := range []string{name, credential, secret, pluginKey, "tt0063350", plugin.URL, string(reference)} {
		if strings.Contains(out.String(), private) {
			t.Fatalf("the log holds %q: %s", private, out.String())
		}
	}
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !strings.Contains(string(kept), `"plugins"`) || !strings.Contains(string(kept), `"secret"`) || strings.Contains(string(kept), pluginKey) ||
		strings.Contains(string(kept), "tt0063350") || strings.Contains(string(kept), "Stand-in") {
		t.Fatalf("the records: %s", kept)
	}
	if heard := stand.Heard(); len(heard) != 6 || heard[0].Path != "/v1/plugin" {
		t.Fatalf("the stand-in heard %d requests", len(heard))
	}
}
