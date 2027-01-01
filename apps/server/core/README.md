# The server

`ecran-server`: the program a person runs at home, which the apps play
from. It is written in Go, with Go's standard library and the Go
team's own `golang.org/x/crypto`, and nothing else: one file a system,
built for all of them from one machine. (With `x/crypto` comes the Go
team's list of certificate authorities, a module of its own in the same
repository, for a system that has none. One piece of Go's own
arithmetic, which Go keeps to itself, is copied in:
[internal/cpace/field](internal/cpace/field/README.md). And one piece
of somebody else's is kept as Go source that a tool made, a JavaScript
interpreter: [internal/adapters/box/qjs](internal/adapters/box/qjs/README.md).
No module is added for either.)

**It is being built.** Today it starts, is made somebody's own by a
word it writes into its log, signs its owner in and lets them change
their password, on pages of its own. It tells an app that asks
what it is and which contract it speaks, and pairs a device by a code
the device shows and the owner types. Its owner lets a guest in, by a
link, to play what the owner chose until a day the owner chose. It asks
the service plugins its operator names, and its owner turns on, what there is to play, where a
version's parts are and what rows to show, and answers a paired device
with what they said, copied and cut. It passes a version's bytes on from
the plugin that gave it, to whoever hands back the version's reference,
two plays at once a device. It plays the films and episodes in the
folders it is given, by itself: each known by the IMDb id in its
name or an NFO beside it, or typed by its owner, and sent as what its
first bytes say it is. Its owner names those folders at the page, from a
list of the machine's own, and gives the server its name there, each
with the password; a variable that whoever starts it sets rules over
either. It tells the home's network that it is there, so
that an app can find it, and tells its owner whether it is found, and
where it is not, why. It takes file plugins: one file of JavaScript
that its owner pastes at the page and approves with the password, run in
a box, a process of its own that reaches nothing, and fetched for by the
server from the hosts the owner was shown and nowhere else; a device is
shown the rows it last gave. The page where a file is pasted has the
text to give an assistant that is to write one (`internal/web/brief.md`),
takes the assistant's reply with the file in one block of code, and
says what was wrong with a file in one text to paste back. It keeps
who watches, the home's people and those under a guest, where each
of their films and episodes stands, so that what was left on one device
goes on at its minute on another, the history of their plays, a
line a play with the device it was on, the titles each put on a list,
and what each chose to hear and to read: ids and seconds beside the
records, a file a profile for each, told to the devices of whose it is
alone, and to its owner as a number or not at all. A server that
is a release asks the project's update feed once a day whether a newer
version is out, of the stable releases or of the betas too as its owner
chose, holds the answer to the keys it was built with, and tells its
owner, loudly where the version it runs has a fault of security; where
what started it can install a release's file it fetches that file,
holds it to the signed list and keeps it for whoever installs, and it
installs nothing itself. For a Linux machine a release has a package
that brings the server's service, and the image of a container, each
written by a second program here (`cmd/ecran-linux`) to the same bytes
on every machine.

- How it is run: [docs/server/running.md](../../../docs/server/running.md).
- Every variable it reads: [docs/server/configuration.md](../../../docs/server/configuration.md).
- What it keeps, and for how long: [docs/server/records.md](../../../docs/server/records.md).
- What it does, a subject a file: [docs/spec](../../../docs/spec).
- What an app asks it: [packages/contract](../../../packages/contract/README.md).

## Build and test

Needs Go 1.27. A Go from 1.21 on fetches the version `go.mod` names by
itself. The first build compiles the interpreter, one Go file of 8 MB:
some 8 seconds and 2.3 GB of memory, once for each system and once more
for the race detector; after that Go has it.

```bash
cd apps/server/core
go test -race ./...                         # or, from anywhere: pnpm --filter @ecran/server test
gofmt -l . && go vet ./...                  # the lint: pnpm --filter @ecran/server lint
go build -o dist/ecran-server ./cmd/ecran-server

mkdir -p /tmp/ecran-data
ECRAN_DATA_DIR=/tmp/ecran-data ECRAN_LISTEN=127.0.0.1:32726 dist/ecran-server
```

For another system, with nothing installed for it:
`GOOS=linux GOARCH=arm64 go build -o dist/ecran-server ./cmd/ecran-server`.

## How it is built

Four layers, each a folder under `internal/`, and one file that puts
them together. An inner layer never imports an outer one. Beside them,
the pairing's proof and a release's, each arithmetic and nothing of the
server's, and what writes a release's files for Linux.

```
cmd/ecran-server/     the composition root: reads the variables, makes each adapter,
                      hands them on, listens, and asks the file plugins, and
                      whether a newer version is out, on their clocks. Nothing
                      else reads the environment.
                      Started with the word "box" it is a box's child and nothing
                      else.
cmd/ecran-standin/    the stand-in plugin, as a program to run beside a server
cmd/ecran-linux/      what writes a release's package and container's image for Linux,
                      out of the release's own programs, and the two images as the one
                      a registry is handed: run by tools/release.sh, and no part of the
                      server
cmd/ecran-stage/      a server to try an app against: it starts the server and the
                      stand-in plugin on this machine alone, on ports the system
                      gives, with a made-up collection (a film, two episodes
                      of a series); makes the owner; and types a pairing's
                      code for whoever asks, as the owner would; or, told
                      so, makes no owner and says the first start's word. An app's
                      end-to-end spec runs it, and so do the tests that hold
                      an app's ways to a server against one. No part of the
                      server, and in no release
internal/
  domain/             what the server is about: the owner, a sign-in, the first start,
                      the count of wrong passwords, a pairing's code, a device and its
                      credential, a plugin and where it may be, a title, a version, its
                      parts, a row, a guest and their link, where a request came from and what is the home, what it is called on the network and how it stands with being found there, a folder as it is named, a file of the collection and what its name, an
                      NFO or its first bytes say, a file plugin's head, its text as it
                      is kept and when it is asked next, an address it may have
                      fetched, a release's version and its list as it is
                      written, the bounds of each, and the ports.
                      Pure: no disk, no network, no clock of its own; the time is
                      handed in.
  acts/               what can be done: claim, sign in, sign out, give the password
                      again, change it; type a device's code, answer a device that
                      asks, take its proof, take a device back; let a guest in,
                      make their link, take them back; turn a plugin on, take
                      it out; ask the collection and the plugins what a device asks;
                      read the collection's folders, type an id for a file; name a
                      folder and remove one, walk the machine's folders to find
                      it; give the server a name, say how it is found; play a
                      version, and count the plays, cutting them at a taking back;
                      read a pasted file plugin, approve it, ask it for its rows at
                      the owner's word and on the server's clock, take it out; ask
                      the update feed whether a newer version is out, and hold
                      what it answers; keep what the owner chose to be told of; keep the catalogue's key on the owner's
                      password, answer a device from the copy of what the
                      catalogue's source said, and ask the source for what is
                      not there; name the shelves of a page, learn the IMDb id
                      of each title of a list once, and hold what a search
                      found in memory; say what a profile has to go on with,
                      what plays next and what it has finished, from its places
                      and the catalogue. An act speaks to the domain and its ports.
  adapters/           what a port is plugged into:
    records/            the records' one file; beside it what the people watched,
                        and the copy of the catalogue
    tmdb/               the catalogue's source: the one place that names TMDB's
                        hosts, paths and shapes; asks through the port for the
                        internet, and copies every answer member by member
    argon/              the password's hash
    serverkey/          the server's own key, and the certificate that carries it
    secret/             the server's secret: a version's reference sealed, a device's
                        mark for each plugin
    plugins/            a plugin asked over HTTP: held to this machine at every
                        connection, no proxy, no redirect, every answer counted, cut
                        and copied member by member; a play's bytes, on connections
                        of their own, held to the server's short list
    folders/            the collection's folders, each read through itself alone
                        (os.Root): no path, link or name out of it, a regular file
                        alone, opened without waiting, nothing written; and the
                        machine's folders listed for the owner to name one: a
                        folder at a time, folders' names alone, nothing hidden
                        and no link, within bounds
    fetch/              what a file plugin wants fetched, whether a newer
                        version is out, and what the catalogue's source says,
                        asked of the internet; a key said to one host in a
                        header:
                        the address held as written, every address held again
                        where the name leads, no proxy, no redirect, nothing
                        unpacked, and a failure said in the server's own sentence
    announce/           the server told to the home's network by multicast DNS: what
                        anybody there sends read within its length, everything sent to
                        the whole network and to nobody alone, its own words known again;
                        how it stands on each network, for the owner's page
    box/                a file plugin's text run where it reaches nothing: in a
                        child of the server's own program, one an ask, spoken to
                        over a pipe and killed after; the interpreter's every ask
                        of a system a refusal written by hand
      qjs/                the interpreter, QuickJS-NG, as Go source a tool made:
                          never edited, made anew
    system/             the clock, random bytes
  cpace/              the pairing's proof (CPace), both sides of it, pure: held to the
                      draft's vectors, which are files of the contract
    field/              arithmetic copied from Go, for the one function Go lacks
  signed/             a release's proof: a text held to a signature of OpenSSH's
                      own tool by one of the keys the build carries (the file
                      `keys`), with the standard library alone; pure
  linux/              a release's files for Linux: a Debian package with the
                      server's service, and a container's image, each written
                      with the standard library alone, to the same bytes on
                      every machine; the unit and the package's scripts (`files`)
  contract/           the Go types of the contract, held to its example files
  web/                HTTP: the limits, the guards, where a request came from, the
                      doors, /v1, the owner's page, the pages a file plugin is
                      pasted, approved and tried at, those a folder is found and
                      added at, the server's own
  doubles/            stand-ins for the ports, and a device's side of a pairing,
                      for the tests
  standin/            a service plugin that stands in for a real one, honest or told
                      to behave as a plugin must not, with made-up bytes in ranges:
                      the tests ask it over real connections, and ecran-standin
                      runs it beside a server
```

```
 a request ─▶ guards ─────────▶ a door ──────────────▶ an act ─▶ ports ◀─ adapters
             the policy          nobody                  claim     records   one file
             the Host held       the owner               sign in   hasher    Argon2id
             the origin held     the owner, just asked   pair      keys      P-256
             a form's end        any device              …         clock
                                 a device                          random
```

The rules that keep it so:

- **One concern a file.** An act is a file; a guard is a function with
  its reason above it; a system's own call (the lock, the replace) is a
  file with a build tag.
- **`web` decides nothing about an owner or a password.** It reads a
  request, calls an act, and writes what came of it.
- **Every route is one line of one table** (`web.Server.Routes`): a
  method, a path, a door. A play is the one route of an app's with no
  credential: the reference in its address is what it is held by. What is not in the table is not found. A
  route with `GET` changes nothing.
- **A new route behind no door fails a test** until it is named in
  that test, with why it may be open.
- **A route is the page's or an app's, by its door, and nothing
  crosses.** The page's routes are held by the origin and the cookie;
  an app's by a device's credential, or by a pairing's own bounds. No
  cookie is read on an app's route and no credential on the page's.
- **`acts` seals and opens what a pairing says inside its session**,
  so it reads those two kinds of the contract itself; every other kind
  of an app's is `web`'s to read and write.
- **A plugin's answer is read by `adapters/plugins` alone**, into the
  plugin's side of the contract, and copied from there member by
  member into the domain's types, each through the domain's bounds.
  Nothing a plugin sent reaches `acts` or `web` but those types; of a
  play, its status, length, range and type, each held to its list, and
  its bytes. A file plugin's head and its answer are read there too, the
  same way.
- **A file plugin is kept by `acts.Files` alone, on the password given
  with the approval itself**, as the text whose hosts were shown. It is
  fetched for from the hosts that are kept, never from its head read
  again; and a device's question starts no file.
- **A folder is named, and the server given a name, by its acts
  alone, each on the password given with it**; a variable that is set
  rules over the page, and the act refuses there. The machine's folders
  are listed by `adapters/folders` alone, and shown only on the
  password given a moment ago.
- **What is under `/v1` is in the contract's document, and the other
  way round**; a test holds the two equal.
- **A file plugin's text is run by `adapters/box` alone, and a child
  is taken at its word for nothing.** The child is the file's by the
  time it answers: every frame it sends is held to its kind and its
  bounds, and a bound the child holds the server holds again.
- **The internet is asked by `adapters/fetch` alone, and an error of
  Go's does not leave it.** What a fetch comes to is a status and bytes,
  or one of the domain's sentences, that very error: Go's own names the
  address dialled, the machine's resolver and bytes of the host's.
- **A port's double is in `doubles`**, never in the package under
  test: the same stand-in serves every layer's tests.
- **Every safeguard has a test that fails without it.** A change to one
  is checked by taking the safeguard out and seeing the test fail.

## The tests

`go test -race ./...` runs all of them with Go's race detector on: Go's
memory safety holds only where two goroutines do not write one thing
at once, and the detector is how that is held.

| Where | What it holds |
|---|---|
| `internal/domain` | the first start's word, tries and minutes; what is held of the word for an app's proof, an answer counted until it is proved; a new password's bounds; the wait that doubles; a sign-in's ends; what is a code, a credential, a device's name; a plugin's name, address and key; where a plugin may be; a title; a line of somebody else's text; a path, a language, a version's numbers; a play's range, the range and size a plugin answers, a play's type; an IMDb id in a name and in an NFO, in the class's forms, and nothing read two ways; a season and an episode; a name and a year to draw; what is passed over; a file's container by its first bytes, and what is dressed as one; a range of a file; what is the internet's and what is not, block by block of IANA's two registries; a host a file may be approved for; an address a file asks to have fetched, as it is written; the fetch's sentences; a file plugin's head as it is written, line by line and byte by byte, and each of its members; a file plugin's text as it is taken, at its most, one under and one over, its hash, and when it is asked next after an answer and after each failure in a row; a pasted reply's one block of code, in each way a block is written, and a reply cut short or of two blocks; what was left out of an answer, counted a row and a reason and listed to a most, each said with what is wanted; a profile's bounds; where a film stands held to its bounds, its moment the server's own, the later moment standing, a most a profile, a forgotten one gone after its time, what changed since a mark and everything for a mark that is none; a play one line of a history while it is heard of, on one device and of one film, watched once it was, a late word of the play it is near, the newest lines kept, a page at a time by a mark that holds when a line goes; a line of a list held to a film or a series, on or off, the later word of a title standing, a hundred titles and the oldest line that says off going first, a mark of its own; a choice held to its bounds, a track's own name to a length and to characters that are drawn, each choice's later moment standing by itself, what was cleared gone and not brought back |
| `internal/cpace` | the draft's vectors, both sides; the map against the draft's own arithmetic for every input; a point of low order refused; another code, another session and another direction each give nothing; one whole pairing, as the contract keeps it, and one whole first start from an app; the two share no message |
| `internal/cpace/field` | the copy is Go's own |
| `internal/acts` | each act; many claims at once make one owner; many wrong passwords at once are one try; a wrong code and a wrong proof pair nothing; a typed code's minute and its four answers; one device a code; a device taken back is refused at once; a plugin turned on with the password again, asked only what it said, in the operator's order, told a mark of its own; a reference the device's, for a day, while its plugin is on; a play's start told to its plugin alone; two plays at once a device, eight connections a play, a place given once nothing flows, plays cut when their device is taken back or their plugin taken out; the collection over real folders: a film and an episode known by their names and NFOs, its versions and its row before the plugins', a name that is not text passed over, an id typed for a film or a series and forgotten, by the owner alone and for what was found, a folder that cannot be read keeping what was found, a file that went ended, a file played as its first bytes say, counted and cut, within its bounds; a file plugin shown before it is kept with nothing of it run, what is none refused in words, approved with the password given with it and as the text that was shown, eight of them, fetched for from the hosts that are kept, its rows shown to a device and to the guests let see it, a failure keeping the last good answer and its words out of the log, asked on the server's own clock and one ask at a time, a new text beginning with nothing, a service plugin's name neither taken nor given up to one, and all of it switched off; a pasted reply's block as what is shown and kept, and what was left out of an answer held for its owner and out of the log; a folder named at the page on the password given with it, read at once and kept, what is no folder, the records' own, one named already or inside another each refused, sixteen of them, one removed on a sign-in and told to no device from then, the walk shown on the password just given, a variable ruling over all of it; the server named on the password given with the name, told to the network, a variable ruling; how it is found handed on as it is now; which devices play now told to the signed-in owner alone, while a play flows and no longer; who watches shown and changed among whose the device is alone, a guest's changes counted, what is kept of a guest gone with them and 30 days after their last day; where films stand told and asked among whose the device is alone, held before anything is kept, a guest's tells counted, a forgotten one said for its time, a profile and a guest taking theirs along, the owner told how many and never which, what cannot be read set aside and not written over, what is nobody's taken out; a play a line on the device that says it plays it and nothing else one, a history read and forgotten among whose the device is alone, a device named as it is called today and not once it is gone, a play that goes on not written for each word, a line forgotten and where its film stands kept, a guest's forgetting counted, a profile and a guest taking their history along, the owner told how many plays, a history that cannot be read set aside; a list and choices told and asked among whose the device is alone, held before anything is kept, a guest's counted with their tells, a title taken off said so for its time, a profile and a guest taking theirs along, the owner told how many titles are on a list and nothing of what was chosen |
| `internal/adapters/records` | a missing folder and an unreadable file are refusals; the file is written whole; one server a folder; the devices, the key, the plugins, the secret, the typed ids, the file plugins, the folders and the name outlive the server; a kept file plugin held to its hash and its bounds as it is read; a kept folder and a kept name held as strictly as the page takes them; nothing written that would not be read again; the profiles outliving the server under whose they are; a profile's places a file of their own that outlives the server, no word of a device's a file's name, a file that is none left as it is and set aside whole, nothing written larger than is read, a profile and a guest taking theirs, what was not written there left alone; a profile's history a file beside its places, read strictly and left as it is where it is none, the most lines there may be written and nothing larger; a profile's list and its choices two files more, the same way, a track's name read back within its bounds or not at all |
| `internal/adapters/argon` | the parameters, carried by the hash; a hash that asks for too much is refused |
| `internal/adapters/serverkey` | the key's kind; its two halves are one key (its certificate is held by `internal/web`) |
| `internal/adapters/secret` | a reference opens as it was sealed and not otherwise; each has a nonce of its own; a device's mark differs by plugin and gives the device's id back to nobody; the secret is made only when a plugin is turned on |
| `internal/adapters/plugins` | against the stand-in over real connections: an honest plugin copied whole; a plugin told the least; the key sent to the plugin alone, no redirect followed, no proxy; an answer that holds, never ends, is cut short, is too large or is of another kind; what a plugin must not say, left out; the most of each kind; sixteen questions at once; an address elsewhere never dialled; a play passed on, the plugin told the least of it, what a play may not be, the plugin's four words, its head waited for its time, its bytes ending short or stopping, the device's leaving, plays not among the questions; a file plugin's head held to the contract's examples, and its object read strictly: no member twice, by another case or unasked for; a file's answer read as a plugin's rows, and what is none; each way a row or a title is left out, said as that way, also of an answer that is none |
| `internal/web` | the doors, the guards, the cookie, the limits on a real connection, the contract; both ways on one port, the key shown at every connection and nobody's while there is none, a device refused over plain HTTP, a silent connection that holds up nobody; where a request came from, by the named proxy's word alone; what is answered outside the home and what is not; a flood of askers that leaves the device its answer; a pairing over HTTP; what a device's credential opens and what it does not; what a device asks, against stand-ins: the contract's shapes, a word for a plugin's failure, a reference the device's alone, nothing kept, the page's sentence on a plugin, a plugin's answer past the server's own limits; a play over real connections: its short list and nothing of the plugin's, no sign-in read, its reference looked up each time, its words, two at once, no end while it flows, a device that stops reading or leaves, an end short cut, a taking back or out cutting it, a day's end, nothing kept or logged; a file plugin at the page: pasted, shown with each host it names, approved with the password in that form and no other word, tried and listed with its rows or with what it said, taken out; what is no file said in words with the text still in its box; the form a text arrives in, its own size on two routes and a form's on every other; a file's text and words drawn as text; a try past the server's limits, and one that is ended; a guest let see a file; all of it switched off, and a file under a service plugin's name; the brief at the page, whole and as text; a pasted reply shown as the file in its block; what is wrong with a file as one text to paste back; a folder found by the page's own links and added with the password in that form, no file's name and nothing hidden listed, the list behind the password just given, a folder's name drawn as text and read back from its link as the same folder, removed on a sign-in; the server named at its page with the password; what the page says of each way the server is found or is not, the home page's one line, and a variable's ruling said in its name; how the pages look: the mark and the word as the brand has them, the ways beside the owner's pages and beside no page anybody is shown, colours a reader can tell apart; the first page: what a new server is to do first, what the folders hold and what in them has no id, a device that is paired, a play while it flows and nothing of it after, none of it shown to whoever is not signed in; the profiles and the places as the contract's examples have them, each bad one refused with nothing kept, a guest's device told its own alone, the owner's pages and the log with no title's id; the history as the contract's examples have it, a line with its device's name and never its id, a device taken back named no longer, the owner's pages with how many plays and no line's id; the list and the choices as the contract's examples have them, as many as are told at once inside an app's message, a guest's counted with their places, the owner's pages with how many titles on a list and no title's id or track's name; a first start from an app: where it stands, the word pairing one device and no owner, its tries counted with the page's and given back by the proof, one answer a proof, at home alone, read only as JSON, the word written nowhere; the marks a password manager finds a password's field by |
| `internal/adapters/folders` | a folder's videos, and what is passed over; a link neither walked nor a way out, a `..` and a whole path opening nothing; a FIFO named as a film neither listed nor waited on; a small file whole or not at all; a folder not there, empty or partly unreadable is unread; a folder read to its bounds; the machine's folders listed: folders' names alone, no file, nothing hidden, no link, a name that is not text passed over, to its bounds, a FIFO named as a folder not waited on, a folder the server is not let into said to be none; a folder within another by what the two are on the disk, through a link and in other letters; where a walk begins |
| `internal/adapters/box` | against children that are the tests' own program started again: a file asked for its rows, told the day alone, finding the language and nothing of a system; a file as a module, in each way of exporting `rows`, and a script's way refused in words; what it says as it fails, kept out of the error's own text; nine ways to hang, each ended by the child's clock and each by the server's kill, the other out of reach; a box's memory, three ways under the race detector and three more without it; ten ways to go deep; Go's own stack held in a child; the fetches an ask gets, an address's length, a fetched answer cut, what was fetched never run; a file that replaces the box's own names; four boxes at once; a child given no environment and no descriptor of the server's, nor one the server was itself started with; children that do what a child must not (a frame of no kind or too long, an answer too large, a ninth fetch, silence, a fall); the child's side against a server out of form; each of the interpreter's 21 asks of a system refused |
| `internal/adapters/fetch` | against a host on the loopback behind a name server of the test's own, a proxy named in the environment: one GET, and what the host is told; an address refused asking nobody; every address held where the name leads, by the server's own list; a name that leads elsewhere the next time; a name's addresses each held; no proxy asked; a redirect the answer; a connection each fetch; a packed answer refused; an answer's most, and one without end; an answer cut short, a head too large; the fetch's, the handshake's and the head's times; a certificate for another name, and one nobody vouches for; the hold and the name handed on, asked directly; the build's own authorities where the system has none |
| `internal/linux` | a package written as dpkg writes one, and read by dpkg's own tool where there is one; the program in it the one given; what it says of itself; an image that is what its lists say, read both ways an engine reads one, its server not root; both the same bytes written again; what is no release is neither; the unit's lines, one by one; scripts a shell reads |
| `internal/adapters/tmdb` | against answers in the shapes TMDB's reference gives, through a double of the internet: a title found by its IMDb id with the key in a header and in no address; what is no id asked of nobody; a film's words copied member by member, its name as artwork in the language asked for and never a drawing; a series asked for season by season, and failing whole; what TMDB says held before it leaves; a picture asked of the pictures' host without the key, by a word this package made and no other; what goes wrong one of the domain's sentences, with no byte of TMDB's |
| `internal/adapters/box/qjs` | the module is the release's own, and the made file says which tool made it |
| `internal/adapters/announce` | on a network and in a time of the test's own: a name tried three times and said twice, taken, tried by two at once, met again later, defended, lost without a goodbye to it; each record there is, and no other; what is answered and what is not; another subnet and another port unheard; once a second however often asked; somebody who takes every name; networks that come, go, change and fail; a cable and Wi-Fi of one network; a packet cut at every byte, pointing at itself, counting what is not there, and a fuzz test of the reader; which addresses are a home's; a server the system lets onto the network only later, announced then and saying so once; how it stands while its name is tried, once it has one, under a number, with every name taken, on a network that fails or cannot be opened; a name given while it runs, with a goodbye to the old one; a server that is not announced saying why. On the machine's loopback alone: two sockets share the port and hear each other |
| `cmd/ecran-server` | the program from its start: what it refuses to start on, the word, the owner, a start again; a device paired over a real connection, and still paired after a start; a plugin named, turned on, asked and played from, with the stand-in beside it; the collection's folders it refuses; a film and an episode in a folder, listed and played, nothing of them in the log or the records; a folder and a name given at the pages of the running program, the folder's film played without a start, both there after one; where the system names the home; what it is called, and that a server of its own machine alone is not announced; that the program started with the box's word is a child, with nothing of a server's read; a file plugin pasted, approved, run in a child of the program itself and shown to a paired device, told the server's own sentence for a fetch it was not approved for, with nothing of it in the log; the guide's own file plugin; the switch that takes none; the brief held to the server: its numbers and names the domain's own, its files read and run in a box, its file that works the project's own plugin to the byte; a box that has what the brief says and no more; the project's own plugin run in a box against a made-up answer of the service's form: its rows, the newest first, a row cut at its most, the second host asked each way the first can fail, and both failing said in the server's own sentence |
| `cmd/ecran-stage` | a stage built from the two programs it starts: where it says it is, on this machine alone; the server answering, its owner made and typing a code; its film where the server reads its collection; and the whole ending when whoever started it goes; with no owner made, the word it says, an app paired by it over the server's own routes, and still no owner |

Under the race detector the interpreter is some ninety times slower, so
the ways to fill a box that go through it a step at a time are in a file
built only without it: `go test ./internal/adapters/box` runs them, and
the CI does once.

The budgets of a play are a measurement, not a test, and run apart:
`go test -tags budget -run TestBudgets -v -timeout 15m ./cmd/ecran-server`
builds both programs, runs them, and takes each row of
[docs/spec/play.md](../../../docs/spec/play.md), "What it costs".
