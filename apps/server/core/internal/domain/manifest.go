package domain

import (
	"fmt"
	"strings"
)

// A file plugin says what it is at its head: its name, its version, the
// kinds it answers and the hosts it wants to fetch from. The head is read
// before the file is kept, and nothing of the file is run to read it. What
// it says of hosts is a request: the owner is shown them, and the fetch
// holds the file to them.

const (
	// ManifestOpens and ManifestCloses are the two lines a file's head
	// stands between: the first is the file's first line.
	ManifestOpens  = "// ==ecran-plugin=="
	ManifestCloses = "// ==/ecran-plugin=="
	// ManifestMost is the most bytes a head has, its two lines with it.
	ManifestMost = 4 << 10
	// manifestVersionMost is the most characters a head's version has.
	manifestVersionMost = 32
)

// Manifest is what a file plugin's head says.
type Manifest struct {
	// Name is what the file is called: a plugin's name.
	Name string
	// Version is the file's own word for which it is.
	Version string
	// Kinds are the kinds it answers.
	Kinds []Kind
	// Hosts are the hosts it wants to fetch from, each a name in small
	// letters: at most FileHostsMost, and none twice.
	Hosts []string
}

// ManifestText is what stands between the two lines of a file's head, with
// the "//" each line begins with taken away (and one space after it): the
// text of one JSON object, which this does not read.
//
// The head is read as strictly as it is written, so that what is read here
// is what the interpreter passes over as comments, byte for byte:
//
//   - The file's first line is ManifestOpens, exactly. Nothing stands before
//     it: no empty line, no other comment, no mark of a byte order.
//   - Every line after it begins with "//", up to a line that is
//     ManifestCloses, exactly.
//   - Every byte of it is plain ASCII: a visible character or a space. The
//     interpreter ends a comment at four characters and this reads lines by
//     one of them; the other three, and every character that changes the
//     direction text is drawn in, are not ASCII.
//   - It ends within ManifestMost bytes, its last line's end with it.
//   - Neither of its two lines stands in the file again.
//
// A line may end in a line feed, or in a carriage return and one.
func ManifestText(file string) (string, error) {
	head := file[:min(len(file), ManifestMost)]
	var text strings.Builder
	at := 0
	for n := 0; ; n++ {
		line, last := head[at:], true
		if end := strings.IndexByte(line, '\n'); end >= 0 {
			line, last = line[:end], false
			at += end + 1
		} else {
			at = len(head)
		}
		line = strings.TrimSuffix(line, "\r")
		// The last of what is looked at is a line only where the file ends
		// there: one that the most cut is none, whatever it begins with.
		cut := last && len(file) > len(head)
		if n == 0 {
			if line != ManifestOpens || cut {
				return "", ErrNoManifest
			}
			if last {
				return "", ErrManifestOpen
			}
			continue
		}
		if line == ManifestCloses && !cut {
			break
		}
		switch {
		case last:
			return "", ErrManifestOpen
		case !isPlainASCII(line):
			return "", ErrManifestNotPlain
		case !strings.HasPrefix(line, "//"):
			return "", ErrManifestLine
		// A name or a host written with an escape is read as the name it
		// stands for, and is another text: whoever looks through the file
		// for a host does not find it. Nothing a head may say needs one.
		case strings.Contains(line, `\`):
			return "", ErrManifestEscapes
		}
		text.WriteString(strings.TrimPrefix(strings.TrimPrefix(line, "//"), " "))
		text.WriteByte('\n')
	}
	for line := range strings.Lines(file[at:]) {
		if line = strings.TrimRight(line, "\r\n"); line == ManifestOpens || line == ManifestCloses {
			return "", ErrManifestTwice
		}
	}
	return text.String(), nil
}

// isPlainASCII says whether a text is visible ASCII and spaces alone.
func isPlainASCII(text string) bool {
	for i := range len(text) {
		if text[i] < ' ' || text[i] > '~' {
			return false
		}
	}
	return true
}

// ReadManifest is a head's four members held to what each may be: a name as
// a plugin has one, a version of a few visible characters, the kinds a file
// may answer, and hosts as ReadFetchHost reads them, written in small
// letters already and none twice. A member that is nil was not there.
func ReadManifest(name, version *string, kinds, hosts *[]string) (Manifest, error) {
	if name == nil || version == nil || kinds == nil || hosts == nil {
		return Manifest{}, ErrManifestMembers
	}
	var manifest Manifest
	var err error
	if manifest.Name, err = ReadPluginName(*name); err != nil {
		return Manifest{}, err
	}
	if len(*version) == 0 || len(*version) > manifestVersionMost || !isPlainASCII(*version) || strings.TrimSpace(*version) != *version {
		return Manifest{}, ErrManifestVersion
	}
	manifest.Version = *version
	// A file answers rows, and no other kind: one that says more was
	// written for a server that asks more.
	if len(*kinds) != 1 || (*kinds)[0] != string(KindRows) {
		return Manifest{}, ErrManifestKinds
	}
	manifest.Kinds = []Kind{KindRows}
	if len(*hosts) > FileHostsMost {
		return Manifest{}, ErrManifestHosts
	}
	manifest.Hosts = []string{}
	for _, given := range *hosts {
		host, ok := ReadFetchHost(given)
		if !ok || host != given || containsText(manifest.Hosts, host) {
			return Manifest{}, ErrManifestHosts
		}
		manifest.Hosts = append(manifest.Hosts, host)
	}
	return manifest, nil
}

func containsText(list []string, text string) bool {
	for _, each := range list {
		if each == text {
			return true
		}
	}
	return false
}

// The sentences for a head that is not one. Each is shown to whoever pasted
// the file, to be pasted back to whoever wrote it: so each says what a head
// is, and not only that this is none.
var (
	// ErrNoManifest: the file does not begin with the head's first line.
	ErrNoManifest = fmt.Errorf("a file plugin's first line is exactly %s and nothing stands before it", ManifestOpens)
	// ErrManifestOpen: the head has no last line, within its most.
	ErrManifestOpen = fmt.Errorf("the file's head has no end: after its lines comes a line that is exactly %s, within the file's first %d bytes", ManifestCloses, ManifestMost)
	// ErrManifestLine: a line of the head is no line comment.
	ErrManifestLine = fmt.Errorf("every line of the file's head begins with //, up to the line %s", ManifestCloses)
	// ErrManifestEscapes: a line of the head holds a backslash.
	ErrManifestEscapes = fmt.Errorf("the file's head holds a backslash: every name in it is written as it is, with no escape")
	// ErrManifestNotPlain: a byte of the head is not plain ASCII.
	ErrManifestNotPlain = fmt.Errorf("the file's head is plain ASCII: visible characters and spaces, no tab and no letter from elsewhere")
	// ErrManifestTwice: one of the head's two lines stands in the file
	// again.
	ErrManifestTwice = fmt.Errorf("a file has one head: the lines %s and %s stand once each", ManifestOpens, ManifestCloses)
	// ErrManifestNotJSON: what the head holds is not JSON.
	ErrManifestNotJSON = fmt.Errorf("what stands between the head's two lines is not one object of JSON: {\"name\": \"...\", \"version\": \"...\", \"kinds\": [\"rows\"], \"hosts\": [\"...\"]}")
	// ErrManifestMembers: the head's object has not its four members, each
	// once and of its kind.
	ErrManifestMembers = fmt.Errorf("the head's object has exactly four members, each once: name and version, each a text; kinds and hosts, each a list of texts")
	// ErrManifestVersion: not a version a head may say.
	ErrManifestVersion = fmt.Errorf("the head's version is 1 to %d visible characters", manifestVersionMost)
	// ErrManifestKinds: not the kinds a file may answer.
	ErrManifestKinds = fmt.Errorf("the head's kinds are [\"rows\"]: a file plugin answers rows and nothing else")
	// ErrManifestHosts: not hosts a file may be approved for.
	ErrManifestHosts = fmt.Errorf("the head's hosts are at most %d, each the name of a host on the internet in small letters, once, with no https:// before it and nothing after it: [\"lists.example.org\"]", FileHostsMost)
)
