package domain_test

import (
	"errors"
	"strings"
	"testing"
	"time"

	"ecran.live/server/internal/domain"
)

func TestAFilesTextIsOneTextWhoeverPastedIt(t *testing.T) {
	for what, c := range map[string]struct{ given, text string }{
		"lines that end as the file's do": {"a\nb\n", "a\nb\n"},
		"lines that end as a form's do":   {"a\r\nb\r\n", "a\nb\n"},
		"both in one text":                {"a\r\nb\nc\r\n", "a\nb\nc\n"},
		"a carriage return by itself":     {"a\rb\r", "a\nb\n"},
		"two carriage returns and a feed": {"a\r\r\nb", "a\n\nb"},
		"a feed and a carriage return":    {"a\n\rb", "a\n\nb"},
		"a letter from elsewhere":         {"caf\u00e9 \u6620\u753b\n", "caf\u00e9 \u6620\u753b\n"},
		"one character":                   {"a", "a"},
		"the most a text may be":          {strings.Repeat("a", domain.FileTextMost), strings.Repeat("a", domain.FileTextMost)},
		// The most is of the text as it is kept, and not of what a form made of it.
		"the most, in lines as a form sends them": {strings.Repeat("a\r\n", domain.FileTextMost/2), strings.Repeat("a\n", domain.FileTextMost/2)},
	} {
		if text, err := domain.ReadFileText(c.given); err != nil || text != c.text {
			t.Errorf("%s: read as %d bytes, %v, and should be %d bytes", what, len(text), err, len(c.text))
		}
	}
	for what, c := range map[string]struct {
		given string
		want  error
	}{
		"nothing":                           {"", domain.ErrNotAFileText},
		"a zero":                            {"a\x00b", domain.ErrNotAFileText},
		"a zero at its end":                 {"a\x00", domain.ErrNotAFileText},
		"a byte that is no UTF-8":           {"a\xffb", domain.ErrNotAFileText},
		"a character cut short":             {"caf\xc3", domain.ErrNotAFileText},
		"half of a pair, written whole":     {"a\xed\xa0\x80b", domain.ErrNotAFileText},
		"one byte more than the most":       {strings.Repeat("a", domain.FileTextMost+1), domain.ErrFileTextTooLarge},
		"one line more than the most":       {strings.Repeat("a\r\n", domain.FileTextMost/2) + "a", domain.ErrFileTextTooLarge},
		"too large, and no text besides":    {strings.Repeat("\x00", domain.FileTextMost+1), domain.ErrFileTextTooLarge},
		"much too large, read all the same": {strings.Repeat("a", 4*domain.FileTextMost), domain.ErrFileTextTooLarge},
	} {
		if text, err := domain.ReadFileText(c.given); !errors.Is(err, c.want) || text != "" {
			t.Errorf("%s: read as %d bytes, %v, and should be refused: %v", what, len(text), err, c.want)
		}
	}
}

func TestAFilesHashSaysWhichTextItIs(t *testing.T) {
	// The SHA-256 of "abc", as its standard gives it.
	if hash := domain.FileHash("abc"); hash != "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad" {
		t.Errorf("the hash of a known text is %s", hash)
	}
	if hash := domain.FileHash(""); hash != "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" {
		t.Errorf("the hash of no text is %s", hash)
	}
	// A text that differs by one line's end is another text.
	if domain.FileHash("a\n") == domain.FileHash("a") || domain.FileHash("a\n") == domain.FileHash("a\r\n") {
		t.Error("two texts have one hash")
	}
	// What a browser sends back of a text that was read is that text: every
	// line's end as a carriage return and a line feed.
	for _, pasted := range []string{"a\nb\n", "a\r\nb\r\n", "a\rb\r", "a\r\n\rb\n\r"} {
		read, err := domain.ReadFileText(pasted)
		if err != nil {
			t.Fatal(err)
		}
		again, err := domain.ReadFileText(strings.ReplaceAll(read, "\n", "\r\n"))
		if err != nil || domain.FileHash(again) != domain.FileHash(read) || strings.Contains(read, "\r") {
			t.Errorf("%q is read as %q, and sent back by a browser as %q, %v", pasted, read, again, err)
		}
	}
}

func TestAFileIsAskedAgainSoonerAfterAFailure(t *testing.T) {
	now := time.Date(2030, 1, 1, 12, 0, 0, 0, time.UTC)
	for failures, want := range map[int]time.Duration{
		-1:      6 * time.Hour,
		0:       6 * time.Hour,
		1:       15 * time.Minute,
		2:       30 * time.Minute,
		3:       time.Hour,
		4:       2 * time.Hour,
		5:       4 * time.Hour,
		6:       6 * time.Hour,
		7:       6 * time.Hour,
		64:      6 * time.Hour,
		1 << 30: 6 * time.Hour,
	} {
		if next := domain.FileAskedNext(now, failures); !next.Equal(now.Add(want)) {
			t.Errorf("after %d failures in a row a file is asked again %v later, and should be %v", failures, next.Sub(now), want)
		}
	}
	// The two ends are the constants', and a failure never waits longer than
	// an answer does.
	if domain.FileAskAgain != 15*time.Minute || domain.FileAskEvery != 6*time.Hour || domain.FileAskFirst != 30*time.Second {
		t.Errorf("a file is asked %v after the start, %v after an answer and %v after a failure", domain.FileAskFirst, domain.FileAskEvery, domain.FileAskAgain)
	}
	if domain.FilePluginsMost != 8 || domain.FileTextMost != 256<<10 {
		t.Errorf("the server keeps %d file plugins of %d bytes", domain.FilePluginsMost, domain.FileTextMost)
	}
}
