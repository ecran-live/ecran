package main

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/domain"
)

// The tests' own program, started again with the box's word, is the server's
// program started so: it runs main, and main has to be a child.
func TestMain(m *testing.M) {
	if len(os.Args) > 1 && os.Args[1] == box.Word {
		main()
		return
	}
	os.Exit(m.Run())
}

func TestTheProgramIsAChildAtTheBoxsWord(t *testing.T) {
	self, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	// What a server would read if this were one: the child is given none of it.
	t.Setenv("ECRAN_DATA_DIR", t.TempDir())
	t.Setenv("ECRAN_LISTEN", "127.0.0.1:0")
	fetch := func(context.Context, string) (domain.Fetched, error) {
		return domain.Fetched{}, errors.New("not in this test")
	}
	answer, err := box.New(self, box.DefaultTimes).Rows(context.Background(),
		`export function rows(ask) { return { rows: [{ id: "today", name: ask.date, titles: [] }] } }`,
		time.Date(2031, 5, 18, 12, 0, 0, 0, time.UTC), fetch)
	if want := `{"rows":[{"id":"today","name":"2031-05-18","titles":[]}]}`; err != nil || string(answer) != want {
		t.Errorf("the program, started with the box's word, answered %q and %v", answer, err)
	}
}
