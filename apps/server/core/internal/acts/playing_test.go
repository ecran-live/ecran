package acts_test

import (
	"context"
	"errors"
	"testing"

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
