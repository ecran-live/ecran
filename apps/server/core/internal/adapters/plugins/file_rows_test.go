package plugins_test

import (
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/domain"
)

// What a file answers is a plugin's rows, and is read as a service plugin's
// are: the contract's own examples of them are read here too.
func TestAFilesAnswerIsReadAsAPluginsRows(t *testing.T) {
	answer, err := os.ReadFile(filepath.Join(contractDir, "examples", "plugin-rows", "good", "a-row.json"))
	if err != nil {
		t.Fatal(err)
	}
	rows, left, err := plugins.Files{}.Rows(answer)
	if err != nil || len(rows) == 0 || rows[0].ID == "" || rows[0].Name == "" || len(rows[0].Titles) == 0 || left != nil {
		t.Fatalf("the contract's example of a plugin's rows is read as %+v, with %+v left out, %v", rows, left, err)
	}
	// A file that shows nothing says so with a list of none.
	if rows, left, err := (plugins.Files{}).Rows([]byte(`{"rows": []}`)); err != nil || len(rows) != 0 || left != nil {
		t.Errorf("a list of no rows is read as %+v, %v", rows, err)
	}
	// What is not asked for goes nowhere, and what is not what it should be
	// is left out, as of a service plugin's answer.
	rows, left, err = plugins.Files{}.Rows([]byte(`{"rows": [
		{"id": "winners", "name": "Festival winners", "poster": "https://lists.example.org/a.png", "titles": [
			{"kind": "movie", "ids": {"imdb": "tt0000001"}, "name": "A film that won", "year": 1931, "play": "https://lists.example.org/a.mkv"},
			{"kind": "movie", "ids": {"imdb": "not an id"}},
			{"kind": "channel", "ids": {"imdb": "tt0000003"}}]},
		{"id": "Not An Id", "name": "A row with an id that is none", "titles": []},
		{"id": "two-lines", "name": "a name\nof two lines", "titles": []}],
		"also": "something nobody asked for"}`))
	if err != nil || len(rows) != 1 || rows[0].ID != "winners" || len(rows[0].Titles) != 1 || rows[0].Titles[0].IMDb != "tt0000001" || rows[0].Titles[0].Year != 1931 {
		t.Errorf("an answer with more than was asked for is read as %+v, %v", rows, err)
	}
	// What was left out is said beside the rows: which row, how many, why.
	// What nobody asked for is no part of it.
	if want := []domain.LeftOut{{Why: domain.LeftTitleIMDb, Row: 1, Count: 1}, {Why: domain.LeftTitleKind, Row: 1, Count: 1},
		{Why: domain.LeftRowID, Row: 2, Count: 1}, {Why: domain.LeftRowName, Row: 3, Count: 1}}; !slices.Equal(left, want) {
		t.Errorf("what was left out is said as %+v", left)
	}
	// The most rows of one answer, and the most titles of one row.
	var many, titles []string
	for i := range domain.MaxRowTitles + 5 {
		titles = append(titles, fmt.Sprintf(`{"kind": "movie", "ids": {"imdb": "tt%07d"}}`, i+1))
	}
	for i := range domain.MaxRows + 5 {
		many = append(many, fmt.Sprintf(`{"id": "row-%d", "name": "A row", "titles": [%s]}`, i, strings.Join(titles, ",")))
	}
	rows, left, err = plugins.Files{}.Rows([]byte(`{"rows": [` + strings.Join(many, ",") + `]}`))
	if err != nil || len(rows) != domain.MaxRows || len(rows[0].Titles) != domain.MaxRowTitles {
		t.Errorf("an answer of too many rows is read as %d rows of %d titles, %v", len(rows), len(rows[0].Titles), err)
	}
	if len(left) != domain.MaxRows+1 || left[0] != (domain.LeftOut{Why: domain.LeftTitlesPastMost, Row: 1, Count: 5}) ||
		left[domain.MaxRows] != (domain.LeftOut{Why: domain.LeftRowsPastMost, Count: 5}) {
		t.Errorf("what was past the most is said as %+v", left)
	}
}

// Each way a row or a title is left out is said as that way, and a title is
// counted under the first thing wrong with it.
func TestWhatIsLeftOutOfAFilesAnswerIsSaidWithWhy(t *testing.T) {
	rows, left, err := plugins.Files{}.Rows([]byte(`{"rows": [
		{"id": "winners", "name": "Festival winners", "titles": [
			{"kind": "movie", "ids": {"imdb": "tt0000001"}},
			{"kind": "movie"},
			{"kind": "movie", "ids": {"imdb": "nm0000002"}},
			{"kind": "film", "ids": {"imdb": "tt0000003"}},
			{"kind": "film", "ids": {"imdb": "0000004"}},
			{"kind": "series", "ids": {"imdb": "tt0000005"}, "name": "a name\nof two lines"},
			{"kind": "series", "ids": {"imdb": "tt0000006"}, "year": 31},
			{"kind": "series", "ids": {"imdb": "tt0000007"}, "year": 1931}]},
		{"id": "winners", "name": "The same id again", "titles": []},
		{"id": "", "name": "No id", "titles": []},
		{"id": "nameless", "name": "", "titles": []}]}`))
	if err != nil || len(rows) != 1 || len(rows[0].Titles) != 2 {
		t.Fatalf("read as %+v, %v", rows, err)
	}
	want := []domain.LeftOut{
		{Why: domain.LeftTitleIMDb, Row: 1, Count: 3}, {Why: domain.LeftTitleKind, Row: 1, Count: 1},
		{Why: domain.LeftTitleName, Row: 1, Count: 1}, {Why: domain.LeftTitleYear, Row: 1, Count: 1},
		{Why: domain.LeftRowTwice, Row: 2, Count: 1}, {Why: domain.LeftRowID, Row: 3, Count: 1}, {Why: domain.LeftRowName, Row: 4, Count: 1},
	}
	if !slices.Equal(left, want) {
		t.Errorf("what was left out is said as %+v", left)
	}
	// An answer whose every row was left out is none, and why is said all
	// the same.
	rows, left, err = plugins.Files{}.Rows([]byte(`{"rows": [{"id": "Not An Id", "name": "A row", "titles": []}]}`))
	if err != domain.ErrFileAnswerWrong || rows != nil || !slices.Equal(left, []domain.LeftOut{{Why: domain.LeftRowID, Row: 1, Count: 1}}) {
		t.Errorf("an answer of one row with no id is read as %+v, %+v, %v", rows, left, err)
	}
	// More than is listed: a line says so, and the rows are taken as ever.
	var many []string
	for i := range domain.MaxRows {
		many = append(many, fmt.Sprintf(`{"id": "row-%d", "name": "A row", "titles": [{"kind": "movie"}, {"kind": "film", "ids": {"imdb": "tt0000001"}}]}`, i))
	}
	rows, left, err = plugins.Files{}.Rows([]byte(`{"rows": [` + strings.Join(many, ",") + `]}`))
	if err != nil || len(rows) != domain.MaxRows || len(left) != domain.LeftOutMost+1 || left[domain.LeftOutMost].Why != domain.LeftMore {
		t.Errorf("an answer with more left out than is listed: %d rows, %d lines, %v", len(rows), len(left), err)
	}
}

// Whether there is something to play of a title is not a file's to say: a
// service plugin plays what it lists, and a file plays nothing.
func TestAFileSaysNothingOfWhatThereIsToPlay(t *testing.T) {
	rows, left, err := plugins.Files{}.Rows([]byte(`{"rows": [{"id": "winners", "name": "Festival winners", "titles": [
		{"kind": "movie", "ids": {"imdb": "tt0000001"}, "here": true}, {"kind": "movie", "ids": {"imdb": "tt0000002"}, "here": false}]}]}`))
	if err != nil || left != nil || len(rows) != 1 || len(rows[0].Titles) != 2 {
		t.Fatalf("read as %+v, %+v, %v", rows, left, err)
	}
	for _, title := range rows[0].Titles {
		if title.Here != nil {
			t.Errorf("%s is said to be here to play, or not: %v", title.IMDb, *title.Here)
		}
	}
}
