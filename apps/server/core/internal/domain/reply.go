package domain

import (
	"errors"
	"fmt"
	"strings"
)

// A file plugin is often written by an assistant, and an assistant answers
// with the file inside a block of code: a line of three backticks or more
// before it and one after it, with a sentence around them. Whoever copies
// the whole reply pastes that. So a pasted text that does not begin as a
// file does is looked through for one block of code, and the block's inside
// is the file.
//
// Nothing is run to find it, and nothing outside the block is kept. What the
// owner is shown, what the hash is of and what is kept is the inside alone,
// and its head is read as strictly as any file's.

// replyFence is what a line that opens or closes a block of code begins
// with.
const replyFence = "```"

// FileOfReply is the file in a pasted text: the text itself where it begins
// as a file does, and otherwise the inside of the one block of code it
// holds.
//
//   - A text whose first line is ManifestOpens is the file, whole, whatever
//     stands in it.
//   - A block opens at the first line that begins with three backticks or
//     more, with no backtick after them, and closes at the next line that is
//     at least as many backticks and nothing else but spaces. So a file that
//     holds a line of three is written inside four, as the form asks.
//   - A block that does not close is a reply that was cut: ErrReplyCut.
//   - A second block after the first is two files, or a file and something
//     else: ErrReplyHasTwo. Which of them is meant is nobody's to guess.
//   - A reply is drawn before it is copied, and what draws it knows more
//     marks than the two lines of backticks: a block between lines of
//     tildes, a block set in from the line's start or in a quotation, a part
//     that is not drawn at all. With any of them the file a person saw drawn
//     may be another than the block found here, or end elsewhere. So outside
//     the block no line marks another block in any of those ways
//     (ErrReplyHasTwo) and nothing opens a part that is not drawn
//     (ErrReplyHides); and inside it no line is backticks set in from the
//     line's start, which ends the block for what draws it and not here
//     (ErrReplyEndsTwice).
//   - A text with no block, in which the head's first line stands with
//     spaces around it, is a file as a screen drew it: every line set in, as
//     a terminal draws a reply or as a block inside a list is written. A
//     screen that sets lines in may cut the long ones too, and nothing here
//     puts a cut line together again: ErrReplySetIn, which says to paste the
//     file itself.
//   - Any other text with no block is given back as it is, for its head to
//     be read and refused in the head's own words.
//
// text is one whose lines end in a line feed (ReadFileText).
func FileOfReply(text string) (string, error) {
	if first, _, _ := strings.Cut(text, "\n"); first == ManifestOpens {
		return text, nil
	}
	lines := strings.SplitAfter(text, "\n")
	opened, ticks := -1, 0
	for at, line := range lines {
		if ticks = fenceOpens(line); ticks > 0 {
			opened = at
			break
		}
	}
	if opened < 0 {
		// No block, and no file from its first line on. Where the head's
		// first line is there with spaces around it, this is a file as a
		// screen drew it: copied from a terminal, or from a reply whose
		// block is set in. The file may be right and the copy is not, so it
		// is said as that, and not as a head that is none.
		for _, line := range lines {
			if line = strings.TrimSuffix(line, "\n"); line != ManifestOpens && strings.Trim(line, " \t") == ManifestOpens {
				return "", ErrReplySetIn
			}
		}
		return text, nil
	}
	closed := -1
	for at := opened + 1; at < len(lines); at++ {
		if fenceCloses(lines[at], ticks) {
			closed = at
			break
		}
	}
	if closed < 0 {
		return "", ErrReplyCut
	}
	for _, line := range lines[opened+1 : closed] {
		if setIn := strings.TrimLeft(line, " \t"); setIn != line && fenceCloses(setIn, len(replyFence)) {
			return "", ErrReplyEndsTwice
		}
	}
	for at, line := range lines {
		if at >= opened && at <= closed {
			continue
		}
		if marksBlock(line) {
			return "", ErrReplyHasTwo
		}
		if strings.Contains(line, replyHides) {
			return "", ErrReplyHides
		}
	}
	return strings.Join(lines[opened+1:closed], ""), nil
}

// replyHides is what opens a part of a reply that is not drawn.
const replyHides = "<!--"

// fenceOpens is how many backticks a line opens a block of code with, or 0:
// three or more at the line's very start, and no backtick after them (a
// line of text that quotes code in backticks is none).
func fenceOpens(line string) int {
	rest := strings.TrimLeft(line, "`")
	ticks := len(line) - len(rest)
	if ticks < len(replyFence) || strings.Contains(rest, "`") {
		return 0
	}
	return ticks
}

// fenceCloses is whether a line closes a block that so many backticks
// opened: at least as many, and nothing else but spaces.
func fenceCloses(line string, ticks int) bool {
	rest := strings.TrimLeft(line, "`")
	return len(line)-len(rest) >= ticks && strings.TrimRight(rest, " \t\n") == ""
}

// marksBlock is whether a line marks a block of code in any way that what
// draws a reply knows: three backticks or three tildes, at the line's start
// or after what sets a line in (spaces, a tab, the mark of a quotation).
func marksBlock(line string) bool {
	line = strings.TrimLeft(line, " \t>")
	return fenceOpens(line) > 0 || strings.HasPrefix(line, "~~~")
}

var (
	// ErrReplySetIn: what was pasted holds the head's first line with spaces
	// around it, and no block of code: a file copied as a screen drew it.
	ErrReplySetIn = fmt.Errorf("what was pasted is a file plugin as a screen drew it, and not as it was written: its first line, %s, has spaces around it. A screen that sets lines in may have cut the long ones as well. Paste the file itself: copied from a file that whoever wrote it saved, or from a reply in which the block of code begins at the very start of a line", ManifestOpens)
	// ErrReplyCut: a pasted reply's block of code does not end.
	ErrReplyCut = errors.New("the block of code in what was pasted does not end: the reply was cut short. Paste the whole reply, or the file alone")
	// ErrReplyHasTwo: a pasted reply holds more than one block of code.
	ErrReplyHasTwo = errors.New("what was pasted holds more than one block of code: a file plugin is one file. Paste the file alone, or a reply with the whole file in one block")
	// ErrReplyHides: a pasted reply holds a part that is not drawn.
	ErrReplyHides = errors.New("what was pasted holds a part that is not drawn when it is shown (it opens with <!--): the file that was drawn may not be the file that is here. Paste the file alone, or a reply with nothing in it but sentences and the whole file in one block")
	// ErrReplyEndsTwice: a line inside a pasted reply's block ends it for
	// what draws the reply.
	ErrReplyEndsTwice = errors.New("the block of code in what was pasted holds a line of backticks that is set in from the line's start: where the file ends is not sure. Paste the file alone, or a reply with the whole file in one block and no such line in it")
)
