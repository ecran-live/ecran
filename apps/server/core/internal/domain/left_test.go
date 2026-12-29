package domain_test

import (
	"fmt"
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

// What was left out of an answer is counted a row and a reason, in the
// order it was met, and listed up to a most.
func TestWhatWasLeftOutIsCountedARowAndAReason(t *testing.T) {
	var left domain.Left
	if left.All() != nil {
		t.Errorf("nothing left out is listed as %v", left.All())
	}
	left.Out(domain.LeftTitleIMDb, 1)
	left.Out(domain.LeftRowID, 2)
	left.Out(domain.LeftTitleIMDb, 1)
	left.Many(domain.LeftTitlesPastMost, 1, 7)
	left.Many(domain.LeftTitleKind, 3, 0)
	want := []domain.LeftOut{{Why: domain.LeftTitleIMDb, Row: 1, Count: 2}, {Why: domain.LeftRowID, Row: 2, Count: 1}, {Why: domain.LeftTitlesPastMost, Row: 1, Count: 7}}
	if got := left.All(); fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("listed as %+v", got)
	}
	// Nobody to tell: nothing is noted, and nothing falls.
	var nobody *domain.Left
	nobody.Out(domain.LeftRowID, 1)
	if nobody.All() != nil {
		t.Error("a list nobody keeps holds something")
	}

	var many domain.Left
	for row := range domain.LeftOutMost + 5 {
		many.Out(domain.LeftRowID, row+1)
	}
	// One that is listed already is still counted past the most.
	many.Out(domain.LeftRowID, 1)
	all := many.All()
	if len(all) != domain.LeftOutMost+1 || all[0].Count != 2 || all[len(all)-1].Why != domain.LeftMore || all[len(all)-2].Row != domain.LeftOutMost {
		t.Errorf("more than the most is listed as %d lines, ending %+v", len(all), all[len(all)-1])
	}
}

// Each is said in the server's own words, with what a file has to be: the
// numbers are the domain's own.
func TestWhatWasLeftOutIsSaidWithWhatIsWanted(t *testing.T) {
	for why, wanted := range map[domain.LeftWhy][]string{
		domain.LeftRowsPastMost:   {"5 rows were left out", fmt.Sprintf("after the %d that were taken", domain.MaxRows), fmt.Sprintf("at most %d rows", domain.MaxRows)},
		domain.LeftRowID:          {"row 3 was left out", "small letters, digits and dashes"},
		domain.LeftRowName:        {"row 3 was left out", "one line of text", fmt.Sprintf("%d characters", domain.RowNameMost)},
		domain.LeftRowTwice:       {"row 3 was left out", "the same id"},
		domain.LeftTitlesPastMost: {"row 3: 5 titles were left out", fmt.Sprintf("after the %d that were taken", domain.MaxRowTitles), fmt.Sprintf("at most %d titles", domain.MaxRowTitles)},
		domain.LeftTitleKind:      {"row 3: 5 titles", `"movie"`, `"series"`},
		domain.LeftTitleIMDb:      {"row 3: 5 titles", `ids: { imdb: "tt0000001" }`, "7 to 10 digits"},
		domain.LeftTitleName:      {"row 3: 5 titles", "one line of text"},
		domain.LeftTitleYear:      {"row 3: 5 titles", "1870 to 2999", "whole number"},
		domain.LeftMore:           {"more was left out"},
	} {
		said := domain.LeftOut{Why: why, Row: 3, Count: 5}.String()
		for _, want := range wanted {
			if !strings.Contains(said, want) {
				t.Errorf("%q does not say %q", said, want)
			}
		}
		if strings.Contains(said, "\n") {
			t.Errorf("%q is more than a line", said)
		}
	}
	if said := (domain.LeftOut{Why: domain.LeftTitleIMDb, Row: 1, Count: 1}).String(); !strings.Contains(said, "row 1: 1 title ") {
		t.Errorf("one title is said as %q", said)
	}
	// The years a sentence says are the years that are taken.
	if !domain.ReadYear(1870) || domain.ReadYear(1869) || !domain.ReadYear(2999) || domain.ReadYear(3000) {
		t.Error("the years that are taken are not the years the sentence says")
	}
}
