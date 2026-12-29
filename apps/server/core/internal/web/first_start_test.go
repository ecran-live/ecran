package web_test

import (
	"net/http"
	"net/url"
	"strings"
	"sync"
	"testing"

	"ecran.live/server/internal/domain"
)

// T1: somebody reaches the server before it has an owner.

func claimForm(word, pass string) url.Values {
	return url.Values{"word": {word}, "password": {pass}, "again": {pass}}
}

func TestAServerWithoutAnOwnerAsksForTheWord(t *testing.T) {
	b := unclaimed(t)
	if got := title(b.get("/", nil)); got != "Make this server yours" {
		t.Fatalf("the page: %q", got)
	}
}

func TestTheWordMakesTheOwner(t *testing.T) {
	b := unclaimed(t)
	answer := b.post("/claim", claimForm(strings.ToLower(b.word), password))
	if answer.Code != http.StatusSeeOther || answer.Header().Get("Location") != "/" {
		t.Fatalf("%d %s", answer.Code, answer.Body)
	}
	cookie := cookieOf(t, answer)
	if got := title(b.get("/", cookie)); got != "Overview" {
		t.Fatalf("the page after the claim: %q", got)
	}
	if got := title(b.get("/", nil)); got != "Sign in" {
		t.Fatalf("the page for somebody else: %q", got)
	}
	kept := b.recordsFile()
	if !strings.Contains(kept, `"owner"`) {
		t.Fatalf("the records: %s", kept)
	}
}

func TestWithoutTheWordNobodyBecomesTheOwner(t *testing.T) {
	b := unclaimed(t)
	for _, word := range []string{"", "AAAA-BBBB-CCCC-DDDD-EEEE-FFFF-GGGG-HHHH", b.word[:len(b.word)-1], b.word + "A"} {
		answer := b.post("/claim", claimForm(word, password))
		if answer.Code != http.StatusForbidden {
			t.Errorf("the word %q: %d", word, answer.Code)
		}
		if len(answer.Result().Cookies()) != 0 {
			t.Errorf("the word %q: a cookie was set", word)
		}
	}
	if b.recordsFile() != "" {
		t.Fatalf("records were written: %s", b.recordsFile())
	}
}

func TestTheWordIsTakenForSomeTries(t *testing.T) {
	b := unclaimed(t)
	for range domain.FirstStartTries {
		b.post("/claim", claimForm("not the word", password))
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusForbidden {
		t.Fatalf("the right word after the tries: %d", answer.Code)
	}
	if got := title(b.get("/", nil)); got != "Start the server again" {
		t.Fatalf("the page: %q", got)
	}
	if b.recordsFile() != "" {
		t.Fatal("records were written")
	}
}

func TestTheWordIsTakenForSomeMinutes(t *testing.T) {
	b := unclaimed(t)
	b.clock.Advance(domain.FirstStartLife)
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusForbidden {
		t.Fatalf("the right word after the minutes: %d", answer.Code)
	}
	if got := title(b.get("/", nil)); got != "Start the server again" {
		t.Fatalf("the page: %q", got)
	}
}

func TestAServerWithAnOwnerTakesNoWord(t *testing.T) {
	b, _ := owned(t)
	before := b.recordsFile()
	answer := b.post("/claim", claimForm(b.word, "another long password"))
	if answer.Code != http.StatusConflict || len(answer.Result().Cookies()) != 0 {
		t.Fatalf("a second claim with the same word: %d", answer.Code)
	}
	if b.recordsFile() != before {
		t.Fatal("the records changed")
	}
}

// A server that starts on a folder with an owner in it opens no first
// start: whether there is an owner is read from the owner's record.
func TestAServerStartedWithAnOwnerHasNoFirstStart(t *testing.T) {
	first, _ := owned(t)
	dir := first.dir
	// The first server ends; the cleanup of its records comes too late for
	// the lock, so a copy of the folder stands for it.
	again := start(t, copyOf(t, dir), "")
	if again.word != "" {
		t.Fatal("a first start was opened over an owner")
	}
	if got := title(again.get("/", nil)); got != "Sign in" {
		t.Fatalf("the page: %q", got)
	}
	if answer := again.post("/claim", claimForm("anything", password)); answer.Code != http.StatusConflict {
		t.Fatalf("a claim: %d", answer.Code)
	}
	if answer := again.post("/sign-in", url.Values{"password": {password}}); answer.Code != http.StatusSeeOther {
		t.Fatalf("the owner's sign-in after the restart: %d", answer.Code)
	}
}

// Of many who send the right word at once, one becomes the owner, and the
// records hold that one.
func TestTheWordSentAtOnceMakesOneOwner(t *testing.T) {
	b := unclaimed(t)
	var wg sync.WaitGroup
	var mu sync.Mutex
	won := 0
	for i := range 24 {
		wg.Go(func() {
			own := password + string(rune('a'+i))
			if answer := b.post("/claim", claimForm(b.word, own)); answer.Code == http.StatusSeeOther {
				mu.Lock()
				won++
				mu.Unlock()
			}
		})
	}
	wg.Wait()
	if won != 1 {
		t.Fatalf("%d claims won", won)
	}
	if strings.Count(b.recordsFile(), `"password"`) != 1 {
		t.Fatalf("the records: %s", b.recordsFile())
	}
}

// Whatever started the server may hand the word to a browser with the
// page's address: it fills the field, and the page says where it came from.
func TestAWordInTheAddressFillsTheField(t *testing.T) {
	b := unclaimed(t)
	bare := b.get("/", nil).Body.String()
	if !strings.Contains(bare, `name="word" type="text" value=""`) || !strings.Contains(bare, "Type that word here") {
		t.Fatalf("the page without a word: %s", bare)
	}
	answer := b.get("/?word="+b.word, nil)
	page := answer.Body.String()
	if answer.Code != http.StatusOK || !strings.Contains(page, `value="`+b.word+`"`) || !strings.Contains(page, "it came with this page's address") || strings.Contains(page, "Type that word here") {
		t.Fatalf("%d %s", answer.Code, page)
	}
	if len(answer.Result().Cookies()) != 0 || b.recordsFile() != "" {
		t.Fatal("a word in the address made an owner")
	}
	// The form is what makes the owner, as ever.
	if made := b.post("/claim", claimForm(b.word, password)); made.Code != http.StatusSeeOther {
		t.Fatalf("the claim: %d", made.Code)
	}
}

// A wrong word in an address costs no try: only the form tries a word.
func TestAWordInTheAddressIsNoTry(t *testing.T) {
	b := unclaimed(t)
	for range domain.FirstStartTries + 2 {
		if answer := b.get("/?word=AAAA-BBBB-CCCC-DDDD-EEEE-FFFF-GGGG-HHHH", nil); title(answer) != "Make this server yours" {
			t.Fatalf("the page: %q", title(answer))
		}
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the right word after wrong ones in the address: %d", answer.Code)
	}
}

// What an address says is written into the page only where it could be a
// word: its letters, digits and dashes, and no longer than one is written.
func TestOnlyWhatCouldBeAWordIsWrittenIntoThePage(t *testing.T) {
	b := unclaimed(t)
	for _, given := range []string{
		"call-0800-555-0100 now",
		"AAAA BBBB",
		`"><b>hello`,
		"AAAA.BBBB",
		"AAAA_BBBB",
		"\u00c0AAA-BBBB",
		strings.Repeat("A", 65),
	} {
		page := b.get("/?"+url.Values{"word": {given}}.Encode(), nil).Body.String()
		if !strings.Contains(page, `name="word" type="text" value=""`) || strings.Contains(page, "this page's address") {
			t.Errorf("%q was written into the page", given)
		}
		for _, part := range []string{"0800", "BBBB", "hello", strings.Repeat("A", 60)} {
			if strings.Contains(given, part) && strings.Contains(page, part) {
				t.Errorf("%q of %q is in the page", part, given)
			}
		}
	}
	if page := b.get("/?word="+strings.Repeat("a", 64), nil).Body.String(); !strings.Contains(page, `value="`+strings.Repeat("a", 64)+`"`) {
		t.Error("a word of 64 characters is not written")
	}
}

// A word that was refused with its password stays in the field: where it
// came with the address there is nowhere to read it again.
func TestARefusedFormKeepsItsWord(t *testing.T) {
	b := unclaimed(t)
	answer := b.post("/claim", url.Values{"word": {b.word}, "password": {password}, "again": {password + "x"}})
	if page := answer.Body.String(); answer.Code != http.StatusBadRequest || !strings.Contains(page, `value="`+b.word+`"`) {
		t.Fatalf("%d %s", answer.Code, page)
	}
	if answer := b.post("/claim", claimForm(b.word, password)); answer.Code != http.StatusSeeOther {
		t.Fatalf("the claim after it: %d", answer.Code)
	}
}

// The page says that a word came with its address only where it did. A
// word typed by hand and refused stays in the field as what was typed; one
// that came with the address is still said to have, after a form that was
// refused, since the form says so itself.
func TestOnlyAWordThatCameWithTheAddressIsSaidToHave(t *testing.T) {
	const came, typed = "it came with this page's address", "Type that word here"
	b := unclaimed(t)
	wrong := "AAAA-BBBB-CCCC-DDDD-EEEE-FFFF-GGGG-HHHH"
	answer := b.post("/claim", claimForm(wrong, password))
	if page := answer.Body.String(); answer.Code != http.StatusForbidden || !strings.Contains(page, `value="`+wrong+`"`) || strings.Contains(page, came) || !strings.Contains(page, typed) || !strings.Contains(page, "The word from the log") || strings.Contains(page, `name="handed"`) {
		t.Fatalf("a word typed and refused: %d %s", answer.Code, page)
	}
	handed := b.get("/?word="+b.word, nil).Body.String()
	if !strings.Contains(handed, came) || !strings.Contains(handed, `<input name="handed" type="hidden" value="1">`) {
		t.Fatalf("the page with a word in its address: %s", handed)
	}
	answer = b.post("/claim", url.Values{"word": {b.word}, "handed": {"1"}, "password": {password}, "again": {password + "x"}})
	if page := answer.Body.String(); answer.Code != http.StatusBadRequest || !strings.Contains(page, `value="`+b.word+`"`) || !strings.Contains(page, came) || strings.Contains(page, typed) || !strings.Contains(page, `name="handed"`) {
		t.Fatalf("a word that came with the address, refused for its password: %d %s", answer.Code, page)
	}
	// What the form says of the word chooses a sentence and nothing else:
	// a word no page would show is shown by none, whatever the form says.
	answer = b.post("/claim", url.Values{"word": {"<b>"}, "handed": {"1"}, "password": {password}, "again": {password}})
	if page := answer.Body.String(); strings.Contains(page, came) || strings.Contains(page, `name="handed"`) || strings.Contains(page, "<b>") {
		t.Fatalf("a word that is none, said to have come with the address: %s", page)
	}
}

// A server that has an owner, or takes no word any more, reads no word from
// an address.
func TestAWordInTheAddressIsReadOnlyWhereOneIsTaken(t *testing.T) {
	ownedBench, cookie := owned(t)
	for _, with := range []*http.Cookie{nil, cookie} {
		if page := ownedBench.get("/?word=AAAA-BBBB-CCCC", with).Body.String(); strings.Contains(page, "AAAA-BBBB-CCCC") {
			t.Errorf("a server with an owner wrote the word: %s", page)
		}
	}
	closed := unclaimed(t)
	for range domain.FirstStartTries {
		closed.post("/claim", claimForm("not the word", password))
	}
	if answer := closed.get("/?word=AAAA-BBBB-CCCC", nil); title(answer) != "Start the server again" || strings.Contains(answer.Body.String(), "AAAA-BBBB-CCCC") {
		t.Errorf("a first start that is over: %q", title(answer))
	}
}
