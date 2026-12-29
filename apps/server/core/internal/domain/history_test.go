package domain_test

import (
	"encoding/binary"
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of a history: a play that goes on fills it with a line for
// every word; a play of another day is lost in an older line; a device is
// named on a line of what another played; a line that reached its credits
// says less after; what was no play is a line; it grows without end; a page
// is told twice, or skips, when a line goes in between.

const (
	theTelevision = "AAAAAAAAAAAAAAAAAAAAAA"
	theMac        = "AQEBAQEBAQEBAQEBAQEBAQ"
)

// counted gives bytes that are never the same twice, so that every line of a
// test has an id of its own.
type counted struct{ n uint64 }

func (c *counted) Bytes(n int) ([]byte, error) {
	c.n++
	raw := make([]byte, n)
	binary.BigEndian.PutUint64(raw[n-8:], c.n)
	return raw, nil
}

// playedAt is the film left at a second, at a moment after noon.
func playedAt(of domain.Asked, position float64, after time.Duration) domain.Standing {
	standing, err := domain.NewStanding(of, domain.StandsLeft, position, 6000)
	if err != nil {
		panic(err)
	}
	standing.At = noon.Add(after)
	return standing
}

func watchedAt(of domain.Asked, after time.Duration) domain.Standing {
	standing, _ := domain.NewStanding(of, domain.StandsWatched, 0, 6000)
	standing.At = noon.Add(after)
	return standing
}

// heard takes words of a play into a history, and says what each did.
func heard(t *testing.T, history domain.History, random domain.Random, device string, played ...domain.Standing) (domain.History, []domain.LineChange) {
	t.Helper()
	var changes []domain.LineChange
	for _, one := range played {
		next, change, err := history.Heard(device, one, random)
		if err != nil {
			t.Fatal(err)
		}
		history, changes = next, append(changes, change)
	}
	return history, changes
}

// lines says a history in a line: each play as its title, its device's first
// letter, how far it went and from when to when, in minutes after noon.
func lines(history domain.History) string {
	var all []string
	for _, line := range history.Lines {
		far := fmt.Sprintf("%g", line.Position)
		if line.State == domain.StandsWatched {
			far = "watched"
		}
		all = append(all, fmt.Sprintf("%s %s %s %g-%g", line.IMDb, line.Device[:2], far, line.Began.Sub(noon).Minutes(), line.Heard.Sub(noon).Minutes()))
	}
	return strings.Join(all, ", ")
}

func TestAPlayIsOneLineWhileItIsHeardOf(t *testing.T) {
	random := &counted{}
	history, changes := heard(t, domain.History{}, random, theTelevision,
		playedAt(theFilm, 30, 0), playedAt(theFilm, 60, 30*time.Second), playedAt(theFilm, 600, 10*time.Minute))
	if got := lines(history); got != "tt0063350 AA 600 0-10" {
		t.Fatalf("a play that went on: %s", got)
	}
	if fmt.Sprint(changes) != fmt.Sprint([]domain.LineChange{domain.LineBegan, domain.LineWentOn, domain.LineWentOn}) {
		t.Fatalf("what each word did: %v", changes)
	}
	// Taken up after a meal, it is the same play; said twice, nothing.
	history, changes = heard(t, history, random, theTelevision,
		playedAt(theFilm, 900, 10*time.Minute+domain.LineGoesOn-time.Second), playedAt(theFilm, 900, 10*time.Minute+domain.LineGoesOn-time.Second))
	if len(history.Lines) != 1 || history.Lines[0].Position != 900 || changes[0] != domain.LineWentOn || changes[1] != domain.LineUnchanged {
		t.Fatalf("after a meal: %s %v", lines(history), changes)
	}
	// Taken up once its time is over, it is another play, and the newest
	// is first.
	last := history.Lines[0].Heard.Sub(noon)
	history, changes = heard(t, history, random, theTelevision, playedAt(theFilm, 1200, last+domain.LineGoesOn))
	if len(history.Lines) != 2 || history.Lines[0].Position != 1200 || history.Lines[1].Position != 900 || changes[0] != domain.LineBegan {
		t.Fatalf("the next day: %s %v", lines(history), changes)
	}
	if history.Lines[0].ID == history.Lines[1].ID || !domain.IsLineID(history.Lines[0].ID) {
		t.Fatalf("the lines' ids: %q %q", history.Lines[0].ID, history.Lines[1].ID)
	}
}

func TestALineIsOfOneDeviceAndOneFilm(t *testing.T) {
	random := &counted{}
	history, _ := heard(t, domain.History{}, random, theTelevision, playedAt(theFilm, 30, 0))
	history, _ = heard(t, history, random, theMac, playedAt(theFilm, 40, time.Minute))
	history, _ = heard(t, history, random, theTelevision, playedAt(theEpisode, 50, 2*time.Minute), playedAt(theFilm, 90, 3*time.Minute))
	if got := lines(history); got != "tt0108778 AA 50 2-2, tt0063350 AQ 40 1-1, tt0063350 AA 90 0-3" {
		t.Fatalf("each its own line: %s", got)
	}
	// Another episode of the series is another line too.
	other := theEpisode
	other.Episode++
	history, _ = heard(t, history, random, theTelevision, playedAt(other, 10, 4*time.Minute))
	if len(history.Lines) != 4 {
		t.Fatalf("the next episode: %s", lines(history))
	}
}

func TestALineThatSaysWatchedGoesOnSayingSo(t *testing.T) {
	random := &counted{}
	history, changes := heard(t, domain.History{}, random, theTelevision,
		playedAt(theFilm, 5900, 0), watchedAt(theFilm, time.Minute), playedAt(theFilm, 5800, 2*time.Minute), watchedAt(theFilm, 3*time.Minute))
	if got := lines(history); got != "tt0063350 AA watched 0-3" {
		t.Fatalf("wound back from its credits: %s", got)
	}
	// Coming to its credits is written at once; what follows only moves
	// when it was last heard of.
	if fmt.Sprint(changes) != fmt.Sprint([]domain.LineChange{domain.LineBegan, domain.LineBegan, domain.LineWentOn, domain.LineWentOn}) {
		t.Fatalf("what each word did: %v", changes)
	}
}

func TestWhatIsNoPlayIsNoLine(t *testing.T) {
	gone, _ := domain.NewStanding(theFilm, domain.StandsForgotten, 0, 0)
	gone.At = noon
	history, changes := heard(t, domain.History{}, &counted{}, theTelevision, gone)
	if len(history.Lines) != 0 || changes[0] != domain.LineUnchanged {
		t.Fatalf("a forgetting made a line: %s", lines(history))
	}
}

// A word that comes late, or twice a moment apart, is of the play it is
// near: it makes no second line, and takes nothing later away.
func TestALateWordIsOfThePlayItIsNear(t *testing.T) {
	random := &counted{}
	history, _ := heard(t, domain.History{}, random, theTelevision, playedAt(theFilm, 600, 10*time.Minute), playedAt(theFilm, 1200, 20*time.Minute))
	history, changes := heard(t, history, random, theTelevision, playedAt(theFilm, 900, 15*time.Minute))
	if got := lines(history); got != "tt0063350 AA 1200 10-20" || changes[0] != domain.LineUnchanged {
		t.Fatalf("a word from the middle: %s %v", got, changes)
	}
	history, changes = heard(t, history, random, theTelevision, playedAt(theFilm, 30, 0))
	if got := lines(history); got != "tt0063350 AA 1200 0-20" || changes[0] != domain.LineWentOn {
		t.Fatalf("a word from before it began: %s %v", got, changes)
	}
}

func TestTheNewestLinesStay(t *testing.T) {
	random := &counted{}
	history := domain.History{}
	for n := range domain.HistoryMost {
		history, _ = heard(t, history, random, theTelevision, playedAt(theFilm, 30, time.Duration(n+1)*24*time.Hour))
	}
	if len(history.Lines) != domain.HistoryMost || !history.Ordered() {
		t.Fatalf("%d lines", len(history.Lines))
	}
	oldest := history.Lines[domain.HistoryMost-1].ID
	// A play older than everything a full history has is no line.
	same, changes := heard(t, history, random, theTelevision, playedAt(theFilm, 30, -24*time.Hour))
	if len(same.Lines) != domain.HistoryMost || changes[0] != domain.LineUnchanged || same.Lines[domain.HistoryMost-1].ID != oldest {
		t.Fatalf("an older play: %v", changes)
	}
	// A newer one takes the oldest out.
	next, _ := heard(t, history, random, theTelevision, playedAt(theFilm, 30, time.Duration(domain.HistoryMost+1)*24*time.Hour))
	if len(next.Lines) != domain.HistoryMost || next.Lines[domain.HistoryMost-1].ID == oldest || !next.Ordered() {
		t.Fatalf("a newer play: %d lines", len(next.Lines))
	}
}

func TestAHistoryIsToldAPageAtATime(t *testing.T) {
	random := &counted{}
	history := domain.History{}
	for n := range 2*domain.HistoryToldMost + 20 {
		history, _ = heard(t, history, random, theTelevision, playedAt(theFilm, 30, time.Duration(n)*24*time.Hour))
	}
	first, more, err := history.Page("")
	if err != nil || len(first) != domain.HistoryToldMost || more == "" || !domain.IsMark(more) || first[0].ID != history.Lines[0].ID {
		t.Fatalf("the first page: %d %q %v", len(first), more, err)
	}
	// A line of the first page that goes in between moves nothing of the
	// second: the mark says where the page ended, not which line was there.
	without, _ := history.Without(first[domain.HistoryToldMost-1].ID)
	for name, from := range map[string]domain.History{"as it was": history, "without the line the mark was made at": without} {
		second, last, err := from.Page(more)
		if err != nil || len(second) != domain.HistoryToldMost || second[0].ID != history.Lines[domain.HistoryToldMost].ID {
			t.Fatalf("%s, the second page: %d %v", name, len(second), err)
		}
		third, end, err := from.Page(last)
		if err != nil || len(third) != 20 || end != "" || third[19].ID != history.Lines[len(history.Lines)-1].ID {
			t.Fatalf("%s, the last page: %d %q %v", name, len(third), end, err)
		}
	}
	// Past the last line there is nothing, and no failure.
	if none, end, err := history.Page("0-" + history.Lines[0].ID); err != nil || len(none) != 0 || end != "" {
		t.Fatalf("past the end: %d %q %v", len(none), end, err)
	}
	// Exactly a page is the last page.
	exact := domain.History{Lines: history.Lines[:domain.HistoryToldMost]}
	if all, end, _ := exact.Page(""); len(all) != domain.HistoryToldMost || end != "" {
		t.Fatalf("exactly a page: %d %q", len(all), end)
	}
	for _, mark := range []string{"Page-2", "abc", "12-zz", "-5-" + history.Lines[0].ID, "12", strings.Repeat("1", 70)} {
		if _, _, err := history.Page(mark); !errors.Is(err, domain.ErrNotAMark) {
			t.Errorf("the mark %q: %v", mark, err)
		}
	}
}

func TestALineIsHeldToItsBounds(t *testing.T) {
	id := "00000000000000aa"
	for name, c := range map[string]struct {
		id, device   string
		state        domain.StandingState
		position     float64
		began, heard time.Time
		good         bool
	}{
		"left":                         {id, theTelevision, domain.StandsLeft, 30, noon, noon, true},
		"watched":                      {id, theMac, domain.StandsWatched, 0, noon, noon.Add(time.Hour), true},
		"forgotten":                    {id, theTelevision, domain.StandsForgotten, 0, noon, noon, false},
		"left at no second":            {id, theTelevision, domain.StandsLeft, 0, noon, noon, false},
		"left past its length":         {id, theTelevision, domain.StandsLeft, 6001, noon, noon, false},
		"an id of a device's own":      {"the-first-play", theTelevision, domain.StandsLeft, 30, noon, noon, false},
		"an id in capitals":            {"00000000000000AA", theTelevision, domain.StandsLeft, 30, noon, noon, false},
		"an id that is shorter":        {"00aa", theTelevision, domain.StandsLeft, 30, noon, noon, false},
		"an id that is longer":         {"00000000000000aa00", theTelevision, domain.StandsLeft, 30, noon, noon, false},
		"on no device":                 {id, "", domain.StandsLeft, 30, noon, noon, false},
		"on a device by its name":      {id, "The television", domain.StandsLeft, 30, noon, noon, false},
		"begun at no moment":           {id, theTelevision, domain.StandsLeft, 30, time.Time{}, noon, false},
		"heard of before it had begun": {id, theTelevision, domain.StandsLeft, 30, noon, noon.Add(-time.Second), false},
	} {
		_, err := domain.NewHistoryLine(c.id, theFilm, c.device, c.state, c.position, 6000, c.began, c.heard)
		if (err == nil) != c.good || (err != nil && !errors.Is(err, domain.ErrNotALine)) {
			t.Errorf("%s: %v", name, err)
		}
	}
	// A forgetting is a place as a place may be, and no line.
	if _, err := domain.NewHistoryLine(id, theFilm, theTelevision, domain.StandsForgotten, 0, 0, noon, noon); !errors.Is(err, domain.ErrNotALine) {
		t.Errorf("forgotten, with nothing else said: %v", err)
	}
}

func TestALineForgottenIsThatLineAlone(t *testing.T) {
	random := &counted{}
	history, _ := heard(t, domain.History{}, random, theTelevision, playedAt(theFilm, 30, 0), playedAt(theEpisode, 40, time.Minute))
	next, had := history.Without(history.Lines[1].ID)
	if !had || lines(next) != "tt0108778 AA 40 1-1" || len(history.Lines) != 2 {
		t.Fatalf("without the film's: %s", lines(next))
	}
	if same, had := next.Without("00000000000000ff"); had || len(same.Lines) != 1 {
		t.Fatal("a line that is not there was taken out")
	}
}

// A history's plays stand once none of them said anything for LineStands.
func TestAHistoryStandsOnceItsPlaysDo(t *testing.T) {
	history, _ := heard(t, domain.History{}, &counted{}, theTelevision, playedAt(theFilm, 30, 0), playedAt(theEpisode, 40, 30*time.Second))
	if history.Stands(noon.Add(30*time.Second + domain.LineStands - time.Second)) {
		t.Error("it stands while a play of it was heard of a moment ago")
	}
	if !history.Stands(noon.Add(30*time.Second + domain.LineStands)) {
		t.Error("it does not stand once every play has said nothing its time")
	}
	if !(domain.History{}).Stands(noon) {
		t.Error("a history with no play does not stand")
	}
}

func TestALineSaysHowLongAgoItBegan(t *testing.T) {
	history, _ := heard(t, domain.History{}, &counted{}, theTelevision, playedAt(theFilm, 30, 0), playedAt(theFilm, 900, 15*time.Minute))
	if ago := history.Lines[0].Ago(noon.Add(time.Hour)); ago != 3600 {
		t.Errorf("an hour after it began: %d", ago)
	}
	if ago := history.Lines[0].Ago(noon.Add(-time.Hour)); ago != 0 {
		t.Errorf("before it began: %d", ago)
	}
}
