package piece

import "strings"

// What an install writes, and what takes it away: each as a value, so that
// what is written is tested where no Windows is.

const (
	// RunKey is where Windows keeps what it starts when a person signs in,
	// in that person's own half of the registry.
	RunKey = `Software\Microsoft\Windows\CurrentVersion\Run`
	// ListKey is the app's line in the system's list of what is installed,
	// in the person's own half too: nothing is installed for anybody else.
	ListKey = `Software\Microsoft\Windows\CurrentVersion\Uninstall\` + Identifier
	// RuleKept is the value under ListKey that says an administrator let
	// the firewall's rule be added: a newer version then asks for none, and
	// an uninstall asks for one to take the rule out.
	RuleKept = "FirewallRule"
)

// The app's own words, each the first word it is started with. Nobody else
// says them: the system's list (Uninstall), the app itself as an
// administrator (Rule, Unrule), and what installs it with nobody to ask
// (Install).
const (
	WordInstall   = "install"
	WordUninstall = "uninstall"
	WordRule      = "rule"
	WordUnrule    = "unrule"
)

// AtSignIn is what Windows runs when the person signs in.
func AtSignIn(p Places) string {
	return `"` + p.Piece + `"`
}

// Listed is the app's line in the system's list of what is installed: the
// values that are text, in their order, and those that are numbers.
func Listed(p Places, version string, bytes int) (text [][2]string, numbers [][2]any) {
	text = [][2]string{
		{"DisplayName", Name},
		{"DisplayVersion", version},
		{"Publisher", "Ecran"},
		{"InstallLocation", p.Programs},
		{"DisplayIcon", p.Piece},
		{"UninstallString", `"` + p.Piece + `" ` + WordUninstall},
		{"URLInfoAbout", "https://ecran.live"},
	}
	numbers = [][2]any{
		{"NoModify", uint32(1)},
		{"NoRepair", uint32(1)},
		{"EstimatedSize", uint32(bytes / 1024)},
	}
	return text, numbers
}

// Rule is what the firewall is told, as the arguments of Windows' own tool
// after `netsh advfirewall firewall`: first every rule that names the
// server's program is taken out (the block rules Windows writes by itself
// when a program first listens and nobody answered, which would win over
// any rule that allows; and a rule of an older install), then one is added.
// It lets in what comes for the server's program alone, on every kind of
// network, from the local subnet and from nowhere further.
func Rule(server string) (out [][]string, in []string) {
	return Unrule(server), []string{"add", "rule", "name=" + Name, "dir=in", "action=allow", "program=" + server,
		"enable=yes", "profile=any", "remoteip=localsubnet"}
}

// Unrule takes out every rule that names the server's program: as the name
// is written, and as Windows writes it into its own rules, in small letters.
func Unrule(server string) [][]string {
	out := [][]string{{"delete", "rule", "name=all", "program=" + server}}
	if small := strings.ToLower(server); small != server {
		out = append(out, []string{"delete", "rule", "name=all", "program=" + small})
	}
	return out
}

// Removal is the line Windows' own shell is left with as an uninstall ends,
// since a program cannot remove the file it runs from: a moment later it
// removes the app's two files, and the folder if nothing else is in it.
// Nothing else is removed, whatever the folder holds: no line here removes a
// folder with what is in it. A folder whose name the shell would read as
// more than a name is left as it is.
func Removal(system string, p Places) (string, bool) {
	for _, name := range []string{system, p.Programs} {
		if strings.ContainsAny(name, "\"%^&|<>!\r\n") {
			return "", false
		}
	}
	shell, wait := system+`\cmd.exe`, system+`\PING.EXE`
	return `"` + shell + `" /d /c ""` + wait + `" -n 4 127.0.0.1 >nul & del /f /q "` + p.Piece + `" "` + p.Server +
		`" & rmdir "` + p.Programs + `""`, true
}
