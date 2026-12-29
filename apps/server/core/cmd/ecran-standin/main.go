// The program ecran-standin: a service plugin that stands in for a real one,
// to run beside a server and see its page, a device's questions and a play
// work. It answers made-up versions and a row of films out of copyright, and
// plays made-up bytes in ranges: no film, nothing a player can show.
//
//	ecran-standin -key-file /run/secrets/standin [-listen 127.0.0.1:32727] [-behave honest] [-in-plays-alone]
//
// The key file is the one the server reads for the plugin, in the folder
// ECRAN_PLUGIN_KEYS names. -behave makes it answer as a plugin must not, to
// see what the server makes of it.
package main

import (
	"errors"
	"flag"
	"fmt"
	"net"
	"net/http"
	"os"
	"slices"
	"time"

	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/standin"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, "ecran-standin:", err)
		os.Exit(1)
	}
}

func run(args []string) error {
	flags := flag.NewFlagSet("ecran-standin", flag.ContinueOnError)
	listen := flags.String("listen", "127.0.0.1:32727", "the address and port to listen on")
	keyFile := flags.String("key-file", "", "the file of the key the server sends (required)")
	behave := flags.String("behave", string(standin.Honest), fmt.Sprintf("how to answer: one of %v", standin.Behaviours))
	delay := flags.Duration("delay", 5*time.Second, "how long -behave slow waits, and -behave stalls stops")
	inPlays := flags.Bool("in-plays-alone", false, "behave so in plays alone, and answer every other kind honestly")
	if err := flags.Parse(args); err != nil {
		return err
	}
	if *keyFile == "" {
		return errors.New("-key-file is required: the file of the key the server sends")
	}
	kept, err := os.ReadFile(*keyFile)
	if err != nil {
		return err
	}
	key, err := domain.ReadPluginKey(kept)
	if err != nil {
		return err
	}
	behaviour := standin.Behaviour(*behave)
	if !slices.Contains(standin.Behaviours, behaviour) {
		return fmt.Errorf("-behave %q: one of %v", *behave, standin.Behaviours)
	}
	plugin := standin.New(key)
	plugin.Behave(behaviour, *delay, "http://127.0.0.1:9/elsewhere")
	if *inPlays {
		plugin.InPlaysAlone()
	}
	listener, err := net.Listen("tcp", *listen)
	if err != nil {
		return err
	}
	fmt.Fprintf(os.Stderr, "ecran-standin listens on %s, %s\n", listener.Addr(), behaviour)
	server := &http.Server{Handler: plugin, ReadHeaderTimeout: 5 * time.Second, IdleTimeout: 2 * time.Minute}
	return server.Serve(listener)
}
