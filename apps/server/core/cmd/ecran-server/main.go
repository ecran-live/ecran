// The program ecran-server: Ecran's server.
//
// This file is the composition root. It reads what the server is told,
// makes each adapter, hands them to the acts and the acts to the HTTP side,
// and listens. Nothing else in the server knows which adapter it was given.
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/netip"
	"os"
	"os/signal"
	"syscall"
	"time"

	"ecran.live/server/internal/acts"
	"ecran.live/server/internal/adapters/announce"
	"ecran.live/server/internal/adapters/argon"
	"ecran.live/server/internal/adapters/box"
	"ecran.live/server/internal/adapters/fetch"
	"ecran.live/server/internal/adapters/folders"
	"ecran.live/server/internal/adapters/plugins"
	"ecran.live/server/internal/adapters/records"
	"ecran.live/server/internal/adapters/secret"
	"ecran.live/server/internal/adapters/serverkey"
	"ecran.live/server/internal/adapters/system"
	"ecran.live/server/internal/domain"
	"ecran.live/server/internal/signed"
	"ecran.live/server/internal/web"
)

func main() {
	// The server starts its own program again to run a file plugin in. With
	// that word it is a box's child and nothing else, before anything of
	// the server's is read: a child has no environment to read.
	if len(os.Args) > 1 && os.Args[1] == box.Word {
		if box.Child(os.Stdin, os.Stdout) != nil {
			os.Exit(1)
		}
		return
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	if err := run(ctx, os.Getenv, os.Stderr, nil); err != nil {
		fmt.Fprintln(os.Stderr, refusal(err))
		os.Exit(1)
	}
}

// refusal is the one line a server that does not start writes before it
// ends: the program's name, and why.
func refusal(err error) string {
	return "ecran-server: " + err.Error()
}

// run is the server from its start to its end. listening, when given, is
// told the address once the server listens.
func run(ctx context.Context, getenv func(string) string, out io.Writer, listening func(net.Addr)) error {
	cfg, err := readConfig(getenv)
	if err != nil {
		return err
	}
	logger := log.New(out, "", log.LstdFlags)
	if catalogueSays != "" {
		logger.Print(catalogueSays)
	}

	kept, err := records.Open(cfg.dataDir)
	if err != nil {
		return err
	}
	defer kept.Close()

	clock, random := system.Clock{}, system.Random{}

	// A server without an owner opens its first start; one with an owner
	// never does. Which it is, is read from the owner's record.
	var first *domain.FirstStart
	var word string
	if _, owned := kept.Owner(); !owned {
		first, word, err = domain.NewFirstStart(random, clock.Now())
		if err != nil {
			return err
		}
	}

	owner := acts.NewOwner(kept, argon.New(), clock, random, first)
	playing := acts.NewPlaying(clock)
	guests := acts.NewGuests(owner, kept, kept, clock, random, playing)
	pairing := acts.NewPairing(owner, kept, guests, kept, serverkey.Maker{}, clock, random)
	devices := acts.NewDevices(owner, kept, guests, clock, playing)
	secrets := secret.New(kept, random, clock)
	// The collection's folders are the variable's, or those the owner named
	// at the page, which are kept; the owner is shown this machine's folders
	// to name one.
	collection := acts.NewCollection(owner, acts.FoldersFrom{
		Variable: cfg.collection, Kept: kept, Places: folders.NewPlaces(cfg.home), Records: cfg.dataDir, Ready: secrets.Ready,
	}, folders.New(), kept, clock, logger.Printf)
	if collection.Named() {
		// The collection's versions are sealed as a plugin's are, and there
		// may be no plugin to have made the secret.
		if err := secrets.Ready(); err != nil {
			return err
		}
	}
	// What the server is called: the variable's name, the one its owner gave
	// at the page, or its own.
	self := acts.NewServer(owner, kept, clock, cfg.name, cfg.dataDir)
	asked := acts.NewPlugins(owner, cfg.plugins, kept, plugins.New(plugins.DefaultTimes, domain.Version),
		secrets, clock, logger.Printf, playing, collection, guests)
	plays := acts.NewPlays(asked, kept, plugins.NewPlayer(plugins.DefaultPlayTimes, domain.Version), playing)
	// A file plugin's text is run in a child of this very program, and what
	// it wants fetched is the one thing the server asks the internet for.
	program, err := os.Executable()
	if err != nil && cfg.files {
		return fmt.Errorf("the server cannot find its own program, which it runs file plugins in: %v (ECRAN_FILE_PLUGINS=off starts it without them)", err)
	}
	files := acts.NewFiles(cfg.files, owner, kept, kept, cfg.plugins, plugins.Files{}, box.New(program, box.DefaultTimes), fetch.New(fetch.DefaultTimes),
		clock, logger.Printf)
	guests.SeeFiles(kept)
	// Whether a newer version is out is the first thing the server asks the
	// internet by itself: where it is a release, nobody switched it off, and
	// its owner did not choose to hear nothing. It asks through one fetcher,
	// which says that a server asks.
	internet := fetch.NewForTheServer(fetch.DefaultTimes)
	updates := updatesOf(cfg, domain.Version, signed.Keys(), kept, internet, clock, logger.Printf)
	// Where what started the server installs a newer version, the server
	// has that version's file ready: fetched from the same host, by the
	// same fetcher, and kept in a folder beside the records.
	updates.Installs(cfg.installedBy, internet, kept.Updates(), playing)
	self.ToldBy(updates)
	// And the catalogue's source, with the key its owner typed at the page:
	// the second thing it asks by itself, and only once there is a key.
	catalogue := acts.NewCatalogue(cfg.catalogue, owner, guests, kept, catalogueSource(internet), kept.Catalogue(), clock, logger.Printf)
	// With no catalogue to ask, a title is what the collection's files say.
	catalogue.HeldBy(collection)
	asked.ShowFiles(files)
	watched := acts.NewStandings(owner, kept, kept.People(), kept, guests, clock, random, logger.Printf)
	guests.TakeAlong(watched)
	people := acts.NewProfiles(owner, kept, guests, watched, clock)
	handler := web.New(self, owner, pairing, devices, guests, people, watched, asked, files, plays, collection, catalogue, acts.NewNext(watched, catalogue, clock), cfg.origins, cfg.callers, web.DefaultLimits, clock, logger.Printf).Handler()
	server := web.NewHTTPServer(handler, web.DefaultLimits, func(line string) { logger.Print(line) })

	listener, err := net.Listen("tcp", cfg.listen)
	if err != nil {
		return err
	}
	if first != nil {
		// Written once it listens, so that where it says to open it, it
		// answers.
		here, at := openedAt(listener.Addr(), announce.Machine{Listens: netip.IPv4Unspecified()}.Now, cfg.callers.PlainPages())
		fmt.Fprint(out, firstWords(word, domain.FirstStartLife, here, at))
	}
	logger.Printf("ecran-server %s listens on %s", domain.Version, listener.Addr())
	for _, plugin := range cfg.plugins {
		logger.Printf("the plugin %s is named", plugin.Name)
	}
	for _, folder := range collection.Folders() {
		logger.Printf("the collection's folder %s is named", folder)
	}
	if !cfg.files {
		logger.Printf("file plugins are switched off")
	}
	if !cfg.updates {
		logger.Printf("the server does not ask whether a newer version of it is out: switched off")
	}
	if listening != nil {
		listening(listener.Addr())
	}
	go readCollection(ctx, collection, cfg.every)
	go askFiles(ctx, files)
	go sweepKept(ctx, people, watched, logger.Printf)
	go restHistories(ctx, watched, logger.Printf)
	go askUpdates(ctx, updates, domain.UpdatesFirst)
	go sweepCatalogue(ctx, catalogue)
	announcing, goodbye := context.WithCancel(ctx)
	found, gone := announceServer(announcing, cfg.announce, self.Name(), listener.Addr(), random, logger.Printf)
	// Before the first request is answered: the owner's page says how the
	// server is found, and a name given there is told to the network.
	self.AnnouncedBy(found)
	defer func() {
		goodbye()
		<-gone
	}()

	// A device that was paired speaks to the server encrypted, on the port a
	// browser opens the page at.
	both := web.BothWays(listener, serverkey.NewCertificates(kept).Certificate, web.DefaultLimits)
	served := make(chan error, 1)
	go func() { served <- server.Serve(both) }()
	select {
	case err := <-served:
		return err
	case <-ctx.Done():
	}
	ending, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	err = server.Shutdown(ending)
	// What a play that went on moved of its line is written before the
	// server is gone, however the listening ended.
	settled := watched.Settle()
	if err != nil && !errors.Is(err, context.DeadlineExceeded) {
		return err
	}
	return settled
}

// readCollection reads the collection's folders at the start, and then as
// often as the operator said, until the server ends. A server that has none
// yet may be given one at its page: it is read then, and from then on here.
func readCollection(ctx context.Context, collection *acts.Collection, every time.Duration) {
	collection.Read()
	if every == 0 {
		return
	}
	ticker := time.NewTicker(every)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			collection.Read()
		}
	}
}

// askFiles asks each file plugin for its rows when its time has come, until
// the server ends: a little after the start, and then as the acts say. The
// acts hold the times; this looks as often as the first of them is long.
func askFiles(ctx context.Context, files *acts.Files) {
	if !files.On() {
		return
	}
	ticker := time.NewTicker(domain.FileAskFirst)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			files.Tick(ctx)
		}
	}
}

// sweepKept takes out what has stayed its time, until the server ends: at
// the start, and then now and again. What is kept of a guest after their
// last day; then, of where films and episodes stand, the lines that have
// said "forgotten" their time and what is nobody's any longer. The acts
// hold how long each is.
func sweepKept(ctx context.Context, people *acts.Profiles, watched *acts.Standings, logf func(string, ...any)) {
	ticker := time.NewTicker(domain.KeptLookedAtEvery)
	defer ticker.Stop()
	for {
		if err := people.Sweep(); err != nil {
			logf("taking out what is kept of a guest whose time is over: %v", err)
		}
		if err := watched.Sweep(); err != nil {
			logf("taking out what has stayed its time of where films and episodes stand: %v", err)
		}
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
	}
}

// restHistories writes the lines of the plays that stand, until the server
// ends: a play that goes on moves its line twice a minute, and the history
// is not written for each. The acts hold how long a play has to stand.
func restHistories(ctx context.Context, watched *acts.Standings, logf func(string, ...any)) {
	ticker := time.NewTicker(domain.HistoryLookedAtEvery)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			if err := watched.Rest(); err != nil {
				logf("writing how far a play went into a profile's history: %v", err)
			}
		}
	}
}

// sweepCatalogue takes out of the catalogue's copy what was kept its time,
// when the server starts and every hour.
func sweepCatalogue(ctx context.Context, catalogue *acts.Catalogue) {
	catalogue.Tick()
	ticker := time.NewTicker(time.Hour)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			catalogue.Tick()
		}
	}
}

// updatesOf is what asks whether a newer version is out, as the server was
// told: switched off where whoever started it said so.
func updatesOf(cfg config, version string, keys []signed.Key, records domain.UpdateRecords, internet domain.Internet, clock domain.Clock, logf func(string, ...any)) *acts.Updates {
	return acts.NewUpdates(cfg.updates, version, keys, records, internet, clock, logf)
}

// askUpdates asks the update feed whether a newer version of the server is
// out when the time for it has come, until the server ends. The acts hold
// the times; this looks as often as look says, and at once when the acts
// say that an ask became due, which is its owner's press at the page. A
// server that may ask nobody, whatever its owner chooses, has no clock for
// it.
func askUpdates(ctx context.Context, updates *acts.Updates, look time.Duration) {
	if !updates.CouldAsk() {
		return
	}
	ticker := time.NewTicker(look)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		case <-updates.Wake():
		}
		updates.Tick(ctx)
	}
}

// announceServer tells the home's network that the server is there, where on
// says so, from the moment it listens until it ends. It gives what the acts
// ask how the server is found and tell a new name, and what is closed once
// goodbye is said. A server that cannot be announced runs on, and its
// address is typed.
func announceServer(ctx context.Context, on bool, name string, at net.Addr, random domain.Random, logf func(string, ...any)) (domain.Announcing, <-chan struct{}) {
	gone := make(chan struct{})
	listens, err := netip.ParseAddrPort(at.String())
	machine := announce.Machine{Listens: listens.Addr()}
	unannounced := announce.Unannounced{Machine: machine, Port: listens.Port(), Off: !on}
	if !on {
		close(gone)
		return unannounced, gone
	}
	if err != nil || !machine.Reaches() {
		logf("the server is not announced: it listens on %s, which is no address of the home's network", at)
		close(gone)
		return unannounced, gone
	}
	announcer, err := announce.New(name, listens.Port(), machine, random, logf)
	if err != nil {
		logf("the server is not announced: %v", err)
		close(gone)
		return unannounced, gone
	}
	go func() {
		defer close(gone)
		announcer.Run(ctx)
	}()
	return announcer, gone
}
