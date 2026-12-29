package domain_test

import (
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

// What is feared of a list: what a device says is kept as it came (an
// episode, a title by a name, a moment of the future); what a device says
// late takes away what another said later; a title that was taken off stays
// named for good; a list grows without end.

var (
	aFilm   = domain.Title{Kind: domain.Movie, IMDb: "tt0063350"}
	aSeries = domain.Title{Kind: domain.Series, IMDb: "tt0108778"}
)

// listed is a line of a title, so long ago.
func listed(t *testing.T, title domain.Title, state string, secondsAgo int64) domain.ListLine {
	t.Helper()
	line, err := domain.ReadListLine(title, state, ago(secondsAgo), noon)
	if err != nil {
		t.Fatal(err)
	}
	return line
}

// numbered is a film nobody made, by a number.
func numbered(n int) domain.Title {
	return domain.Title{Kind: domain.Movie, IMDb: fmt.Sprintf("tt%07d", n)}
}

// onIt is each line as its title and its state, in the order they are kept.
func onIt(list domain.MyList) string {
	var all []string
	for _, line := range list.Lines {
		all = append(all, line.IMDb+" "+string(line.State))
	}
	return strings.Join(all, ", ")
}

func TestALineOfAListIsHeldToItsBounds(t *testing.T) {
	for name, c := range map[string]struct {
		title domain.Title
		state string
		ago   *int64
		good  bool
	}{
		"a film on":                    {aFilm, "on", ago(40), true},
		"a series taken off":           {aSeries, "off", ago(0), true},
		"as long ago as may be":        {aFilm, "on", ago(int64(domain.StandingAgoMost / time.Second)), true},
		"a state there is none of":     {aFilm, "wanted", ago(40), false},
		"no state":                     {aFilm, "", ago(40), false},
		"a place's state":              {aFilm, "forgotten", ago(40), false},
		"no word of how long ago":      {aFilm, "on", nil, false},
		"of the future":                {aFilm, "on", ago(-1), false},
		"longer ago than may be":       {aFilm, "on", ago(int64(domain.StandingAgoMost/time.Second) + 1), false},
		"a kind there is none of":      {domain.Title{Kind: "channel", IMDb: "tt0063350"}, "on", ago(40), false},
		"no kind":                      {domain.Title{IMDb: "tt0063350"}, "on", ago(40), false},
		"a title by what is no id":     {domain.Title{Kind: domain.Movie, IMDb: "A film"}, "on", ago(40), false},
		"a title by a path":            {domain.Title{Kind: domain.Movie, IMDb: "../tt0063350"}, "on", ago(40), false},
		"a title by nothing":           {domain.Title{Kind: domain.Movie}, "on", ago(40), false},
		"an id longer than IMDb's are": {domain.Title{Kind: domain.Movie, IMDb: "tt00633500000"}, "on", ago(40), false},
	} {
		line, err := domain.ReadListLine(c.title, c.state, c.ago, noon)
		if c.good != (err == nil) || (err != nil && !errors.Is(err, domain.ErrNotAListLine)) {
			t.Errorf("%s: %v", name, err)
		}
		if err == nil && !line.At.Equal(noon.Add(-time.Duration(*c.ago)*time.Second)) {
			t.Errorf("%s: it is written at %v", name, line.At)
		}
	}
	// A device is told how long ago, and never of the future.
	if got := listed(t, aFilm, "on", 40).Ago(noon); got != 40 {
		t.Errorf("how long ago: %d", got)
	}
	if got := listed(t, aFilm, "on", 0).Ago(noon.Add(-time.Hour)); got != 0 {
		t.Errorf("a line of later than now is said to be %d seconds ago", got)
	}
}

func TestTheLaterWordOfATitleStands(t *testing.T) {
	list, changed := domain.MyList{ID: "3f9a1c0b7d2e4f60"}.Told([]domain.ListLine{listed(t, aFilm, "on", 100), listed(t, aSeries, "on", 90)})
	if !changed || onIt(list) != "tt0063350 on, tt0108778 on" || list.Changes != 2 || list.Count() != 2 {
		t.Fatalf("two put on: %s, %d changes", onIt(list), list.Changes)
	}
	// Taken off later: it is off, and is the last that changed.
	list, changed = list.Told([]domain.ListLine{listed(t, aFilm, "off", 50)})
	if !changed || onIt(list) != "tt0108778 on, tt0063350 off" || list.Count() != 1 {
		t.Fatalf("one taken off: %s", onIt(list))
	}
	// What is said late, or twice, changes nothing: not a line, not the
	// count, not the mark.
	mark := list.Mark()
	for name, late := range map[string]domain.ListLine{
		"put on before it was taken off": listed(t, aFilm, "on", 70),
		"taken off at the same moment":   listed(t, aFilm, "off", 50),
		"put on at the same moment":      listed(t, aFilm, "on", 50),
		"the series put on again, late":  listed(t, aSeries, "on", 95),
		"the series taken off before":    listed(t, aSeries, "off", 91),
	} {
		after, changed := list.Told([]domain.ListLine{late})
		if changed || onIt(after) != onIt(list) || after.Mark() != mark {
			t.Errorf("%s: %s, %s", name, onIt(after), after.Mark())
		}
	}
	// Put on again after it was taken off, it is on.
	list, changed = list.Told([]domain.ListLine{listed(t, aFilm, "on", 10)})
	if !changed || onIt(list) != "tt0108778 on, tt0063350 on" || list.Count() != 2 {
		t.Fatalf("put on again: %s", onIt(list))
	}
	// A film and a series of one id are two titles.
	both, _ := domain.MyList{}.Told([]domain.ListLine{listed(t, aFilm, "on", 5), listed(t, domain.Title{Kind: domain.Series, IMDb: aFilm.IMDb}, "on", 4)})
	if len(both.Lines) != 2 {
		t.Errorf("a film and a series of one id: %s", onIt(both))
	}
	// What was told changed nothing of what it was told to.
	first, _ := domain.MyList{}.Told([]domain.ListLine{listed(t, aFilm, "on", 100)})
	first.Told([]domain.ListLine{listed(t, aFilm, "off", 1), listed(t, aSeries, "on", 1)})
	if onIt(first) != "tt0063350 on" || first.Changes != 1 {
		t.Errorf("a list that was told more was itself changed: %s", onIt(first))
	}
}

func TestAListHasItsMost(t *testing.T) {
	// The title put on longest ago is told last, and goes all the same: by
	// when it was put on, not by when it was said.
	var told []domain.ListLine
	for i := range domain.MyListMost {
		told = append(told, listed(t, numbered(i+1), "on", int64(1000-i)))
	}
	list, _ := domain.MyList{}.Told(told)
	if list.Count() != domain.MyListMost {
		t.Fatalf("%d on", list.Count())
	}
	list, _ = list.Told([]domain.ListLine{listed(t, numbered(9000), "on", 5000)})
	if list.Count() != domain.MyListMost || strings.Contains(onIt(list), "tt0009000") {
		t.Errorf("one more than the most, the oldest: %d on, %v", list.Count(), strings.Contains(onIt(list), "tt0009000"))
	}
	list, _ = list.Told([]domain.ListLine{listed(t, numbered(9001), "on", 0)})
	if list.Count() != domain.MyListMost || !strings.Contains(onIt(list), "tt0009001 on") || strings.Contains(onIt(list), "tt0000001 ") {
		t.Errorf("one more than the most, the newest: %d on, the oldest still there: %v", list.Count(), strings.Contains(onIt(list), "tt0000001 "))
	}
	// A title taken off makes room, and its line is no title on the list.
	list, _ = list.Told([]domain.ListLine{listed(t, numbered(50), "off", 0), listed(t, numbered(9002), "on", 0)})
	if list.Count() != domain.MyListMost || !strings.Contains(onIt(list), "tt0000002 on") || len(list.Lines) != domain.MyListMost+1 {
		t.Errorf("after one was taken off: %d on, %d lines", list.Count(), len(list.Lines))
	}
	// Of the lines that say "off" the oldest go past the most lines there
	// are, and no title that is on goes for them.
	told = nil
	for i := range domain.MyListLinesMost {
		told = append(told, listed(t, numbered(20000+i), "off", int64(i+1)))
	}
	list, _ = list.Told(told)
	if len(list.Lines) != domain.MyListLinesMost || list.Count() != domain.MyListMost {
		t.Fatalf("%d lines, %d on", len(list.Lines), list.Count())
	}
	// One line said "off" already, so one more than the titles that are on
	// went: the ones taken off longest ago.
	stays, goes := fmt.Sprintf("tt%07d off", 20000+domain.MyListLinesMost-domain.MyListMost-2), fmt.Sprintf("tt%07d off", 20000+domain.MyListLinesMost-domain.MyListMost-1)
	if text := onIt(list); !strings.Contains(text, "tt0020000 off") || !strings.Contains(text, "tt0000050 off") || !strings.Contains(text, stays) || strings.Contains(text, goes) {
		t.Errorf("which lines went: the newest is there %v, the last to stay %v, the first to go %v", strings.Contains(text, "tt0020000 off"), strings.Contains(text, stays), strings.Contains(text, goes))
	}
	// They are kept the first changed first, each change counted once.
	last := uint64(0)
	for _, line := range list.Lines {
		if line.Change <= last || line.Change > list.Changes {
			t.Fatalf("a line at change %d after one at %d, of %d", line.Change, last, list.Changes)
		}
		last = line.Change
	}
}

func TestALineThatSaidOffItsTimeGoes(t *testing.T) {
	list, _ := domain.MyList{ID: "3f9a1c0b7d2e4f60"}.Told([]domain.ListLine{listed(t, aFilm, "off", 0), listed(t, aSeries, "on", 0)})
	last := noon.Add(domain.ForgottenKept)
	if still, changed := list.Swept(last.Add(-time.Second)); changed || len(still.Lines) != 2 {
		t.Errorf("a line inside its time went: %s", onIt(still))
	}
	swept, changed := list.Swept(last)
	if !changed || onIt(swept) != "tt0108778 on" {
		t.Errorf("after its time: %s", onIt(swept))
	}
	// What is on a list stays for as long as it is on it, and the mark is
	// as it was: nothing a device has to hear of changed.
	if swept.Mark() != list.Mark() || swept.ID != list.ID {
		t.Errorf("the mark after a line went: %s, was %s", swept.Mark(), list.Mark())
	}
	if later, changed := swept.Swept(noon.Add(100 * domain.ForgottenKept)); changed || later.Count() != 1 {
		t.Errorf("a title that is on went with time: %s", onIt(later))
	}
}

func TestAMarkOfAListSaysWhatChanged(t *testing.T) {
	if mark := (domain.MyList{}).Mark(); mark != "0" || !domain.IsMark(mark) {
		t.Errorf("the mark of nothing kept: %q", mark)
	}
	if changed, whole := (domain.MyList{}).Since("0"); !whole || len(changed) != 0 {
		t.Errorf("nothing kept: %v, whole %v", changed, whole)
	}
	list, _ := domain.MyList{ID: "3f9a1c0b7d2e4f60"}.Told([]domain.ListLine{listed(t, aFilm, "on", 100)})
	first := list.Mark()
	list, _ = list.Told([]domain.ListLine{listed(t, aSeries, "on", 50), listed(t, aFilm, "off", 40)})
	if !domain.IsMark(list.Mark()) || list.Mark() == first {
		t.Fatalf("the marks: %q, %q", first, list.Mark())
	}
	said := func(lines []domain.ListLine) string { return onIt(domain.MyList{Lines: lines}) }
	if changed, whole := list.Since(first); whole || said(changed) != "tt0108778 on, tt0063350 off" {
		t.Errorf("since the first mark: %s, whole %v", said(changed), whole)
	}
	if changed, whole := list.Since(list.Mark()); whole || len(changed) != 0 {
		t.Errorf("since its own mark: %s, whole %v", said(changed), whole)
	}
	// A mark the list does not know is answered with everything: none, one
	// of another keeping, one of a change it has not come to, a mark of
	// places.
	for name, mark := range map[string]string{
		"none":                        "",
		"nothing kept":                "0",
		"of another keeping":          "0000000000000000-1",
		"of a change it has not seen": "3f9a1c0b7d2e4f60-4",
		"no count":                    "3f9a1c0b7d2e4f60",
		"a count that is none":        "3f9a1c0b7d2e4f60-x",
	} {
		if changed, whole := list.Since(mark); !whole || len(changed) != 2 {
			t.Errorf("%s: %s, whole %v", name, said(changed), whole)
		}
	}
}
