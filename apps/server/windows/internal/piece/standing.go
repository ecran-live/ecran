package piece

// State is how the server stands, as the app knows it from having started it
// and from what it wrote.
type State int

const (
	Stopped State = iota
	Starting
	Running
	// Ended is that it did not start, or ended by itself.
	Ended
)

// Standing is how things stand, for the menu to say.
type Standing struct {
	Server State
	// Why is the server's own reason, where it ended by itself and said one.
	Why string
	// Newer is the version that is out, where the server said one is, and
	// Mends whether it mends a fault of security in the one that runs.
	Newer string
	Mends bool
	// Fetched is the version whose file the server said is kept and can be
	// installed.
	Fetched string
	// AtSignIn is whether the app opens when its person signs in.
	AtSignIn bool
	why      string
}

// Started is that the app started the server.
func (s *Standing) Started() {
	s.Server = Starting
	s.Why, s.why, s.Newer, s.Mends, s.Fetched = "", "", "", false, ""
}

// Heard is given each line the server wrote.
func (s *Standing) Heard(said Said) {
	switch said.Kind {
	case Listens:
		s.Server = Running
	case Newer:
		s.Newer, s.Mends = said.Text, false
	case Mends:
		s.Newer, s.Mends = said.Text, true
	case Fetched:
		s.Fetched = said.Text
	case Refused:
		s.why = said.Text
	}
}

// Over is that the server's program is over: stopped from the menu, or by
// itself.
func (s *Standing) Over(stopped bool) {
	if stopped {
		s.Server = Stopped
		return
	}
	s.Server, s.Why = Ended, s.why
}

// Does is what a line of the menu does when it is chosen.
type Does int

const (
	// Says is a line that says something and does nothing.
	Says Does = iota
	OpenPage
	OpenVersion
	Start
	Stop
	TurnAtSignIn
	// Reach asks an administrator for the firewall's rule again.
	Reach
	// InstallNewer installs the newer version the server fetched.
	InstallNewer
	ShowWritten
	Quit
)

// Item is a line of the menu.
type Item struct {
	Title   string
	Does    Does
	Checked bool
	// Between is a line between two groups, and nothing else.
	Between bool
}

// Face is what the menu says and offers, its lines in their order.
func Face(standing Standing) []Item {
	var items []Item
	switch standing.Server {
	case Starting:
		items = append(items, Item{Title: "The server is starting"})
	case Running:
		items = append(items, Item{Title: "The server is running"})
	case Stopped:
		items = append(items, Item{Title: "The server is stopped"})
	case Ended:
		items = append(items, Item{Title: "The server is not running"})
		if standing.Why != "" {
			items = append(items, Item{Title: short(standing.Why)})
		}
	}
	if standing.Newer != "" {
		does := Says
		if standing.Server == Running {
			does = OpenVersion
		}
		title := "Version " + standing.Newer + " is out"
		if standing.Mends {
			title += ", a security fix"
		}
		items = append(items, Item{Title: title, Does: does})
	}
	// The file of a newer version is kept: it is installed from here,
	// whether the server runs or not.
	if standing.Fetched != "" {
		items = append(items, Item{Title: "Install version " + standing.Fetched + " and restart", Does: InstallNewer})
	}
	items = append(items, Item{Between: true})
	if standing.Server == Running {
		items = append(items, Item{Title: "Open the server's page", Does: OpenPage})
	}
	switch standing.Server {
	case Starting, Running:
		items = append(items, Item{Title: "Stop the server", Does: Stop})
	default:
		items = append(items, Item{Title: "Start the server", Does: Start})
	}
	items = append(items, Item{Between: true},
		Item{Title: "Open at sign-in", Does: TurnAtSignIn, Checked: standing.AtSignIn},
		Item{Title: "Let devices reach this server", Does: Reach},
		Item{Title: "Show what the server wrote", Does: ShowWritten},
		Item{Between: true},
		Item{Title: "Quit Ecran Server", Does: Quit})
	return items
}

// A menu's line is short: a long reason is cut, and the file has it whole.
func short(text string) string {
	letters := []rune(text)
	if len(letters) <= 80 {
		return text
	}
	return string(letters[:79]) + "\u2026"
}
