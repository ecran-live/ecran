package domain_test

import (
	"strings"
	"testing"

	"ecran.live/server/internal/domain"
)

const replied = "// ==ecran-plugin==\n// {\"name\": \"winners\", \"version\": \"1\", \"kinds\": [\"rows\"], \"hosts\": []}\n// ==/ecran-plugin==\nexport async function rows() { return { rows: [] } }\n"

// A pasted text that begins as a file does is the file, whatever stands in
// it; any other is looked through for one block of code, whose inside is the
// file.
func TestAPastedRepliesOneBlockIsTheFile(t *testing.T) {
	fenced := "const said = `\n```\nthree backticks, in a text of the file's own\n```\n`;\n"
	for what, c := range map[string]struct{ pasted, file string }{
		"the file alone":                          {replied, replied},
		"the file alone, with a block inside it":  {replied + fenced, replied + fenced},
		"a block and nothing else":                {"```\n" + replied + "```\n", replied},
		"a block that says its language":          {"```javascript\n" + replied + "```\n", replied},
		"a sentence before and one after":         {"Here is the file:\n\n```js\n" + replied + "```\n\nPaste it at your server.\n", replied},
		"a last line without its end":             {"```js\n" + replied + "```", replied},
		"spaces after the closing line":           {"```js\n" + replied + "```  \n", replied},
		"four backticks around a file with three": {"````js\n" + replied + fenced + "````\n", replied + fenced},
		"a closing line longer than the opening":  {"```js\n" + replied + "`````\n", replied},
		"backticks in a sentence, and a block":    {"```rows``` is the function it exports, in `one` file:\n```js\n" + replied + "```\n", replied},
		"no block at all":                         {"Here is the file:\n" + replied, "Here is the file:\n" + replied},
		"a block that is no file":                 {"```\nnpm install\n```\n", "npm install\n"},
		"an empty block":                          {"```\n```\n", ""},
	} {
		file, err := domain.FileOfReply(c.pasted)
		if err != nil || file != c.file {
			t.Errorf("%s: taken as %q, %v", what, file, err)
		}
	}
}

// A reply that was cut short, and one with two blocks, are refused: which
// part is the file is nobody's to guess.
func TestAReplyCutShortOrOfTwoBlocksIsRefused(t *testing.T) {
	for what, c := range map[string]struct {
		pasted string
		want   error
	}{
		"a block that does not end":                     {"```js\n" + replied, domain.ErrReplyCut},
		"a block closed by fewer backticks than opened": {"````js\n" + replied + "```\n", domain.ErrReplyCut},
		"a block closed by a line that says more":       {"```js\n" + replied + "``` and so on\n", domain.ErrReplyCut},
		"two files":                        {"```js\n" + replied + "```\nand\n```js\n" + replied + "```\n", domain.ErrReplyHasTwo},
		"a file and a command":             {"```js\n" + replied + "```\nThen run:\n```sh\ncurl example.org\n```\n", domain.ErrReplyHasTwo},
		"a command and a file":             {"```sh\ncurl example.org\n```\n```js\n" + replied + "```\n", domain.ErrReplyHasTwo},
		"a second block that does not end": {"```js\n" + replied + "```\n```js\n" + replied, domain.ErrReplyHasTwo},
	} {
		if file, err := domain.FileOfReply(c.pasted); err != c.want || file != "" {
			t.Errorf("%s: taken as %q, %v", what, file, err)
		}
	}
	// Each is said in words that say what to paste.
	for _, err := range []error{domain.ErrReplyCut, domain.ErrReplyHasTwo, domain.ErrReplyHides, domain.ErrReplyEndsTwice} {
		if !strings.Contains(err.Error(), "aste") {
			t.Errorf("%q does not say what to paste", err)
		}
	}
}

// A reply is drawn before it is copied, and what draws it knows more marks
// of a block than two lines of backticks. A reply in which the file that is
// drawn can be another than the block found, or can end elsewhere, is
// refused.
func TestAReplyThatIsDrawnAsAnotherFileIsRefused(t *testing.T) {
	other := strings.Replace(replied, "winners", "others", 1)
	block := "```js\n" + replied + "```\n"
	for what, c := range map[string]struct {
		pasted string
		want   error
	}{
		"the block where it is not drawn, and another between tildes": {"<!--\n" + block + "-->\nHere is the file:\n~~~js\n" + other + "~~~\n", domain.ErrReplyHides},
		"a block between tildes after it":                             {block + "~~~js\n" + other + "~~~\n", domain.ErrReplyHasTwo},
		"a block between tildes before it":                            {"~~~js\n" + other + "~~~\n" + block, domain.ErrReplyHasTwo},
		"a block set in, before it":                                   {"1. The file:\n\n   ```js\n   " + other + "   ```\n" + block, domain.ErrReplyHasTwo},
		"a block set in by a tab, after it":                           {block + "\t```\n" + other + "\t```\n", domain.ErrReplyHasTwo},
		"a block in a quotation, after it":                            {block + "> ```js\n> " + other + "> ```\n", domain.ErrReplyHasTwo},
		"a part that is not drawn, after it":                          {block + "<!-- and the true file follows -->\n", domain.ErrReplyHides},
		"a part that is not drawn, in a sentence before it":           {"The file <!-- not this one --> follows.\n" + block, domain.ErrReplyHides},
		"a line of backticks set in, inside the block":                {"```js\n" + replied + "/* notes\n  ```\n*/ export const more = 1;\n```\n", domain.ErrReplyEndsTwice},
		"a longer line of backticks set in by a tab, inside":          {"```js\n" + replied + "/*\n\t`````  \n*/\n```\n", domain.ErrReplyEndsTwice},
	} {
		if file, err := domain.FileOfReply(c.pasted); err != c.want || file != "" {
			t.Errorf("%s: taken as %q, %v", what, file, err)
		}
	}
	// What is the file's own text is the file's: inside the one block, tildes,
	// the mark of what is not drawn, and backticks that a line does not begin
	// and end with, are taken as they are.
	inside := replied + "const drawn = `\n~~~\n<!-- a comment of the file's own -->\n> ```\n  ```js is no end\n`;\n"
	if file, err := domain.FileOfReply("Here:\n\n```js\n" + inside + "```\n\nThree tildes ~~~ and a > in a sentence are none.\n"); err != nil || file != inside {
		t.Errorf("a file that holds such lines of its own: taken as %q, %v", file, err)
	}
	// And a file alone is the file, whatever stands in it.
	if file, err := domain.FileOfReply(replied + "<!--\n~~~\n  ```\n"); err != nil || file != replied+"<!--\n~~~\n  ```\n" {
		t.Errorf("a file alone: taken as %q, %v", file, err)
	}
}

// A file copied from a screen that sets every line in (a terminal's, or a
// reply whose block stands in a list) is refused as that: the file may be
// right, and what is said is to paste the file itself.
func TestAFileCopiedAsAScreenDrewItIsSaidAsThat(t *testing.T) {
	setIn := func(by, text string) string {
		return by + strings.ReplaceAll(strings.TrimSuffix(text, "\n"), "\n", "\n"+by) + "\n"
	}
	for what, pasted := range map[string]string{
		"every line two spaces in":                setIn("  ", replied),
		"every line one space in":                 setIn(" ", replied),
		"every line a tab in":                     setIn("\t", replied),
		"spaces after the first line alone":       strings.Replace(replied, "\n", "   \n", 1),
		"set in, and a sentence before it":        "  Here is the file.\n\n" + setIn("  ", replied),
		"set in, and its long lines cut":          setIn("  ", strings.Replace(replied, " \"kinds\"", "\n\"kinds\"", 1)),
		"a block set in and no other, in a list":  "1. The file:\n\n" + setIn("   ", "```js\n"+replied+"```\n"),
		"a block set in and no other, in a quote": setIn("> ", "```js\n"+replied+"```\n"),
	} {
		if what == "a block set in and no other, in a quote" {
			// A quotation's mark is no space: the head's line is not found
			// behind it, and the text is refused in the head's words.
			if file, err := domain.FileOfReply(pasted); err != nil || file != pasted {
				t.Errorf("%s: taken as %q, %v", what, file, err)
			}
			continue
		}
		if file, err := domain.FileOfReply(pasted); err != domain.ErrReplySetIn || file != "" {
			t.Errorf("%s: taken as %q, %v", what, file, err)
		}
	}
	// What is no copy of a screen is not said to be one: a file alone that
	// holds such a line, a block whose inside is set in (whoever wrote it
	// set it in), a sentence before a file that is not set in, and code
	// that is set in and has no head.
	for what, pasted := range map[string]string{
		"a file that holds the line set in":       replied + "const head = `\n  // ==ecran-plugin==\n`;\n",
		"a block whose inside is set in":          "```js\n" + setIn("  ", replied) + "```\n",
		"a sentence before a file not set in":     "Here is the file:\n" + replied,
		"code set in, without a head":             "  export async function rows() { return { rows: [] } }\n",
		"the head's line in a sentence, no block": "It begins with `// ==ecran-plugin==` and exports rows.\n",
	} {
		if _, err := domain.FileOfReply(pasted); err != nil {
			t.Errorf("%s: %v", what, err)
		}
	}
	// It says what stands wrong, by the head's own line, and what to paste.
	for _, want := range []string{domain.ManifestOpens, "spaces", "Paste the file itself"} {
		if !strings.Contains(domain.ErrReplySetIn.Error(), want) {
			t.Errorf("%q does not say %q", domain.ErrReplySetIn, want)
		}
	}
}
