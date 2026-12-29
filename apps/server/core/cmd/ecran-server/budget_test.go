//go:build budget

// The budgets of a play, measured on this machine's loopback: the server and
// the stand-in each built and run as a program of its own, so that the
// server's processor and memory are read from outside, as any program's
// are. Neither go test nor the CI runs it:
//
//	go test -tags budget -run TestBudgets -v -timeout 15m ./cmd/ecran-server
//
// It makes the owner, turns the stand-in on, pairs four devices (two plays
// each: eight films), and takes each row against the stand-in asked
// directly: a list's extra hop at the app; a seek's first byte, a new
// connection each, with eight films flowing; the server's processor for a
// film; an answer held 30 s before its first byte, held mid-file, and a
// device that stops reading for 30 s; 500 devices leaving mid-range; the
// server's own memory. Encryption is not measured: the server makes none.
package main

import (
	"bytes"
	"context"
	json "encoding/json/v2"
	"fmt"
	"io"
	"math/rand/v2"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"sync"
	"testing"
	"time"

	"ecran.live/server/internal/contract"
)

const (
	filmRate   = 12 << 20 // bytes a second a film is read at
	films      = 8
	seeksASec  = 200
	seekBytes  = 64 << 10
	window     = 20 * time.Second
	held       = 30 * time.Second
	leavings   = 500
	listAsked  = 300
	filmBytes  = 1_500_000_000
	tallBytes  = 4_000_000_000
	firstCode  = 48291350
	filmPath   = "/play/tt0063350/"
	listenWait = 20 * time.Second
)

// program is one of the two, running.
type program struct {
	cmd  *exec.Cmd
	out  *bytes.Buffer
	mu   *sync.Mutex
	addr string
}

func (p program) text() string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.out.String()
}

type lockedWriter struct {
	mu  *sync.Mutex
	buf *bytes.Buffer
}

func (w lockedWriter) Write(b []byte) (int, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.buf.Write(b)
}

func build(t *testing.T, dir, name, pkg string) string {
	t.Helper()
	out := filepath.Join(dir, name)
	command := exec.Command(filepath.Join(runtime.GOROOT(), "bin", "go"), "build", "-o", out, pkg)
	if text, err := command.CombinedOutput(); err != nil {
		t.Fatalf("building %s: %v\n%s", name, err, text)
	}
	return out
}

// launch runs a program until the test ends, and waits for the line that
// says where it listens.
func launch(t *testing.T, env []string, path string, args ...string) program {
	t.Helper()
	p := program{cmd: exec.Command(path, args...), out: &bytes.Buffer{}, mu: &sync.Mutex{}}
	p.cmd.Env = env
	p.cmd.Stderr = lockedWriter{p.mu, p.out}
	if err := p.cmd.Start(); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { p.cmd.Process.Kill(); p.cmd.Wait() })
	deadline := time.Now().Add(listenWait)
	for time.Now().Before(deadline) {
		for _, line := range strings.Split(p.text(), "\n") {
			if _, after, found := strings.Cut(line, "listens on "); found {
				p.addr = strings.Fields(after)[0]
				p.addr = strings.TrimSuffix(p.addr, ",")
				return p
			}
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("%s did not listen: %s", path, p.text())
	return p
}

func freePort(t *testing.T) string {
	t.Helper()
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	return l.Addr().String()
}

// ps is a field of ps(1) for a process: its processor time in seconds, or
// its resident memory in MB.
func cpuSeconds(t *testing.T, pid int) float64 {
	t.Helper()
	out, err := exec.Command("ps", "-o", "time=", "-p", strconv.Itoa(pid)).Output()
	if err != nil {
		t.Fatal(err)
	}
	// [[dd-]hh:]mm:ss.cc
	text := strings.TrimSpace(string(out))
	var seconds float64
	if days, rest, found := strings.Cut(text, "-"); found {
		d, _ := strconv.ParseFloat(days, 64)
		seconds += d * 86400
		text = rest
	}
	parts := strings.Split(text, ":")
	for _, part := range parts {
		v, _ := strconv.ParseFloat(part, 64)
		seconds = seconds*60 + v
	}
	return seconds
}

func rssMB(t *testing.T, pid int) float64 {
	t.Helper()
	out, err := exec.Command("ps", "-o", "rss=", "-p", strconv.Itoa(pid)).Output()
	if err != nil {
		t.Fatal(err)
	}
	kb, _ := strconv.ParseFloat(strings.TrimSpace(string(out)), 64)
	return kb / 1024
}

// established is how many of a process's TCP connections are open.
func established(t *testing.T, pid int) int {
	t.Helper()
	out, _ := exec.Command("lsof", "-nP", "-a", "-p", strconv.Itoa(pid), "-iTCP", "-sTCP:ESTABLISHED").Output()
	lines := strings.Split(strings.TrimSpace(string(out)), "\n")
	if len(lines) <= 1 {
		return 0
	}
	return len(lines) - 1
}

func percentile(samples []time.Duration, p float64) time.Duration {
	if len(samples) == 0 {
		return 0
	}
	sorted := slices.Clone(samples)
	slices.Sort(sorted)
	return sorted[min(len(sorted)-1, int(float64(len(sorted))*p))]
}

func ms(d time.Duration) string { return fmt.Sprintf("%.2f ms", float64(d.Microseconds())/1000) }

// a play's address and how it is asked: through the server, or of the
// stand-in directly with its key.
type target struct {
	url     string
	headers map[string]string
	size    int64
}

var fresh = &http.Client{Transport: &http.Transport{DisableKeepAlives: true, DisableCompression: true, Proxy: nil, TLSClientConfig: anyKey.TLSClientConfig}}

// film reads a play at filmRate until ctx ends, and says how many bytes it
// read and what ended it.
func film(ctx context.Context, at target) (int64, error) {
	request, _ := http.NewRequestWithContext(ctx, http.MethodGet, at.url, nil)
	for name, value := range at.headers {
		request.Header.Set(name, value)
	}
	request.Header.Set("Range", "bytes=0-")
	answer, err := fresh.Do(request)
	if err != nil {
		return 0, err
	}
	defer answer.Body.Close()
	if answer.StatusCode != http.StatusPartialContent {
		return 0, fmt.Errorf("status %d", answer.StatusCode)
	}
	buffer := make([]byte, 64<<10)
	began := time.Now()
	var got int64
	for ctx.Err() == nil {
		if ahead := time.Duration(float64(got)/filmRate*float64(time.Second)) - time.Since(began); ahead > 0 {
			select {
			case <-time.After(ahead):
			case <-ctx.Done():
			}
			continue
		}
		n, err := answer.Body.Read(buffer)
		got += int64(n)
		if err != nil {
			if ctx.Err() != nil {
				return got, nil
			}
			return got, err
		}
	}
	return got, nil
}

// seek asks for seekBytes at a place, on a new connection, and says when
// the first byte of them came.
func seek(at target, from int64) (time.Duration, error) {
	request, _ := http.NewRequest(http.MethodGet, at.url, nil)
	for name, value := range at.headers {
		request.Header.Set(name, value)
	}
	request.Header.Set("Range", fmt.Sprintf("bytes=%d-%d", from, from+seekBytes-1))
	began := time.Now()
	answer, err := fresh.Do(request)
	if err != nil {
		return 0, err
	}
	defer answer.Body.Close()
	one := make([]byte, 1)
	if _, err := io.ReadFull(answer.Body, one); err != nil {
		return 0, fmt.Errorf("status %d: %v", answer.StatusCode, err)
	}
	first := time.Since(began)
	_, err = io.Copy(io.Discard, answer.Body)
	return first, err
}

// load is eight films and seeksASec seeks a second among them (or none),
// for the window; it says the seeks' first bytes and what failed.
func load(t *testing.T, targets []target, seeksToo bool) ([]time.Duration, int) {
	t.Helper()
	ctx, stop := context.WithTimeout(context.Background(), window)
	defer stop()
	var group sync.WaitGroup
	var mu sync.Mutex
	failed := 0
	for _, at := range targets {
		group.Go(func() {
			if _, err := film(ctx, at); err != nil {
				mu.Lock()
				failed++
				mu.Unlock()
				t.Logf("a film: %v", err)
			}
		})
	}
	time.Sleep(time.Second)
	var firsts []time.Duration
	tick := time.NewTicker(time.Second / seeksASec)
	defer tick.Stop()
	var seeks sync.WaitGroup
	for ctx.Err() == nil {
		select {
		case <-tick.C:
		case <-ctx.Done():
			continue
		}
		if !seeksToo {
			continue
		}
		at := targets[rand.IntN(len(targets))]
		from := rand.Int64N(at.size - seekBytes)
		seeks.Go(func() {
			first, err := seek(at, from)
			mu.Lock()
			defer mu.Unlock()
			if err != nil {
				failed++
				return
			}
			firsts = append(firsts, first)
		})
	}
	seeks.Wait()
	group.Wait()
	return firsts, failed
}

func TestBudgets(t *testing.T) {
	dir := t.TempDir()
	server := build(t, dir, "ecran-server", ".")
	standinPath := build(t, dir, "ecran-standin", "../ecran-standin")
	keys := filepath.Join(dir, "keys")
	os.Mkdir(keys, 0o700)
	for _, name := range []string{"standin", "held", "paused"} {
		os.WriteFile(filepath.Join(keys, name), []byte(pluginKey+"\n"), 0o600)
	}
	base := []string{"PATH=" + os.Getenv("PATH"), "HOME=" + os.Getenv("HOME")}
	honest := launch(t, base, standinPath, "-key-file", filepath.Join(keys, "standin"), "-listen", freePort(t))
	holding := launch(t, base, standinPath, "-key-file", filepath.Join(keys, "held"), "-listen", freePort(t),
		"-behave", "slow", "-delay", held.String(), "-in-plays-alone")
	pausing := launch(t, base, standinPath, "-key-file", filepath.Join(keys, "paused"), "-listen", freePort(t),
		"-behave", "stalls", "-delay", held.String(), "-in-plays-alone")
	data := filepath.Join(dir, "data")
	os.Mkdir(data, 0o700)
	srv := launch(t, append(base, "ECRAN_DATA_DIR="+data, "ECRAN_LISTEN=127.0.0.1:0", "ECRAN_PLUGIN_KEYS="+keys,
		"ECRAN_PLUGINS=standin=http://"+honest.addr+",held=http://"+holding.addr+",paused=http://"+pausing.addr), server)
	pid := srv.cmd.Process.Pid
	time.Sleep(time.Second)
	idle := rssMB(t, pid)
	address := srv.addr
	t.Logf("the server listens on %s; idle, %.1f MB", address, idle)

	// The owner, the stand-in turned on, four devices paired.
	var word string
	for _, line := range strings.Split(srv.text(), "\n") {
		if strings.HasPrefix(line, "    ") && strings.TrimSpace(line) != "" {
			word = strings.TrimSpace(line)
		}
	}
	const pass = "a+long+enough+password"
	page := map[string]string{"Origin": "http://" + address}
	claimed, _ := send(t, http.MethodPost, address, "/claim", "application/x-www-form-urlencoded", "word="+word+"&password="+pass+"&again="+pass, page)
	if len(claimed.Cookies()) == 0 {
		t.Fatalf("the claim: %d", claimed.StatusCode)
	}
	page["Cookie"] = claimed.Cookies()[0].Name + "=" + claimed.Cookies()[0].Value
	turnOn := func(name string) {
		if on, _ := send(t, http.MethodPost, address, "/plugins/on", "application/x-www-form-urlencoded", "name="+name, page); on.StatusCode != http.StatusSeeOther {
			t.Fatalf("turning %s on: %d", name, on.StatusCode)
		}
	}
	turnOn("standin")
	var credentials []string
	for i := range films / 2 {
		credentials = append(credentials, pairOver(t, address, page["Cookie"], strconv.Itoa(firstCode+i), "A device").Credential)
	}

	// A list's extra hop, at the app: the same question through the server
	// and of the stand-in directly, each on a connection kept.
	kept := &http.Client{Transport: &http.Transport{Proxy: nil, MaxIdleConnsPerHost: 4, TLSClientConfig: anyKey.TLSClientConfig}}
	asked, _ := json.Marshal(contract.VersionsAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}}})
	pluginAsked, _ := json.Marshal(contract.PluginVersionsAsk{Title: contract.Title{Kind: "movie", IDs: contract.IDs{IMDb: "tt0063350"}},
		Device: contract.PluginDevice{Mark: "Ptm-2_m4e5EfS2CmQThvRg", Address: "127.0.0.1", Player: "tvos"}, MayDownload: true})
	list := func(at, credential string, body []byte) time.Duration {
		request, _ := http.NewRequest(http.MethodPost, at, bytes.NewReader(body))
		request.Header.Set("Content-Type", "application/json")
		request.Header.Set("Authorization", "Bearer "+credential)
		began := time.Now()
		answer, err := kept.Do(request)
		if err != nil {
			t.Fatal(err)
		}
		io.Copy(io.Discard, answer.Body)
		answer.Body.Close()
		if answer.StatusCode != http.StatusOK {
			t.Fatalf("a list: %d", answer.StatusCode)
		}
		return time.Since(began)
	}
	var through, direct []time.Duration
	for i := range listAsked + 20 {
		d := list("http://"+honest.addr+"/v1/versions", pluginKey, pluginAsked)
		s := list("https://"+address+"/v1/versions", credentials[0], asked)
		if i >= 20 {
			direct, through = append(direct, d), append(through, s)
		}
	}
	hop50 := percentile(through, 0.5) - percentile(direct, 0.5)
	hop95 := percentile(through, 0.95) - percentile(direct, 0.95)
	t.Logf("A LIST: direct %s / %s; through %s / %s (p50 / p95); the hop %s / %s; budget 2 ms / 10 ms",
		ms(percentile(direct, 0.5)), ms(percentile(direct, 0.95)), ms(percentile(through, 0.5)), ms(percentile(through, 0.95)), ms(hop50), ms(hop95))
	if hop50 > 2*time.Millisecond || hop95 > 10*time.Millisecond {
		t.Error("OVER: a list's hop")
	}

	// Eight films, two a device, through the server; and the same eight of
	// the stand-in directly.
	var throughFilms, directFilms []target
	for _, credential := range credentials {
		var versions contract.Versions
		_, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked), map[string]string{"Authorization": "Bearer " + credential})
		if err := json.Unmarshal(body, &versions); err != nil || len(versions.Versions) != 2 {
			t.Fatalf("versions: %v %s", err, body)
		}
		for i, version := range versions.Versions {
			reference, _ := version.Play.MarshalText()
			size := int64(tallBytes)
			height := "2160"
			if i == 1 {
				size, height = filmBytes, "1080"
			}
			throughFilms = append(throughFilms, target{url: "https://" + address + "/v1/play/" + string(reference), size: size})
			directFilms = append(directFilms, target{url: "http://" + honest.addr + filmPath + height, size: size,
				headers: map[string]string{"Authorization": "Bearer " + pluginKey}})
		}
	}
	firstsDirect, failedDirect := load(t, directFilms, true)
	cpuBefore := cpuSeconds(t, pid)
	began := time.Now()
	firstsThrough, failedThrough := load(t, throughFilms, true)
	cpuSeeks := (cpuSeconds(t, pid) - cpuBefore) / time.Since(began).Seconds()
	loaded := rssMB(t, pid)
	// The films alone, once their places are free again.
	time.Sleep(6 * time.Second)
	cpuBefore = cpuSeconds(t, pid)
	began = time.Now()
	if _, failed := load(t, throughFilms, false); failed != 0 {
		t.Errorf("%d films failed", failed)
	}
	cpu := (cpuSeconds(t, pid) - cpuBefore) / time.Since(began).Seconds()
	t.Logf("A SEEK'S FIRST BYTE, %d films at %d MB/s and %d seeks a second: direct %s / %s; through %s / %s (p50 / p95; %d and %d seeks); failed %d and %d; budget 3 ms",
		films, filmRate>>20, seeksASec, ms(percentile(firstsDirect, 0.5)), ms(percentile(firstsDirect, 0.95)),
		ms(percentile(firstsThrough, 0.5)), ms(percentile(firstsThrough, 0.95)), len(firstsDirect), len(firstsThrough), failedDirect, failedThrough)
	t.Logf("THE PROCESSOR: %.1f%% of a core for %d films alone, %.2f%% a film (budget 2%% a film); %.1f%% with the seeks too",
		cpu*100, films, cpu*100/films, cpuSeeks*100)
	t.Logf("THE MEMORY: %.1f MB idle; %.1f MB under %d films", idle, loaded, films)
	if percentile(firstsThrough, 0.95) > 3*time.Millisecond || failedThrough > 0 {
		t.Error("OVER: a seek's first byte, or a seek or a film that failed")
	}
	if cpu/films > 0.02 {
		t.Error("OVER: the processor a film")
	}

	// Held 30 s before the first byte; held mid-file; a device that stops
	// reading for 30 s. Each through the server and directly, all at once.
	// The films' plays keep their places a moment after they end.
	time.Sleep(6 * time.Second)
	turnOn("held")
	turnOn("paused")
	// A device a play, each its version of one of the three plugins (in the
	// operator's order: the stand-in's two, the holding one's, the pausing
	// one's).
	playOf := func(device, i int) target {
		var versions contract.Versions
		_, body := send(t, http.MethodPost, address, "/v1/versions", "application/json", string(asked),
			map[string]string{"Authorization": "Bearer " + credentials[device]})
		if err := json.Unmarshal(body, &versions); err != nil || len(versions.Versions) != 6 {
			t.Fatalf("versions of three: %v %s", err, body)
		}
		reference, _ := versions.Versions[i].Play.MarshalText()
		return target{url: "https://" + address + "/v1/play/" + string(reference), size: filmBytes}
	}
	heldPlay, pausedPlay, stoppedPlay := playOf(1, 3), playOf(2, 5), playOf(3, 1)
	keyed := func(addr string) target {
		return target{url: "http://" + addr + filmPath + "1080", size: filmBytes, headers: map[string]string{"Authorization": "Bearer " + pluginKey}}
	}
	// What each does: its bytes, read after a hold of its own where it
	// stops reading; it says whether the bytes came and how long it took.
	hold := func(at target, stopReading bool) string {
		request, _ := http.NewRequest(http.MethodGet, at.url, nil)
		for name, value := range at.headers {
			request.Header.Set(name, value)
		}
		began := time.Now()
		answer, err := fresh.Do(request)
		if err != nil {
			return "failed: " + err.Error()
		}
		defer answer.Body.Close()
		buffer := make([]byte, 1<<20)
		if _, err := io.ReadFull(answer.Body, buffer); err != nil {
			return fmt.Sprintf("failed at the first MiB after %s: %d %v", time.Since(began).Round(time.Millisecond), answer.StatusCode, err)
		}
		if stopReading {
			time.Sleep(held)
		}
		if _, err := io.ReadFull(answer.Body, buffer); err != nil {
			return fmt.Sprintf("failed at the second MiB after %s: %v", time.Since(began).Round(time.Millisecond), err)
		}
		return fmt.Sprintf("passed, two MiB in %s", time.Since(began).Round(time.Millisecond))
	}
	rows := map[string]*string{}
	var holds sync.WaitGroup
	for name, run := range map[string]func() string{
		"held before its first byte, through":  func() string { return hold(heldPlay, false) },
		"held before its first byte, direct":   func() string { return hold(keyed(holding.addr), false) },
		"held mid-file, through":               func() string { return hold(pausedPlay, false) },
		"held mid-file, direct":                func() string { return hold(keyed(pausing.addr), false) },
		"a device that stops reading, through": func() string { return hold(stoppedPlay, true) },
		"a device that stops reading, direct":  func() string { return hold(keyed(honest.addr), true) },
	} {
		result := new(string)
		rows[name] = result
		holds.Go(func() { *result = run() })
	}
	holds.Wait()
	for _, name := range slices.Sorted(func(yield func(string) bool) {
		for name := range rows {
			if !yield(name) {
				return
			}
		}
	}) {
		t.Logf("HELD 30 s, %s: %s", name, *rows[name])
		if !strings.HasPrefix(*rows[name], "passed") {
			t.Errorf("OVER: held 30 s, %s", name)
		}
	}

	// 500 devices leaving mid-range: each asks for the rest of a film from
	// a place, takes 64 KiB, and leaves. Nothing is left open after.
	time.Sleep(6 * time.Second)
	before := established(t, pid)
	var leave sync.WaitGroup
	slots := make(chan struct{}, 48)
	var mu sync.Mutex
	left, refused := 0, 0
	for i := range leavings {
		at := throughFilms[i%len(throughFilms)]
		slots <- struct{}{}
		leave.Go(func() {
			defer func() { <-slots }()
			request, _ := http.NewRequest(http.MethodGet, at.url, nil)
			request.Header.Set("Range", fmt.Sprintf("bytes=%d-", rand.Int64N(at.size/2)))
			answer, err := fresh.Do(request)
			if err != nil {
				return
			}
			io.ReadFull(answer.Body, make([]byte, 64<<10))
			answer.Body.Close()
			mu.Lock()
			defer mu.Unlock()
			if answer.StatusCode == http.StatusPartialContent {
				left++
			} else {
				refused++
			}
		})
	}
	leave.Wait()
	time.Sleep(2 * time.Second)
	after := established(t, pid)
	t.Logf("500 LEAVINGS: %d left mid-range, %d refused (a play's eight connections at once); the server's open connections %d before, %d after (to the stand-in kept for reuse among them)",
		left, refused, before, after)
	// What is open after may be the connections to the stand-in that the
	// server keeps for the next play, sixteen at most.
	if after > before+16 {
		t.Error("OVER: connections left open after the leavings")
	}
	if answer, err := fresh.Get(throughFilms[0].url); err != nil || answer.StatusCode != http.StatusOK {
		t.Errorf("a play after the leavings: %v", err)
	} else {
		answer.Body.Close()
	}
}
