package plugins

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"slices"
	"strconv"
	"strings"
	"time"

	"ecran.live/server/internal/domain"
)

// PlayTimes are how long a plugin is given for a play.
type PlayTimes struct {
	// Head is how long its answer's head may take: a plugin may hold it
	// while it fetches the bytes from elsewhere.
	Head time.Duration
	// Stall is how long its bytes may stop once they have begun.
	Stall time.Duration
	// Connect is how long a connection to it may take.
	Connect time.Duration
}

// DefaultPlayTimes are the times the server runs with.
var DefaultPlayTimes = PlayTimes{Head: domain.PlayHeadWait, Stall: domain.PlayStall, Connect: domain.PluginConnectWait}

// playMethods are what a version's path is asked with: its bytes, or what
// they would be. Nothing else is asked of it.
var playMethods = []string{http.MethodGet, http.MethodHead}

// playIdle is how many connections to one plugin are kept for the next play
// once a play is done with them.
const playIdle = 16

// errStalled is why a play's request was ended when its bytes stopped.
var errStalled = errors.New("the plugin's bytes stopped")

// Player asks plugins for their versions' bytes. A play holds a connection
// for hours, so plays have connections of their own, and are not counted
// among a plugin's questions: a plugin with plays flowing is still asked
// what there is to play. The rules are the questions' own: held to this
// machine or the home's network at every connection, no proxy, no redirect,
// nothing compressed, a head of 16 KiB.
type Player struct {
	client  *http.Client
	times   PlayTimes
	version string
}

// NewPlayer is a player with its times. version is the server's, for the
// User-Agent.
func NewPlayer(times PlayTimes, version string) *Player {
	dialer := &net.Dialer{Timeout: times.Connect, ControlContext: onThisMachine}
	transport := &http.Transport{
		// No proxy, whatever the environment says: the key would be sent to
		// it.
		Proxy:       nil,
		DialContext: dialer.DialContext,
		// The bytes are sent on as they came, and counted so.
		DisableCompression:     true,
		MaxResponseHeaderBytes: headBytes,
		ResponseHeaderTimeout:  times.Head,
		MaxIdleConnsPerHost:    playIdle,
		IdleConnTimeout:        90 * time.Second,
	}
	return &Player{
		client: &http.Client{
			Transport: transport,
			// A redirect is not followed, and not sent on: a version's bytes
			// come from the plugin that gave it, or not at all.
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
		times:   times,
		version: version,
	}
}

// Play asks a plugin for a version's bytes: the whole, or one range. The
// plugin is told the key, the range, and what every question tells it of
// the device: its mark, its address, its player. Its answer is held to the
// server's short list, or it is an error.
func (p *Player) Play(parent context.Context, plugin domain.NamedPlugin, asker domain.Asker, method, path, byteRange string) (domain.PlayAnswer, error) {
	if !slices.Contains(playMethods, method) {
		return domain.PlayAnswer{}, fmt.Errorf("a play is not asked with %s", method)
	}
	ctx, cancel := context.WithCancelCause(parent)
	request, err := http.NewRequestWithContext(ctx, method, plugin.Address+path, nil)
	if err != nil {
		cancel(nil)
		return domain.PlayAnswer{}, err
	}
	request.Header.Set("Authorization", "Bearer "+plugin.Key)
	request.Header.Set("User-Agent", "Ecran-server/"+p.version)
	request.Header.Set("Accept-Encoding", "identity")
	if byteRange != "" {
		request.Header.Set("Range", byteRange)
	}
	request.Header.Set("Ecran-Device-Mark", asker.Mark)
	request.Header.Set("Ecran-Device-Address", asker.Address)
	request.Header.Set("Ecran-Device-Player", asker.Player)

	response, err := p.client.Do(request)
	if err != nil {
		cancel(nil)
		return domain.PlayAnswer{}, playFailure(parent, err)
	}
	answer, err := heldToTheList(method, response)
	if err != nil || answer.Status == http.StatusRequestedRangeNotSatisfiable || method == http.MethodHead {
		response.Body.Close()
		cancel(nil)
		return answer, err
	}
	answer.Body = &flowing{body: response.Body, parent: parent, ctx: ctx, cancel: cancel, stall: p.times.Stall,
		timer: time.AfterFunc(p.times.Stall, func() { cancel(errStalled) })}
	return answer, nil
}

// heldToTheList is a plugin's answer to a play, as the server sends it on:
// a status of three, a length, a range, a type of a few. A plugin's word
// for what went wrong is one of four; anything else is no answer.
func heldToTheList(method string, response *http.Response) (domain.PlayAnswer, error) {
	switch response.StatusCode {
	case http.StatusOK, http.StatusPartialContent, http.StatusRequestedRangeNotSatisfiable:
	case http.StatusForbidden:
		return domain.PlayAnswer{}, domain.ErrPlayRefused
	case http.StatusNotFound, http.StatusGone:
		return domain.PlayAnswer{}, domain.ErrVersionGone
	case http.StatusServiceUnavailable:
		return domain.PlayAnswer{}, domain.ErrNotYet
	default:
		return domain.PlayAnswer{}, fmt.Errorf("%w: it answered a play %d", domain.ErrPluginWrong, response.StatusCode)
	}
	if coding := response.Header.Get("Content-Encoding"); coding != "" && !strings.EqualFold(coding, "identity") {
		return domain.PlayAnswer{}, fmt.Errorf("%w: it sent a play's bytes compressed", domain.ErrPluginWrong)
	}
	answer := domain.PlayAnswer{Status: response.StatusCode}
	switch response.StatusCode {
	case http.StatusRequestedRangeNotSatisfiable:
		size, ok := domain.ReadUnsatisfied(response.Header.Get("Content-Range"))
		if !ok {
			return domain.PlayAnswer{}, fmt.Errorf("%w: its 416 names no size", domain.ErrPluginWrong)
		}
		answer.Range = "bytes */" + strconv.FormatInt(size, 10)
		return answer, nil
	case http.StatusOK:
		if response.ContentLength < 0 {
			return domain.PlayAnswer{}, fmt.Errorf("%w: it gave a play no length", domain.ErrPluginWrong)
		}
		answer.Length = response.ContentLength
	case http.StatusPartialContent:
		first, last, size, ok := domain.ReadContentRange(response.Header.Get("Content-Range"))
		if !ok || response.ContentLength != last-first+1 {
			return domain.PlayAnswer{}, fmt.Errorf("%w: its 206 has no range, or a length that is not its range's", domain.ErrPluginWrong)
		}
		answer.Length = response.ContentLength
		answer.Range = fmt.Sprintf("bytes %d-%d/%d", first, last, size)
	}
	kind, ok := domain.ReadPlayType(response.Header.Get("Content-Type"))
	if !ok {
		return domain.PlayAnswer{}, fmt.Errorf("%w: it said a play's bytes are not a film's", domain.ErrPluginWrong)
	}
	answer.Type = kind
	return answer, nil
}

// playFailure is what a play that had no head comes to.
func playFailure(parent context.Context, err error) error {
	var timeout net.Error
	switch {
	case errors.Is(err, domain.ErrNotOnThisMachine):
		return domain.ErrNotOnThisMachine
	case parent.Err() != nil:
		return context.Cause(parent)
	case errors.As(err, &timeout) && timeout.Timeout():
		return domain.ErrPluginSlow
	}
	return domain.ErrPluginSilent
}

// flowing is a play's bytes from its plugin. Reading it fails where the
// plugin ends short of its length, or its bytes stop for the stall's time;
// and where the device left or the play was cut, with the reason for it.
type flowing struct {
	body   io.ReadCloser
	parent context.Context
	ctx    context.Context
	cancel context.CancelCauseFunc
	stall  time.Duration
	timer  *time.Timer
}

func (f *flowing) Read(p []byte) (int, error) {
	n, err := f.body.Read(p)
	if n > 0 {
		f.timer.Reset(f.stall)
	}
	if err == nil || errors.Is(err, io.EOF) {
		return n, err
	}
	switch {
	case f.parent.Err() != nil:
		return n, context.Cause(f.parent)
	case errors.Is(context.Cause(f.ctx), errStalled):
		return n, fmt.Errorf("%w: its bytes stopped", domain.ErrPluginSlow)
	case errors.Is(err, io.ErrUnexpectedEOF):
		return n, fmt.Errorf("%w: it ended a play short of its length", domain.ErrPluginWrong)
	}
	return n, fmt.Errorf("%w: its connection was cut", domain.ErrPluginSilent)
}

func (f *flowing) Close() error {
	f.timer.Stop()
	f.cancel(nil)
	return f.body.Close()
}
