// Package plugins asks the service plugins the operator named, over HTTP.
//
// A plugin is a program on the server's machine, or the home's network,
// which the server cannot confine. So the server tells it the least that
// lets it answer, sends its key to it and to nothing else, and takes from it
// only answers of their kind: read within a time and a size, copied member
// by member into the server's own types, each member held to its bounds.
// What a plugin says that is not asked for goes nowhere; its own words never
// reach a device, the log or the owner's page as anything but text.
package plugins

import (
	"bytes"
	"context"
	json "encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"mime"
	"net"
	"net/http"
	"net/netip"
	"sync"
	"syscall"
	"time"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// Times are how long a plugin is given, a kind each.
type Times struct {
	Versions, Rows, Skip, Started, About, Connect time.Duration
}

// DefaultTimes are the times the server runs with.
var DefaultTimes = Times{
	Versions: domain.VersionsWait,
	Rows:     domain.RowsWait,
	Skip:     domain.SkipWait,
	Started:  domain.StartedWait,
	About:    domain.AboutWait,
	Connect:  domain.PluginConnectWait,
}

// The paths a plugin answers, as its side of the contract has them.
const (
	aboutPath    = "/v1/plugin"
	versionsPath = "/v1/versions"
	skipPath     = "/v1/skip"
	startedPath  = "/v1/started"
	rowsPath     = "/v1/rows"
)

// headBytes is the most read of an answer's head.
const headBytes = 16 << 10

// Caller asks plugins.
type Caller struct {
	client  *http.Client
	times   Times
	version string

	mu   sync.Mutex
	busy map[string]int
}

// New is a caller with its times. version is the server's, for the
// User-Agent.
func New(times Times, version string) *Caller {
	dialer := &net.Dialer{Timeout: times.Connect, ControlContext: onThisMachine}
	transport := &http.Transport{
		// No proxy, whatever the environment says: a plugin's name would be
		// sent to it, and the key with it.
		Proxy:       nil,
		DialContext: dialer.DialContext,
		// An answer is read as it was sent, and counted so.
		DisableCompression:     true,
		MaxResponseHeaderBytes: headBytes,
		MaxIdleConnsPerHost:    domain.PluginQuestionsAtOnce,
		IdleConnTimeout:        90 * time.Second,
	}
	return &Caller{
		client: &http.Client{
			Transport: transport,
			// A redirect is not followed: Go's client would send it the key
			// again, to another port of the same host. It is no answer.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		times:   times,
		version: version,
		busy:    map[string]int{},
	}
}

// onThisMachine holds a connection to the address it is about to be made
// to, after any name was looked up: whatever a name says, the server
// connects to this machine or the home's network, and nowhere else.
func onThisMachine(_ context.Context, network, address string, _ syscall.RawConn) error {
	if network != "tcp4" && network != "tcp6" {
		return domain.ErrNotOnThisMachine
	}
	host, _, err := net.SplitHostPort(address)
	if err != nil {
		return domain.ErrNotOnThisMachine
	}
	ip, err := netip.ParseAddr(host)
	if err != nil || !domain.PluginMayBeAt(ip) {
		return domain.ErrNotOnThisMachine
	}
	return nil
}

// take counts a question to a plugin, and says whether it may be asked.
func (c *Caller) take(name string) bool {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.busy[name] >= domain.PluginQuestionsAtOnce {
		return false
	}
	c.busy[name]++
	return true
}

func (c *Caller) give(name string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.busy[name]--
}

// ask is one question to a plugin, and its answer read into answer: within
// wait, at most most bytes, a status of 200 and JSON. Where answer is nil,
// the plugin is told something and its answer is only its status.
func (c *Caller) ask(ctx context.Context, plugin domain.NamedPlugin, wait time.Duration, method, path string, question any, most int64, answer any) error {
	if !c.take(plugin.Name) {
		return domain.ErrPluginBusy
	}
	defer c.give(plugin.Name)
	ctx, cancel := context.WithTimeout(ctx, wait)
	defer cancel()

	var body io.Reader
	if question != nil {
		data, err := json.Marshal(question)
		if err != nil {
			return err
		}
		body = bytes.NewReader(data)
	}
	request, err := http.NewRequestWithContext(ctx, method, plugin.Address+path, body)
	if err != nil {
		return err
	}
	request.Header.Set("Authorization", "Bearer "+plugin.Key)
	request.Header.Set("Accept", "application/json")
	request.Header.Set("User-Agent", "Ecran-server/"+c.version)
	if question != nil {
		request.Header.Set("Content-Type", "application/json")
	}

	response, err := c.client.Do(request)
	if err != nil {
		return failure(ctx, err)
	}
	defer response.Body.Close()

	if answer == nil {
		if response.StatusCode != http.StatusNoContent && response.StatusCode != http.StatusOK {
			return fmt.Errorf("%w: it answered %d", domain.ErrPluginWrong, response.StatusCode)
		}
		io.Copy(io.Discard, io.LimitReader(response.Body, domain.SmallAnswerMaxBytes))
		return nil
	}
	if response.StatusCode != http.StatusOK {
		return fmt.Errorf("%w: it answered %d", domain.ErrPluginWrong, response.StatusCode)
	}
	if kind, _, _ := mime.ParseMediaType(response.Header.Get("Content-Type")); kind != "application/json" {
		return fmt.Errorf("%w: it did not answer JSON", domain.ErrPluginWrong)
	}
	data, err := io.ReadAll(io.LimitReader(response.Body, most+1))
	if err != nil {
		if ctx.Err() != nil {
			return domain.ErrPluginSlow
		}
		return fmt.Errorf("%w: its answer was cut short", domain.ErrPluginWrong)
	}
	if int64(len(data)) > most {
		return fmt.Errorf("%w: its answer is larger than %d bytes", domain.ErrPluginWrong, most)
	}
	if err := json.Unmarshal(data, answer); err != nil {
		return fmt.Errorf("%w: its answer is not JSON of its kind", domain.ErrPluginWrong)
	}
	return nil
}

// failure is what a request that had no answer comes to.
func failure(ctx context.Context, err error) error {
	switch {
	case errors.Is(err, domain.ErrNotOnThisMachine):
		return domain.ErrNotOnThisMachine
	case ctx.Err() != nil:
		return domain.ErrPluginSlow
	}
	return domain.ErrPluginSilent
}

// About asks a plugin what it is.
func (c *Caller) About(ctx context.Context, plugin domain.NamedPlugin) (domain.About, error) {
	var answer contract.PluginAbout
	if err := c.ask(ctx, plugin, c.times.About, http.MethodGet, aboutPath, nil, domain.SmallAnswerMaxBytes, &answer); err != nil {
		return domain.About{}, err
	}
	return copyAbout(answer)
}

// Versions asks a plugin what there is to play.
func (c *Caller) Versions(ctx context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked) ([]domain.Offer, error) {
	question := contract.PluginVersionsAsk{Title: titleOf(asked), Device: deviceOf(asker), MayDownload: asker.MayDownload}
	var answer contract.PluginVersions
	if err := c.ask(ctx, plugin, c.times.Versions, http.MethodPost, versionsPath, question, domain.PluginAnswerMaxBytes, &answer); err != nil {
		return nil, err
	}
	return copyOffers(answer.Versions), nil
}

// Skip asks a plugin where the parts of one of its versions are.
func (c *Caller) Skip(ctx context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked, path string) (domain.Skip, error) {
	question := contract.PluginPlayAsk{Title: titleOf(asked), Path: path, Device: deviceOf(asker)}
	var answer contract.Skip
	if err := c.ask(ctx, plugin, c.times.Skip, http.MethodPost, skipPath, question, domain.SmallAnswerMaxBytes, &answer); err != nil {
		return domain.Skip{}, err
	}
	return copySkip(answer), nil
}

// Started tells a plugin that one of its versions began to play.
func (c *Caller) Started(ctx context.Context, plugin domain.NamedPlugin, asker domain.Asker, asked domain.Asked, path string) error {
	question := contract.PluginPlayAsk{Title: titleOf(asked), Path: path, Device: deviceOf(asker)}
	return c.ask(ctx, plugin, c.times.Started, http.MethodPost, startedPath, question, 0, nil)
}

// Rows asks a plugin for its rows.
func (c *Caller) Rows(ctx context.Context, plugin domain.NamedPlugin, asker domain.Asker) ([]domain.Row, error) {
	question := contract.PluginRowsAsk{Device: deviceOf(asker)}
	var answer contract.PluginRows
	if err := c.ask(ctx, plugin, c.times.Rows, http.MethodPost, rowsPath, question, domain.PluginAnswerMaxBytes, &answer); err != nil {
		return nil, err
	}
	return copyRows(answer.Rows), nil
}
