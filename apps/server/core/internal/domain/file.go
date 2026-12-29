package domain

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"strings"
	"time"
	"unicode/utf8"
)

// A file plugin's life at a server: the owner pastes its text, is shown what
// its head says and the hosts it wants to fetch from, and approves it with
// the password; the server keeps the text and asks the file for its rows, at
// the owner's word and on a clock of its own; a device is shown the rows it
// last gave.

const (
	// FilePluginsMost is the most file plugins a server keeps.
	FilePluginsMost = 8
	// FileTextMost is the most bytes of a file plugin's text.
	FileTextMost = 256 << 10
	// FileAskFirst is how long after a start the files are first asked: the
	// server is up before it starts a child for each.
	FileAskFirst = 30 * time.Second
	// FileAskEvery is how often a file that answered is asked again.
	FileAskEvery = 6 * time.Hour
	// FileAskAgain is how long after a failure a file is asked again; after
	// each further failure twice as long, up to FileAskEvery.
	FileAskAgain = 15 * time.Minute
)

// FilePlugin is a file plugin the owner approved, as it is kept.
type FilePlugin struct {
	// Manifest is what its head says, as it was read when it was approved:
	// its hosts are the hosts the owner was shown.
	Manifest
	// Text is the file's own text, as it was pasted.
	Text string
	// Hash says which text it is.
	Hash string
	// Since is when the owner approved it.
	Since time.Time
}

// FileRecords is where the file plugins are kept.
type FileRecords interface {
	// Files are all of them, the first approved first.
	Files() []FilePlugin
	// KeepFile keeps one, in the place of one of the same name where there
	// is one. It answers ErrTooManyFiles at FilePluginsMost.
	KeepFile(FilePlugin) error
	// ForgetFile takes one out, and its name out of what each guest sees.
	// It answers ErrNoSuchFilePlugin when there is none of that name.
	ForgetFile(name string) error
}

// FileReader reads what a file plugin says: its head, and its answer. Both
// are somebody else's text, and are copied member by member through the
// domain's bounds.
type FileReader interface {
	// Manifest is the head of a file's text. Nothing of the file is run.
	Manifest(file string) (Manifest, error)
	// Rows are the rows a file answered, of the bytes a box gave back, and
	// what was left out of them as they were read: also where so much was
	// left out that the answer is none.
	Rows(answer []byte) ([]Row, []LeftOut, error)
}

// ReadFileText is a file plugin's text as it was pasted, held to what a text
// is: UTF-8, without a zero, and at most FileTextMost bytes.
//
// A line's end is given back as a line feed, in each of the three ways one
// is written: a browser sends every one of them as a carriage return and a
// line feed, whatever was pasted, so a text that kept another would not be
// the text its own approval sends back. To the language they are one: each
// ends a line, and a comment with it.
func ReadFileText(given string) (string, error) {
	text := lineEnds.Replace(given)
	if len(text) > FileTextMost {
		return "", ErrFileTextTooLarge
	}
	if text == "" || !utf8.ValidString(text) || strings.ContainsRune(text, 0) {
		return "", ErrNotAFileText
	}
	return text, nil
}

// lineEnds makes each way a line's end is written a line feed.
var lineEnds = strings.NewReplacer("\r\n", "\n", "\r", "\n")

// FileHash says which text a file's is: the SHA-256 of it, in hex. It is
// what an approval is of, and it is kept with the text.
func FileHash(text string) string {
	sum := sha256.Sum256([]byte(text))
	return hex.EncodeToString(sum[:])
}

// FileAskedNext is when a file is asked next, after an ask that ended now:
// FileAskEvery after an answer; after a failure sooner, and twice as long
// after each further one in a row, up to FileAskEvery.
func FileAskedNext(now time.Time, failuresInARow int) time.Time {
	if failuresInARow <= 0 {
		return now.Add(FileAskEvery)
	}
	wait := FileAskAgain
	for range failuresInARow - 1 {
		if wait *= 2; wait >= FileAskEvery {
			return now.Add(FileAskEvery)
		}
	}
	return now.Add(wait)
}

var (
	// ErrFilePluginsOff: whoever runs the server switched file plugins off.
	ErrFilePluginsOff = errors.New("file plugins are switched off by whoever runs this server")
	// ErrNotAFileText: what was pasted is no text.
	ErrNotAFileText = errors.New("a file plugin is text: paste the whole file")
	// ErrFileTextTooLarge: a text longer than a file plugin's may be.
	ErrFileTextTooLarge = fmt.Errorf("a file plugin's text is at most %d KiB", FileTextMost>>10)
	// ErrTooManyFiles: the server keeps no more file plugins than
	// FilePluginsMost.
	ErrTooManyFiles = fmt.Errorf("the server keeps at most %d file plugins: take one out first", FilePluginsMost)
	// ErrRecordsFull: the records would be larger than a server reads, with
	// what was to be kept. Nothing was kept.
	ErrRecordsFull = errors.New("the server's records have no room for this: take a file plugin out first")
	// ErrNoSuchFilePlugin: no file plugin has that name.
	ErrNoSuchFilePlugin = errors.New("there is no such file plugin")
	// ErrFileNameTaken: a service plugin of this server has the name the
	// file says it is called.
	ErrFileNameTaken = errors.New("a service plugin of this server has the name this file says it is called: the file has to say another")
	// ErrPluginNameKept: a file plugin that is kept has the name of the
	// service plugin that was to be turned on.
	ErrPluginNameKept = errors.New("a file plugin of this server has that name: take the file plugin out first")
	// ErrNotTheFileShown: what is approved is not the text whose hosts were
	// shown.
	ErrNotTheFileShown = errors.New("that is not the file that was shown: paste it again")
	// ErrFileAskCut: an ask of a file ended before the file answered, by
	// whoever asked: its turn did not come in time, or nobody waited on.
	ErrFileAskCut = errors.New("the file plugin was not asked to its end, with others being asked: try it again in a minute")
	// ErrFileAnswerWrong: what a file answered is not rows.
	ErrFileAnswerWrong = errors.New(`the file's answer is not rows: rows returns { rows: [ { id: "a-row", name: "A row", titles: [ { kind: "movie", ids: { imdb: "tt0000001" }, name: "A film", year: 1999 } ] } ] }, where a title's name and year may be left out and a year is a number`)
)
