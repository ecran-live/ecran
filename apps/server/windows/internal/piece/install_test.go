package piece

import (
	"strings"
	"testing"
)

func places(t *testing.T) Places {
	t.Helper()
	p, ok := PlacesOf(`C:\Users\somebody\AppData\Local`, `C:\Users\somebody\AppData\Roaming`)
	if !ok {
		t.Fatal("no places")
	}
	return p
}

func TestEverythingIsUnderThePersonsOwnFolders(t *testing.T) {
	p := places(t)
	want := Places{
		Programs: `C:\Users\somebody\AppData\Local\Programs\Ecran Server`,
		Piece:    `C:\Users\somebody\AppData\Local\Programs\Ecran Server\Ecran Server.exe`,
		Server:   `C:\Users\somebody\AppData\Local\Programs\Ecran Server\ecran-server.exe`,
		Kept:     `C:\Users\somebody\AppData\Local\Ecran Server`,
		Records:  `C:\Users\somebody\AppData\Local\Ecran Server\records`,
		Updates:  `C:\Users\somebody\AppData\Local\Ecran Server\records\updates`,
		Log:      `C:\Users\somebody\AppData\Local\Ecran Server\server.log`,
		Shortcut: `C:\Users\somebody\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Ecran Server.lnk`,
	}
	if p != want {
		t.Fatalf("%+v", p)
	}
	// The records are not in the folder an uninstall takes away.
	if strings.HasPrefix(p.Records, p.Programs) {
		t.Fatal("the records are in the programs' folder")
	}
	// A folder that is not named in full is no place to install into: a
	// variable that is empty or odd installs nothing.
	for _, local := range []string{"", "AppData", `.\AppData`, `C:`, `C:\`, `C:\Users\a"b`, `\\`, `C:\Users\somebody\`} {
		if _, ok := PlacesOf(local, `C:\Users\somebody\AppData\Roaming`); ok {
			t.Errorf("places under %q", local)
		}
		if _, ok := PlacesOf(`C:\Users\somebody\AppData\Local`, local); ok {
			t.Errorf("a Start menu under %q", local)
		}
	}
	if _, ok := PlacesOf(`\\machine\share\somebody\Local`, `\\machine\share\somebody\Roaming`); !ok {
		t.Error("a home on a share is refused")
	}
}

func TestTheSameFileIsKnownAsWindowsReadsNames(t *testing.T) {
	p := places(t)
	if !SameFile(strings.ToLower(p.Piece), p.Piece) || !SameFile(strings.ReplaceAll(p.Piece, `\`, "/"), p.Piece) {
		t.Fatal("the installed program is not known by its name in other letters")
	}
	if SameFile(`C:\Users\somebody\Downloads\Ecran Server.exe`, p.Piece) || SameFile(p.Piece+".exe", p.Piece) {
		t.Fatal("another file is taken for the installed program")
	}
}

func TestTheServerIsToldItsRecordsAHomeAndWhatInstallsItAndNothingElse(t *testing.T) {
	told := Environment(`C:\records`, `C:\Users\somebody`)
	if len(told) != 3 || told[0] != `ECRAN_DATA_DIR=C:\records` || told[1] != `USERPROFILE=C:\Users\somebody` || told[2] != "ECRAN_INSTALLED_BY=setup" {
		t.Fatalf("%q", told)
	}
}

// The setup of a newer version is a file in the folder the app named, under
// a name the app wrote: of what the server said, only a version is in it,
// and only a version newer than the app's own has one.
func TestTheSetupOfANewerVersionIsNamedByTheApp(t *testing.T) {
	p := places(t)
	setup, ok := Setup(p, "0.2.0-beta.3", "0.2.0-beta.1", "arm64")
	if !ok || setup != `C:\Users\somebody\AppData\Local\Ecran Server\records\updates\ecran-server-0.2.0-beta.3-windows-arm64-setup.exe` {
		t.Fatalf("%q %v", setup, ok)
	}
	// It is under the records, where the server may write, and not among
	// the programs.
	if !strings.HasPrefix(setup, p.Records+`\`) || strings.HasPrefix(setup, p.Programs) {
		t.Fatalf("%q", setup)
	}
	// An app that is no release takes any release for a newer one.
	if _, ok := Setup(p, "0.1.0-beta.1", "0.0.0", "amd64"); !ok {
		t.Fatal("no release has a setup for an app built from the source")
	}
	for what, c := range map[string][3]string{
		"its own version":             {"0.2.0", "0.2.0", "amd64"},
		"an older version":            {"0.1.9", "0.2.0", "amd64"},
		"a beta of its own release":   {"0.2.0-beta.9", "0.2.0", "amd64"},
		"what is no version":          {"newest", "0.2.0", "amd64"},
		"a version with a folder":     {`0.3.0\..\..\x`, "0.2.0", "amd64"},
		"a version with a path":       {"../0.3.0", "0.2.0", "amd64"},
		"a version and more":          {"0.3.0 & calc", "0.2.0", "amd64"},
		"no version":                  {"", "0.2.0", "amd64"},
		"an own version that is none": {"0.3.0", "dev", "amd64"},
		"a processor with no setup":   {"0.3.0", "0.2.0", "386"},
		"a processor that is a path":  {"0.3.0", "0.2.0", `..\amd64`},
	} {
		if setup, ok := Setup(p, c[0], c[1], c[2]); ok || setup != "" {
			t.Errorf("%s: %q", what, setup)
		}
	}
}

func TestWhatAnInstallWrites(t *testing.T) {
	p := places(t)
	if AtSignIn(p) != `"`+p.Piece+`"` {
		t.Fatal(AtSignIn(p))
	}
	text, numbers := Listed(p, "0.1.0", 30<<20)
	said := map[string]string{}
	for _, v := range text {
		said[v[0]] = v[1]
	}
	if said["DisplayName"] != "Ecran Server" || said["DisplayVersion"] != "0.1.0" || said["UninstallString"] != `"`+p.Piece+`" uninstall` ||
		said["InstallLocation"] != p.Programs || said["DisplayIcon"] != p.Piece {
		t.Fatalf("%q", said)
	}
	counted := map[string]uint32{}
	for _, v := range numbers {
		counted[v[0].(string)] = v[1].(uint32)
	}
	if counted["EstimatedSize"] != 30<<10 || counted["NoModify"] != 1 || counted["NoRepair"] != 1 {
		t.Fatalf("%v", counted)
	}
	// Everything is in the person's own half of the registry, under keys
	// of the app's own name.
	if !strings.HasSuffix(ListKey, `\Uninstall\live.ecran.server`) || !strings.HasSuffix(RunKey, `\CurrentVersion\Run`) {
		t.Fatal(ListKey, RunKey)
	}
}

func TestTheFirewallIsToldOfTheServerAloneFromTheLocalSubnet(t *testing.T) {
	p := places(t)
	out, in := Rule(p.Server)
	line := " " + strings.Join(in, " ") + " "
	for _, part := range []string{" add rule ", " name=Ecran Server ", " dir=in ", " action=allow ", " program=" + p.Server + " ", " profile=any ", " remoteip=localsubnet ", " enable=yes "} {
		if !strings.Contains(line, part) {
			t.Errorf("the rule lacks %q: %s", part, line)
		}
	}
	// No port is opened for whatever listens there, and nothing further
	// than the local subnet is let in.
	if strings.Contains(line, "localport") || strings.Contains(line, "remoteip=any") || strings.Contains(line, "dir=out") {
		t.Errorf("the rule: %s", line)
	}
	// Before it, every rule that names the server is taken out, also as
	// Windows writes the name in its own rules; and nothing that names
	// another program.
	if len(out) != 2 || strings.Join(out[0], " ") != "delete rule name=all program="+p.Server ||
		strings.Join(out[1], " ") != "delete rule name=all program="+strings.ToLower(p.Server) {
		t.Fatalf("%q", out)
	}
	for _, args := range Unrule(p.Server) {
		named := false
		for _, arg := range args {
			named = named || strings.HasPrefix(arg, "program=") && SameFile(strings.TrimPrefix(arg, "program="), p.Server)
		}
		if !named {
			t.Fatalf("rules are taken out that do not name the server: %q", args)
		}
	}
}

func TestAnUninstallRemovesItsTwoFilesAndNoFolderWithWhatIsInIt(t *testing.T) {
	p := places(t)
	line, ok := Removal(`C:\Windows\System32`, p)
	if !ok {
		t.Fatal("no line")
	}
	want := `"C:\Windows\System32\cmd.exe" /d /c ""C:\Windows\System32\PING.EXE" -n 4 127.0.0.1 >nul & del /f /q "` + p.Piece + `" "` + p.Server + `" & rmdir "` + p.Programs + `""`
	if line != want {
		t.Fatalf("\n%s\n%s", line, want)
	}
	// rmdir without /s removes a folder only when it is empty: whatever
	// else somebody put there stays, and so does the folder.
	if strings.Contains(strings.ToLower(line), "/s") || strings.Contains(line, p.Kept+`"`) || strings.Contains(line, "records") {
		t.Fatalf("the line removes more than the app's two files: %s", line)
	}
	// A name the shell would read as more than a name is given to no shell.
	for _, odd := range []string{`C:\Users\a&b\AppData\Local`, `C:\Users\100%\AppData\Local`, `C:\Users\a^b\AppData\Local`, `C:\Users\a|b\AppData\Local`} {
		q, known := PlacesOf(odd, `C:\Users\somebody\AppData\Roaming`)
		if !known {
			t.Fatalf("no places under %q", odd)
		}
		if line, ok := Removal(`C:\Windows\System32`, q); ok {
			t.Errorf("a shell is given %s", line)
		}
	}
}
