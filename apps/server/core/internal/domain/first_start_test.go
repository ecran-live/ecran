package domain_test

import (
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
)

// What an app's proof is made over is what the server kept of the word, and
// what whoever was typed the word works out of it, however it was typed.
func TestWhatIsHeldOfTheWordIsWhatItsReaderWorksOut(t *testing.T) {
	now := time.Now()
	first, word, err := domain.NewFirstStart(system.Random{}, now)
	if err != nil {
		t.Fatal(err)
	}
	held, err := first.Held(now)
	if err != nil {
		t.Fatal(err)
	}
	for _, typed := range []string{word, strings.ToLower(word), strings.ReplaceAll(word, "-", ""), strings.ReplaceAll(word, "-", " ")} {
		if string(domain.HeldOfWord(typed)) != string(held) {
			t.Errorf("%q is held as another word", typed)
		}
	}
	if string(domain.HeldOfWord(word+"A")) == string(held) {
		t.Fatal("another word is held as this one")
	}
}

// An answer to an app is a guess at the word until its proof comes: counted
// with the wrong words of the page's form, and taken back by the proof.
func TestAnAnswerToAnAppIsATryUntilItIsProved(t *testing.T) {
	now := time.Now()
	first, word, _ := domain.NewFirstStart(system.Random{}, now)
	for range domain.FirstStartTries - 1 {
		if _, err := first.Held(now); err != nil {
			t.Fatal(err)
		}
		first.Guessed()
	}
	// One guess is left: the one that is proved is given back.
	first.Guessed()
	if _, err := first.Held(now); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("after the tries: %v", err)
	}
	if err := first.Proved(now); err != nil {
		t.Fatal(err)
	}
	if err := first.Try(word, now); err != nil {
		t.Fatalf("the right word after a proof: %v", err)
	}
	// Without a proof the guesses stand, and the right word is not taken.
	spent, word, _ := domain.NewFirstStart(system.Random{}, now)
	for range domain.FirstStartTries {
		spent.Guessed()
	}
	if err := spent.Try(word, now); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("the right word after ten guesses: %v", err)
	}
}

// Neither is there once the minutes are over, or the first start is closed.
func TestNothingIsHeldOrProvedOnceAFirstStartIsOver(t *testing.T) {
	now := time.Now()
	late, _, _ := domain.NewFirstStart(system.Random{}, now)
	if _, err := late.Held(now.Add(domain.FirstStartLife)); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("held after the minutes: %v", err)
	}
	if err := late.Proved(now.Add(domain.FirstStartLife)); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("proved after the minutes: %v", err)
	}
	closed, _, _ := domain.NewFirstStart(system.Random{}, now)
	closed.Close()
	if _, err := closed.Held(now); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("held once closed: %v", err)
	}
	if err := closed.Proved(now); !errors.Is(err, domain.ErrFirstStartClosed) {
		t.Fatalf("proved once closed: %v", err)
	}
}
