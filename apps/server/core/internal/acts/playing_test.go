package acts_test

import (
	"context"
	"errors"
	"testing"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/doubles"
)

// T4, and two plays at once: a play is a version with bytes flowing, a
// device has two, and a device taken back or a plugin taken out has its
// plays cut at once.

func begin(t *testing.T, g *acts.Playing, reference, device, plugin string) (context.Context, func()) {
	t.Helper()
	ctx, done, err := g.Begin(reference, domain.Device{ID: device}, plugin)
	if err != nil {
		t.Fatalf("%s of %s: %v", reference, device, err)
	}
	return ctx, done
}

func TestADevicePlaysTwoVersionsAtOnce(t *testing.T) {
	clock := doubles.NewClock()
	g := acts.NewPlaying(clock)
	_, first := begin(t, g, "one", "the-television", "media")
	begin(t, g, "two", "the-television", "media")
	if _, _, err := g.Begin("three", domain.Device{ID: "the-television"}, "media"); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("a third: %v", err)
	}
	// Another device is counted apart.
	begin(t, g, "four", "the-laptop", "media")
	// A play's own next connection is let in: an app probes, a player asks
	// for ranges on several.
	_, again := begin(t, g, "one", "the-television", "media")

	// A play whose connections have all closed keeps its place a moment:
	// between two of its ranges it is still playing.
	first()
	again()
	if _, _, err := g.Begin("three", domain.Device{ID: "the-television"}, "media"); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("a third, the first between two ranges: %v", err)
	}
	clock.Advance(domain.PlayHold)
	// Then it gives its place: the app's next version, or the next episode,
	// gets in.
	begin(t, g, "three", "the-television", "media")
	if n := g.Flowing("the-television"); n != 2 {
		t.Fatalf("%d flowing", n)
	}
}

func TestAPlayHasItsConnectionsCounted(t *testing.T) {
	g := acts.NewPlaying(doubles.NewClock())
	var dones []func()
	for range domain.PlayConnectionsMost {
		_, done := begin(t, g, "one", "the-television", "media")
		dones = append(dones, done)
	}
	if _, _, err := g.Begin("one", domain.Device{ID: "the-television"}, "media"); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("one connection too many: %v", err)
	}
	// A connection's end is counted once, however often it is told.
	dones[0]()
	dones[0]()
	begin(t, g, "one", "the-television", "media")
	if _, _, err := g.Begin("one", domain.Device{ID: "the-television"}, "media"); !errors.Is(err, domain.ErrBusy) {
		t.Fatalf("one connection too many, after one ended twice: %v", err)
	}
}

func TestADeviceTakenBackHasItsPlaysCut(t *testing.T) {
	g := acts.NewPlaying(doubles.NewClock())
	television, _ := begin(t, g, "one", "the-television", "media")
	laptop, _ := begin(t, g, "two", "the-laptop", "media")
	g.EndDevice("the-television")
	if !errors.Is(context.Cause(television), domain.ErrPlayCut) {
		t.Fatalf("the television's play: %v", context.Cause(television))
	}
	if laptop.Err() != nil || g.Flowing("the-television") != 0 || g.Flowing("the-laptop") != 1 {
		t.Fatal("another device's play was cut, or the television's still counts")
	}
}

func TestAPluginTakenOutHasItsPlaysCut(t *testing.T) {
	g := acts.NewPlaying(doubles.NewClock())
	media, _ := begin(t, g, "one", "the-television", "media")
	other, _ := begin(t, g, "two", "the-television", "library")
	g.EndPlugin("media")
	if !errors.Is(context.Cause(media), domain.ErrPlayCut) || other.Err() != nil {
		t.Fatalf("media's play: %v; library's: %v", context.Cause(media), other.Err())
	}
}

// Since when nothing has played: the server's start, and then the moment
// the last connection of a play closed. While a play flows there is no such
// moment.
func TestTheCountSaysSinceWhenNothingHasPlayed(t *testing.T) {
	clock := doubles.NewClock()
	start := clock.Now()
	g := acts.NewPlaying(clock)
	if quiet := g.Quiet(); quiet.Plays || !quiet.Since.Equal(start) {
		t.Fatalf("a count that was just made: %+v", quiet)
	}
	clock.Advance(domain.InstallQuiet)
	if quiet := g.Quiet(); !quiet.Long(clock.Now()) || !quiet.Since.Equal(start) {
		t.Fatalf("nothing played since the start: %+v", quiet)
	}

	_, one := begin(t, g, "one", "the-television", "media")
	_, two := begin(t, g, "two", "the-laptop", "media")
	clock.Advance(24 * time.Hour)
	if quiet := g.Quiet(); !quiet.Plays || quiet.Long(clock.Now()) {
		t.Fatalf("two plays flow: %+v", quiet)
	}
	one()
	clock.Advance(time.Hour)
	if quiet := g.Quiet(); !quiet.Plays {
		t.Fatalf("one play still flows: %+v", quiet)
	}
	two()
	ended := clock.Now()
	// Between two of its ranges a play is still playing.
	clock.Advance(domain.PlayHold - time.Second)
	if quiet := g.Quiet(); !quiet.Plays {
		t.Fatalf("a play that closed a moment ago: %+v", quiet)
	}
	clock.Advance(time.Second)
	if quiet := g.Quiet(); quiet.Plays || !quiet.Since.Equal(ended) || quiet.Long(clock.Now()) {
		t.Fatalf("after the last play: %+v, which ended %v", quiet, ended)
	}
	clock.Advance(domain.InstallQuiet - domain.PlayHold - time.Second)
	if g.Quiet().Long(clock.Now()) {
		t.Fatal("quiet for long, a second early")
	}
	clock.Advance(time.Second)
	if !g.Quiet().Long(clock.Now()) {
		t.Fatal("not quiet for long, at its time")
	}

	// A play that was cut ends when its connection does, and not before.
	_, cut := begin(t, g, "three", "the-television", "media")
	clock.Advance(time.Minute)
	g.EndDevice("the-television")
	clock.Advance(time.Minute)
	cut()
	if quiet := g.Quiet(); quiet.Plays || !quiet.Since.Equal(clock.Now()) {
		t.Fatalf("after a play that was cut: %+v at %v", quiet, clock.Now())
	}
}
