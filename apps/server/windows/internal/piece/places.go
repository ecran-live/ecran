package piece

import "strings"

// Name is what the app is called wherever Windows shows a name: its file,
// its folders, its line among what is installed, the firewall's rule.
const Name = "Ecran Server"

// Identifier is what the app is to the system's list of what is installed.
const Identifier = "live.ecran.server"

// ServerName is the server's file beside the app's own.
const ServerName = "ecran-server.exe"

// Version is the release the app is of, put in by the linker; 0.0.0 is the
// version of no release.
var Version = "0.0.0"

// Places is where everything of the app is on a Windows machine: under the
// folders Windows keeps for the one person who installed it, and for no
// other.
type Places struct {
	// Programs is the folder the app is installed into.
	Programs string
	// Piece is the app's own program there, and Server the server beside it.
	Piece, Server string
	// Kept is the folder that stays when the app is taken away.
	Kept string
	// Records is the folder the server keeps its records in (ECRAN_DATA_DIR).
	Records string
	// Updates is the folder in it where the server keeps the setup of a
	// newer version that it fetched.
	Updates string
	// Log is what the server wrote since it was last started, for its owner.
	Log string
	// Shortcut is the app's line in the Start menu.
	Shortcut string
}

// PlacesOf says where everything is, from the two folders Windows names for
// a person's programs' own files: the one that stays on the machine
// (%LOCALAPPDATA%) and the one that may follow the person to another
// (%APPDATA%). Everything but the Start menu's line is under the first: a
// server's records are one machine's.
func PlacesOf(local, roaming string) (Places, bool) {
	if !whole(local) || !whole(roaming) {
		return Places{}, false
	}
	programs := local + `\Programs\` + Name
	kept := local + `\` + Name
	return Places{
		Programs: programs,
		Piece:    programs + `\` + Name + ".exe",
		Server:   programs + `\` + ServerName,
		Kept:     kept,
		Records:  kept + `\records`,
		Updates:  kept + `\records\updates`,
		Log:      kept + `\server.log`,
		Shortcut: roaming + `\Microsoft\Windows\Start Menu\Programs\` + Name + ".lnk",
	}, true
}

// whole says whether a folder is named as Windows names one in full: a
// drive, or a share, and then a path.
func whole(folder string) bool {
	if strings.ContainsAny(folder, "\"\x00") || strings.HasSuffix(folder, `\`) {
		return false
	}
	if len(folder) > 3 && folder[1] == ':' && folder[2] == '\\' {
		return true
	}
	return strings.HasPrefix(folder, `\\`) && len(folder) > 4
}

// SameFile says whether two names are the same file as Windows reads them:
// it tells no capital letter from a small one.
func SameFile(a, b string) bool {
	return strings.EqualFold(strings.ReplaceAll(a, "/", `\`), strings.ReplaceAll(b, "/", `\`))
}

// Environment is everything the server is told as it starts: where its
// records are, the home its owner's list of folders begins at, and that a
// setup installs a newer version here, so that the server fetches one.
// Nothing of what the app itself was started with is handed on: the server
// is told everything else at its page.
func Environment(records, home string) []string {
	return []string{"ECRAN_DATA_DIR=" + records, "USERPROFILE=" + home, "ECRAN_INSTALLED_BY=setup"}
}

// Setup is the setup of a newer version that the server fetched, as a file
// the app may run: in the folder the app itself named, under the name the
// app writes itself from the version and the processor it runs on. Nothing
// of what the server wrote is in it but a version, and only a version newer
// than the app's own has a setup: a line that names an older one installs
// nothing.
func Setup(p Places, newer, own, processor string) (string, bool) {
	if !After(newer, own) || (processor != "amd64" && processor != "arm64") {
		return "", false
	}
	return p.Updates + `\ecran-server-` + newer + "-windows-" + processor + "-setup.exe", true
}
