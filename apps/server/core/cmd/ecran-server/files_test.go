package main

import (
	"context"
	json "encoding/json/v2"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

func TestTheServerIsToldWhetherItTakesFilePlugins(t *testing.T) {
	told := func(given string) (config, error) {
		return readConfig(env(map[string]string{"ECRAN_DATA_DIR": "/srv/ecran", "ECRAN_FILE_PLUGINS": given}))
	}
	if cfg, err := told(""); err != nil || !cfg.files {
		t.Fatalf("told nothing: %v, %v", cfg.files, err)
	}
	if cfg, err := told("off"); err != nil || cfg.files {
		t.Fatalf("switched off: %v, %v", cfg.files, err)
	}
	for _, given := range []string{"on", "0", "Off", "no", " off"} {
		if _, err := told(given); err == nil || !strings.Contains(err.Error(), "ECRAN_FILE_PLUGINS") {
			t.Errorf("ECRAN_FILE_PLUGINS=%q: %v", given, err)
		}
	}
	// And the program does not start on such a word. (Were it to start, it
	// would end at once, on its own machine and unannounced.)
	ended, end := context.WithCancel(context.Background())
	end()
	err := run(ended, env(map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_ANNOUNCE": "off", "ECRAN_FILE_PLUGINS": "yes"}), io.Discard, nil)
	if err == nil || !strings.Contains(err.Error(), "ECRAN_FILE_PLUGINS") {
		t.Errorf("a server told a word it does not take started: %v", err)
	}
}

// today is a file plugin that answers one row: named after the day it was
// told, with one film whose name is what the server said of a fetch from a
// host the file was not approved for. So one answer shows the box, what a
// file is told, and that the fetch it is handed is the server's own; and
// nothing is asked of the internet, since an address that is refused as it
// is written is looked up nowhere.
const today = `// ==ecran-plugin==
// {
//   "name": "today",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["lists.example.org"]
// }
// ==/ecran-plugin==
export async function rows(ask, host) {
  let said = "it was fetched";
  try {
    await host.fetch("https://elsewhere.example.org/list");
  } catch (error) {
    said = String(error.message);
  }
  return { rows: [{ id: "today", name: ask.date, titles: [{ kind: "movie", ids: { imdb: "tt0063350" }, name: said.slice(0, 150) }] }] };
}
`

// claimedAt makes a running program somebody's own, and gives the headers
// its owner's browser sends.
func claimedAt(t *testing.T, address string, out *safe) map[string]string {
	t.Helper()
	word := strings.TrimSpace(strings.Split(strings.SplitN(out.String(), "\n    ", 2)[1], "\n")[0])
	const pass = "a+long+enough+password"
	page := map[string]string{"Origin": "http://" + address}
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass, page)
	if claimed.StatusCode != http.StatusSeeOther {
		t.Fatalf("the claim: %d", claimed.StatusCode)
	}
	page["Cookie"] = claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value
	return page
}

// The whole of it with the program as it runs: a file is pasted at the
// page, approved with the password, tried in a box that is a child of this
// very program, and shown to a paired device.
func TestAFilePluginAtTheProgram(t *testing.T) {
	dir := t.TempDir()
	address, out := started(t, dir)
	page := claimedAt(t, address, out)
	const form = "application/x-www-form-urlencoded"
	// As a browser sends it: every line's end a carriage return and a line feed.
	sent := strings.ReplaceAll(today, "\n", "\r\n")

	shown, body := send(t, http.MethodPost, address, "/plugins/file", form, url.Values{"text": {sent}}.Encode(), page)
	if shown.StatusCode != http.StatusOK || !strings.Contains(string(body), "This file wants to ask this site") || !strings.Contains(string(body), "<code>lists.example.org</code>") {
		t.Fatalf("the file, pasted: %d %s", shown.StatusCode, body)
	}
	if kept, _ := os.ReadFile(filepath.Join(dir, "records.json")); strings.Contains(string(kept), "ecran-plugin") {
		t.Fatal("a file that was only shown is kept")
	}
	// The password was given a moment ago, at the claim: an approval
	// without it is refused all the same.
	approval := url.Values{"text": {sent}, "hash": {domain.FileHash(today)}}
	if refused, _ := send(t, http.MethodPost, address, "/plugins/file/approve", form, approval.Encode(), page); refused.StatusCode != http.StatusForbidden {
		t.Fatalf("approved without the password: %d", refused.StatusCode)
	}
	approval.Set("password", "a long enough password")
	approved, body := send(t, http.MethodPost, address, "/plugins/file/approve", form, approval.Encode(), page)
	// A wrong password makes the next one wait a moment.
	for tries := 0; approved.StatusCode == http.StatusTooManyRequests && tries < 50; tries++ {
		time.Sleep(200 * time.Millisecond)
		approved, body = send(t, http.MethodPost, address, "/plugins/file/approve", form, approval.Encode(), page)
	}
	if approved.StatusCode != http.StatusSeeOther {
		t.Fatalf("the approval: %d %s", approved.StatusCode, body)
	}
	kept, _ := os.ReadFile(filepath.Join(dir, "records.json"))
	if !strings.Contains(string(kept), `"files"`) || !strings.Contains(string(kept), domain.FileHash(today)) || !strings.Contains(string(kept), "==ecran-plugin==") {
		t.Fatalf("the records after the approval: %s", kept)
	}

	// Before it is asked a device is shown nothing of it; tried, its row.
	credential := pairOver(t, address, page["Cookie"], "48291357", "The television").Credential
	device := map[string]string{"Authorization": "Bearer " + credential}
	if answer, body := send(t, http.MethodGet, address, "/v1/rows", "", "", device); answer.StatusCode != http.StatusOK || strings.Contains(string(body), "today") {
		t.Fatalf("rows before the file was asked: %d %s", answer.StatusCode, body)
	}
	tried, body := send(t, http.MethodPost, address, "/plugins/file/try", form, "name=today", page)
	if tried.StatusCode != http.StatusSeeOther || tried.Header.Get("Location") != "/plugins#file-today" {
		t.Fatalf("the file, tried: %d %s", tried.StatusCode, body)
	}
	answer, body := send(t, http.MethodGet, address, "/v1/rows", "", "", device)
	var rows contract.Rows
	if err := json.Unmarshal(body, &rows); err != nil || answer.StatusCode != http.StatusOK || len(rows.Rows) != 1 || len(rows.Rows[0].Titles) != 1 {
		t.Fatalf("rows: %d %s", answer.StatusCode, body)
	}
	row := rows.Rows[0]
	// The row's id is told after its file's name; the file was told the day;
	// and what it was told of its fetch is the server's own sentence.
	if row.ID != "today/today" || !regexp.MustCompile(`^20\d\d-\d\d-\d\d$`).MatchString(row.Name) || row.Titles[0].IDs.IMDb != "tt0063350" ||
		!strings.Contains(row.Titles[0].Name, domain.ErrFetchHostNotApproved.Error()[:100]) {
		t.Errorf("the file's row: %+v", row)
	}
	_, list := send(t, http.MethodGet, address, "/plugins", "", "", page)
	if !strings.Contains(string(list), `id="file-today"`) || !strings.Contains(string(list), "tt0063350") || strings.Contains(string(list), "problem-line") {
		t.Errorf("the list after the try: %s", list)
	}
	// Nothing of the file is in the log.
	for _, private := range []string{"today", "elsewhere.example.org", "lists.example.org", "tt0063350"} {
		if strings.Contains(out.String(), private) {
			t.Errorf("the log holds %q: %s", private, out.String())
		}
	}

	if gone, _ := send(t, http.MethodPost, address, "/plugins/file/take-out", form, "name=today", page); gone.StatusCode != http.StatusSeeOther {
		t.Fatalf("the file, taken out: %d", gone.StatusCode)
	}
	if answer, body := send(t, http.MethodGet, address, "/v1/rows", "", "", device); answer.StatusCode != http.StatusOK || strings.Contains(string(body), "today") {
		t.Errorf("rows after the file was taken out: %d %s", answer.StatusCode, body)
	}
	if kept, _ := os.ReadFile(filepath.Join(dir, "records.json")); strings.Contains(string(kept), "ecran-plugin") {
		t.Errorf("the records after the file was taken out: %s", kept)
	}
}

// A program whose operator switched file plugins off takes none, and says so
// in its log and at its page.
func TestAProgramToldSoTakesNoFilePlugins(t *testing.T) {
	address, out := startedWith(t, map[string]string{"ECRAN_DATA_DIR": t.TempDir(), "ECRAN_LISTEN": "127.0.0.1:0", "ECRAN_FILE_PLUGINS": "off"})
	if !strings.Contains(out.String(), "file plugins are switched off") {
		t.Errorf("the log: %s", out.String())
	}
	page := claimedAt(t, address, out)
	if _, body := send(t, http.MethodGet, address, "/plugins/file", "", "", page); !strings.Contains(string(body), "switched off") || strings.Contains(string(body), "<textarea") {
		t.Errorf("the page a file is pasted into: %s", body)
	}
	pasted, _ := send(t, http.MethodPost, address, "/plugins/file", "application/x-www-form-urlencoded", url.Values{"text": {today}}.Encode(), page)
	if pasted.StatusCode != http.StatusConflict {
		t.Errorf("a file pasted: %d", pasted.StatusCode)
	}
}

// The file plugin the guide gives to paste is one the server takes, runs
// and shows: read out of the guide as a stranger would copy it.
func TestTheGuidesFilePluginIsOne(t *testing.T) {
	guide, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "docs", "server", "running.md"))
	if err != nil {
		t.Fatal(err)
	}
	// (A checkout may end the guide's lines in its system's own way.)
	_, after, found := strings.Cut(strings.ReplaceAll(string(guide), "\r\n", "\n"), "```js\n")
	block, _, closed := strings.Cut(after, "```")
	if !found || !closed {
		t.Fatal("the guide has no file to paste")
	}
	// The guide's steps are a list: its lines stand three spaces in.
	var lines []string
	for line := range strings.SplitSeq(strings.TrimRight(block, " \n"), "\n") {
		lines = append(lines, strings.TrimPrefix(line, "   "))
	}
	file := strings.Join(lines, "\n") + "\n"
	if !strings.HasPrefix(file, domain.ManifestOpens+"\n") {
		t.Fatalf("the guide's file does not begin with its head: %q", file)
	}

	address, out := started(t, t.TempDir())
	page := claimedAt(t, address, out)
	const form = "application/x-www-form-urlencoded"
	sent := strings.ReplaceAll(file, "\n", "\r\n")
	shown, body := send(t, http.MethodPost, address, "/plugins/file", form, url.Values{"text": {sent}}.Encode(), page)
	if shown.StatusCode != http.StatusOK || !strings.Contains(string(body), "<code>picks</code>") || !strings.Contains(string(body), "It names no site") {
		t.Fatalf("the guide's file, pasted: %d %s", shown.StatusCode, body)
	}
	approval := url.Values{"text": {sent}, "hash": {domain.FileHash(file)}, "password": {"a long enough password"}}
	if approved, body := send(t, http.MethodPost, address, "/plugins/file/approve", form, approval.Encode(), page); approved.StatusCode != http.StatusSeeOther {
		t.Fatalf("the guide's file, approved: %d %s", approved.StatusCode, body)
	}
	if tried, body := send(t, http.MethodPost, address, "/plugins/file/try", form, "name=picks", page); tried.StatusCode != http.StatusSeeOther {
		t.Fatalf("the guide's file, tried: %d %s", tried.StatusCode, body)
	}
	_, list := send(t, http.MethodGet, address, "/plugins", "", "", page)
	if !strings.Contains(string(list), "Picked on 20") || !strings.Contains(string(list), "tt0063350") || strings.Contains(string(list), "problem-line") {
		t.Errorf("the list after the guide's file was tried: %s", list)
	}
}
