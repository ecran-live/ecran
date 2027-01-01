// A stand-in for the server, for a machine that is thrown away: it says the
// lines a file tells it to, as the server's log says a line, and waits until
// it is ended. It listens nowhere and asks nobody.
//
// tools/installed.ps1 puts it in the server's place beside an installed app,
// to see what the app does on a line that the server itself says only of a
// real release at the real update feed: that a newer version is fetched, and
// that its owner asked for it to be installed. It is no part of the app, and
// of no release.
package main

import (
	"bufio"
	"log"
	"os"
	"path/filepath"
)

// says is the file of its lines, in the records' folder the app names.
const says = "a stand-in says.txt"

func main() {
	file, err := os.Open(filepath.Join(os.Getenv("ECRAN_DATA_DIR"), says))
	if err != nil {
		os.Stdout.WriteString("ecran-server: a stand-in with nothing to say\n")
		os.Exit(1)
	}
	out := log.New(os.Stdout, "", log.LstdFlags)
	lines := bufio.NewScanner(file)
	for lines.Scan() {
		out.Print(lines.Text())
	}
	file.Close()
	// Ended by whoever started it, as the server is.
	select {}
}
