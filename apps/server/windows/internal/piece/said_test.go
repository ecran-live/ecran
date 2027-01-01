package piece

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// The lines the app reads are the server's own: the files beside the
// server's code, which the server's tests hold to what it writes. A sentence
// that changes there fails these tests until the reader follows.
func said(t *testing.T, name string) []byte {
	t.Helper()
	text, err := os.ReadFile(filepath.Join("..", "..", "..", "core", "cmd", "ecran-server", "testdata", "said", name))
	if err != nil {
		t.Fatal(err)
	}
	// A checkout may end a line its own way.
	return []byte(strings.ReplaceAll(string(text), "\r\n", "\n"))
}

func read(bytes []byte) []Line {
	var reading Reading
	return reading.Take(bytes)
}

func kinds(lines []Line, kind Kind) []string {
	var found []string
	for _, line := range lines {
		if line.Said.Kind == kind {
			found = append(found, line.Said.Text)
		}
	}
	return found
}

const theFilesWord = "ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723"

func TestAFirstStartsWordAndWhereItIsOpenedAreRead(t *testing.T) {
	lines := read(said(t, "first-start.txt"))
	if words := kinds(lines, Word); len(words) != 1 || words[0] != theFilesWord {
		t.Fatalf("the word read: %q", words)
	}
	if at := kinds(lines, OpensAt); len(at) != 1 || at[0] != "http://localhost:32726/" {
		t.Fatalf("where it is opened: %q", at)
	}
}

func TestTheWordIsInNothingThatIsKept(t *testing.T) {
	for _, line := range read(said(t, "first-start.txt")) {
		if strings.Contains(line.Written, "ABCD") || strings.Contains(line.Written, "6723") {
			t.Fatalf("kept: %q", line.Written)
		}
		if line.Said.Kind != Word && strings.Contains(line.Said.Text, "ABCD") {
			t.Fatalf("the word is in a line that is no word's: %+v", line.Said)
		}
	}
}

func TestWhateverStandsWhereTheWordIsExpectedIsNotKept(t *testing.T) {
	for _, stands := range []string{"    not-a-word", "ABCD-EFGH-2345-6723", "    " + strings.Repeat("A", 65), "\tsomething else"} {
		lines := read([]byte("open it in a browser and type this word:\n\n" + stands + "\nafter\n"))
		if len(lines) != 4 || lines[2].Written != WordWritten || lines[3].Written != "after" {
			t.Errorf("after %q, kept: %+v", stands, lines)
		}
		// And none of them is a word: nothing but a word as the server
		// writes one goes on to the browser.
		if words := kinds(lines, Word); len(words) != 0 {
			t.Errorf("%q was read as a word: %q", stands, words)
		}
	}
	// What is not set in as the server sets its word in is no word, though
	// it is not kept either.
	if words := kinds(read([]byte("type this word:\n\n"+theFilesWord+"\n")), Word); len(words) != 0 {
		t.Errorf("a word that is not set in was read: %q", words)
	}
}

func TestAWordIsReadOnlyAfterTheSentenceThatAsksForIt(t *testing.T) {
	lines := read([]byte("    " + theFilesWord + "\n"))
	if len(kinds(lines, Word)) != 0 || lines[0].Written != "    "+theFilesWord {
		t.Fatalf("%+v", lines)
	}
}

func TestThatItListensIsRead(t *testing.T) {
	if lines := read(said(t, "listens.txt")); len(lines) != 1 || lines[0].Said.Kind != Listens {
		t.Fatalf("%+v", lines)
	}
	// Another line of the log holds the words too: a sentence is read
	// whole, from its first word.
	for _, other := range []string{
		"2026/01/31 12:00:00 the server is not announced: it listens on 127.0.0.1:32726",
		"ecran-server 0.1.0 listens on [::]:32726",
		"2026/01/31 12:00:00 ecran-server 0.1.0 listens on [::]:32726 and more",
	} {
		if lines := read([]byte(other + "\n")); lines[0].Said.Kind == Listens {
			t.Errorf("read as listening: %q", other)
		}
	}
}

func TestANewerVersionIsRead(t *testing.T) {
	if lines := read(said(t, "newer.txt")); len(lines) != 1 || lines[0].Said != (Said{Newer, "0.2.0"}) {
		t.Fatalf("%+v", lines)
	}
	// A beta's version is one too, and a version that mends a fault of
	// security is said in a sentence of its own.
	if lines := read(said(t, "newer-beta.txt")); len(lines) != 1 || lines[0].Said != (Said{Newer, "0.2.0-beta.3"}) {
		t.Fatalf("%+v", lines)
	}
	if lines := read(said(t, "security.txt")); len(lines) != 1 || lines[0].Said != (Said{Mends, "0.2.1"}) {
		t.Fatalf("%+v", lines)
	}
	for _, other := range []string{
		"2026/01/31 12:00:00 version 0.2.0-beta of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0-beta. of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0-rc.1 of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0-beta.x of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2-beta.1 of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.1 of the plugin is out, a security fix; this one is 0.2.0",
		"2026/01/31 12:00:00 version x of the server is out, a security fix; this one is 0.2.0",
		"version 0.2.1 of the server is out, a security fix; this one is 0.2.0",
		"2026/01/31 12:00:00 version 0.2 of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version https://example.com of the server is out; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0 of the plugin is out; this one is 0.1.0",
	} {
		if lines := read([]byte(other + "\n")); lines[0].Said.Kind == Newer || lines[0].Said.Kind == Mends {
			t.Errorf("read as a newer version: %q", other)
		}
	}
}

// That a newer version's file is fetched, and the owner's word to install
// it: each read from the server's own file, whole or not at all.
func TestAFetchedVersionAndTheWordToInstallAreRead(t *testing.T) {
	if lines := read(said(t, "fetched.txt")); len(lines) != 1 || lines[0].Said != (Said{Fetched, "0.2.0"}) {
		t.Fatalf("%+v", lines)
	}
	if lines := read(said(t, "install.txt")); len(lines) != 1 || lines[0].Said != (Said{Install, "0.2.0"}) {
		t.Fatalf("%+v", lines)
	}
	if lines := read([]byte("2026/01/31 12:00:00 version 0.2.0-beta.3 of the server is to be installed now; this one is 0.2.0-beta.1\n")); lines[0].Said != (Said{Install, "0.2.0-beta.3"}) {
		t.Fatalf("%+v", lines)
	}
	for _, other := range []string{
		"version 0.2.0 of the server is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0 of the server is to be installed now",
		"2026/01/31 12:00:00 version 0.2.0 of the plugin is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0 of the server is to be installed later; this one is 0.1.0",
		"2026/01/31 12:00:00 version C:\\a.exe of the server is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version ../0.2.0 of the server is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0 of the server is to be installed now; this one is 0.1.0 and more",
		"2026/01/31 12:00:00 version 0.2.0-beta.0 of the server is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.02.0 of the server is to be installed now; this one is 0.1.0",
		"2026/01/31 12:00:00 version 0.2.0 of the server is fetched; this one is 0.1.0",
		"2026/01/31 12:00:00 version x of the server is fetched, and can be installed; this one is 0.1.0",
		"2026/01/31 12:00:00 the file plugin says: version 0.2.0 of the server is to be installed now; this one is 0.1.0",
	} {
		if lines := read([]byte(other + "\n")); lines[0].Said.Kind == Install || lines[0].Said.Kind == Fetched {
			t.Errorf("read as a fetched version or a word to install: %q", other)
		}
	}
}

// A version is read as the server reads one, and ordered as the server
// orders them: numbers and not letters, a beta before its own stable
// release and after the one before.
func TestVersionsAreOrderedAsTheServerOrdersThem(t *testing.T) {
	order := []string{"0.0.1", "0.1.0-beta.1", "0.1.0-beta.2", "0.1.0-beta.9", "0.1.0-beta.10", "0.1.0", "0.1.1-beta.1", "0.1.1",
		"0.9.0", "0.10.0-beta.3", "0.10.0", "1.0.0", "1.0.2", "1.1.0", "2.0.0-beta.1", "2.0.0"}
	for i, a := range order {
		for j, b := range order {
			if After(a, b) != (i > j) {
				t.Errorf("%s after %s: %v", a, b, After(a, b))
			}
		}
		if !After(a, "0.0.0") || After("0.0.0", a) {
			t.Errorf("%s and the version of no release", a)
		}
	}
	for _, none := range []string{"", "1", "1.2", "1.2.3.4", "01.2.3", "1.02.3", "v1.2.3", "1.2.3-rc1", "1.2.x", "1.2.100000", "1.2.3\n", "1.2.3-beta", "1.2.3-beta.", "1.2.3-beta.0",
		"1.2.3-beta.01", "1.2.3-beta.1.2", "1.2.3-Beta.1", "1.2.3-rc.1", "1.2.3~beta.1", "0.0.0-beta.1", "1.2.3-beta.1 ", "9.9.9 "} {
		if After(none, "0.0.1") || After("99999.0.0", none) || isVersion(none) {
			t.Errorf("%q is read as a version", none)
		}
	}
}

func TestWhyTheServerDidNotStartIsRead(t *testing.T) {
	lines := read(said(t, "refused.txt"))
	if len(lines) != 1 || lines[0].Said != (Said{Refused, "another server is using the records' folder"}) {
		t.Fatalf("%+v", lines)
	}
}

func TestLinesAreReadAsTheirBytesCome(t *testing.T) {
	whole := said(t, "first-start.txt")
	at := read(whole)
	var reading Reading
	var one []Line
	for _, b := range whole {
		one = append(one, reading.Take([]byte{b})...)
	}
	if len(at) == 0 || len(at) != len(one) {
		t.Fatalf("%d lines at once, %d a byte at a time", len(at), len(one))
	}
	for i := range at {
		if at[i] != one[i] {
			t.Fatalf("line %d: %+v and %+v", i, at[i], one[i])
		}
	}
	// A line that Windows ended its own way is the same line.
	if lines := read([]byte("2026/01/31 12:00:00 ecran-server 0.1.0 listens on [::]:32726\r\n")); lines[0].Said.Kind != Listens {
		t.Fatalf("%+v", lines)
	}
}

func TestALineIsReadToItsMostAndTheRestPassedOver(t *testing.T) {
	long := strings.Repeat("x", LineMost+100)
	lines := read([]byte(long + "\nshort\n"))
	if len(lines) != 2 || len(lines[0].Written) != LineMost || lines[1].Written != "short" {
		t.Fatalf("%d lines, the first of %d bytes", len(lines), len(lines[0].Written))
	}
	// A line that was cut is no sentence of the server's, whatever it
	// begins with.
	cut := "ecran-server: " + long
	if lines := read([]byte(cut + "\n")); lines[0].Said.Kind != Other {
		t.Fatalf("a cut line was read as %+v", lines[0].Said.Kind)
	}
}

func TestOnlyThisMachinesOwnAddressIsOpened(t *testing.T) {
	for _, address := range []string{"http://localhost:32726/", "http://localhost:1/", "http://localhost:65535/"} {
		if here, ok := Local(address); !ok || here != address {
			t.Errorf("not taken: %q", address)
		}
	}
	for _, address := range []string{
		"https://localhost:32726/", "http://localhost:32726", "http://localhost:32726/x", "http://localhost/",
		"http://localhost:0/", "http://localhost:032726/", "http://localhost:65536/", "http://localhost:+80/",
		"http://localhost:80@example.com/", "http://192.0.2.10:32726/", "http://localhost.example.com:80/",
		"http://localhost:80/?word=x", "http://localhost: 80/", "file:///C:/Windows/System32/calc.exe", "",
	} {
		if _, ok := Local(address); ok {
			t.Errorf("taken: %q", address)
		}
		line := read([]byte("On this machine, open it at " + address + "\n"))[0]
		if line.Said.Kind == OpensAt {
			t.Errorf("read as where the server is opened: %q", address)
		}
	}
}

func TestTheWordGoesIntoTheAddressAsThePageReadsIt(t *testing.T) {
	if page := PageWithWord(Here, theFilesWord); page != "http://localhost:32726/?word="+theFilesWord {
		t.Fatal(page)
	}
	// What is no word is put into no address.
	for _, no := range []string{"", "short", theFilesWord + "&next=https://example.com", "abcd-efgh-2345-6723-abcd", theFilesWord + " "} {
		if page := PageWithWord(Here, no); page != Here {
			t.Errorf("%q went into %q", no, page)
		}
	}
	if page := Page(Here, "server"); page != "http://localhost:32726/server" {
		t.Fatal(page)
	}
}
