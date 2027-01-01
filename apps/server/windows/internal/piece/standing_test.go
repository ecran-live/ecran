package piece

import (
	"strings"
	"testing"
)

func titles(items []Item) string {
	var all []string
	for _, item := range items {
		switch {
		case item.Between:
			all = append(all, "-")
		case item.Checked:
			all = append(all, "["+item.Title+"]")
		default:
			all = append(all, item.Title)
		}
	}
	return strings.Join(all, " | ")
}

func does(items []Item, title string) Does {
	for _, item := range items {
		if item.Title == title {
			return item.Does
		}
	}
	return -1
}

const always = " | - | Open at sign-in | Let devices reach this server | Show what the server wrote | - | Quit Ecran Server"

func TestTheMenuSaysHowTheServerStands(t *testing.T) {
	var s Standing
	if got := titles(Face(s)); got != "The server is stopped | - | Start the server"+always {
		t.Fatal(got)
	}
	s.Started()
	if got := titles(Face(s)); got != "The server is starting | - | Stop the server"+always {
		t.Fatal(got)
	}
	s.Heard(Said{Kind: Listens})
	if got := titles(Face(s)); got != "The server is running | - | Open the server's page | Stop the server"+always {
		t.Fatal(got)
	}
	s.Over(true)
	if got := titles(Face(s)); got != "The server is stopped | - | Start the server"+always {
		t.Fatal(got)
	}
}

func TestAServerThatEndedByItselfSaysWhyInItsOwnWords(t *testing.T) {
	var s Standing
	s.Started()
	s.Heard(Said{Refused, "another server is using the records' folder"})
	s.Over(false)
	if got := titles(Face(s)); got != "The server is not running | another server is using the records' folder | - | Start the server"+always {
		t.Fatal(got)
	}
	// The reason is said and chosen by nobody: it is a server's words, and
	// does nothing.
	if does(Face(s), "another server is using the records' folder") != Says {
		t.Fatal("a reason can be chosen")
	}
	// Started again, the old reason is gone.
	s.Started()
	s.Over(false)
	if got := titles(Face(s)); got != "The server is not running | - | Start the server"+always {
		t.Fatal(got)
	}
	// A long reason is cut for the menu.
	s.Started()
	s.Heard(Said{Refused, strings.Repeat("y", 200)})
	s.Over(false)
	if line := Face(s)[1].Title; len([]rune(line)) != 80 {
		t.Fatalf("a reason of %d letters in the menu", len([]rune(line)))
	}
}

func TestANewerVersionIsSaidAndOpensThePageOnlyWhileTheServerRuns(t *testing.T) {
	var s Standing
	s.Started()
	s.Heard(Said{Newer, "0.2.0"})
	if does(Face(s), "Version 0.2.0 is out") != Says {
		t.Fatal("a server that does not listen yet has no page to open")
	}
	s.Heard(Said{Kind: Listens})
	if does(Face(s), "Version 0.2.0 is out") != OpenVersion {
		t.Fatal("the line does not open the server's page")
	}
	s.Started()
	if does(Face(s), "Version 0.2.0 is out") != -1 {
		t.Fatal("a version heard before the last start is still said")
	}
	// One that mends a fault of security says so, until the server says
	// otherwise.
	s.Heard(Said{Kind: Listens})
	s.Heard(Said{Mends, "0.2.1"})
	if does(Face(s), "Version 0.2.1 is out, a security fix") != OpenVersion {
		t.Fatalf("a security fix is not said so: %s", titles(Face(s)))
	}
	s.Heard(Said{Newer, "0.3.0-beta.1"})
	if does(Face(s), "Version 0.3.0-beta.1 is out") != OpenVersion {
		t.Fatalf("%s", titles(Face(s)))
	}
	s.Heard(Said{Mends, "0.2.1"})
	s.Started()
	s.Heard(Said{Newer, "0.2.1"})
	if does(Face(s), "Version 0.2.1 is out") != Says {
		t.Fatalf("a security fix heard before the last start is still said: %s", titles(Face(s)))
	}
}

// A newer version that the server fetched is installed from the menu, while
// the server says so: the line is there whether the server runs or not, and
// gone with the next start until the server says it again.
func TestAFetchedVersionIsInstalledFromTheMenu(t *testing.T) {
	var s Standing
	s.Started()
	s.Heard(Said{Kind: Listens})
	s.Heard(Said{Newer, "0.2.0"})
	if does(Face(s), "Install version 0.2.0 and restart") != -1 {
		t.Fatalf("a version that is only out can be installed: %s", titles(Face(s)))
	}
	s.Heard(Said{Fetched, "0.2.0"})
	if got := titles(Face(s)); got != "The server is running | Version 0.2.0 is out | Install version 0.2.0 and restart | - | Open the server's page | Stop the server"+always {
		t.Fatal(got)
	}
	if does(Face(s), "Install version 0.2.0 and restart") != InstallNewer {
		t.Fatal("the line does not install")
	}
	// The owner's word, passed on, changes nothing the menu says.
	s.Heard(Said{Install, "0.2.0"})
	if does(Face(s), "Install version 0.2.0 and restart") != InstallNewer {
		t.Fatal(titles(Face(s)))
	}
	s.Over(true)
	if does(Face(s), "Install version 0.2.0 and restart") != InstallNewer {
		t.Fatal("a fetched version cannot be installed while the server is stopped")
	}
	s.Started()
	if does(Face(s), "Install version 0.2.0 and restart") != -1 {
		t.Fatal("a version fetched before the last start is still offered")
	}
}

func TestOpenAtSignInIsTickedWhileItIsSo(t *testing.T) {
	s := Standing{AtSignIn: true}
	if !strings.Contains(titles(Face(s)), "[Open at sign-in]") {
		t.Fatal(titles(Face(s)))
	}
}
