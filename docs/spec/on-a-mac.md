# On a Mac

How the server is installed on a Mac without a terminal, what the app
that comes with it does, and what it is kept from doing.

```
 one disk image, for both processors
     │  dragged to Applications, opened
     ▼
 "Ecran Server": a mark in the menu bar, no window
     │  makes the records' folder, starts the server that is inside it,
     │  and reads what the server writes
     ├─ a first start's word ──▶ the browser, at localhost, with the word
     │                           in the address: "Make this server yours",
     │                           the word in its field
     ├─ "listens"            ──▶ the menu: The server is running
     ├─ a newer version      ──▶ the menu: Version 0.2.0 is out
     ├─ its image, fetched   ──▶ the menu: Install version 0.2.0 and restart
     └─ why it did not start ──▶ the menu, in the server's own words
 at sign-in it opens again; quit, and the server is stopped
```

## What is feared

- **A first start's word where somebody else reads it**: in a file, in
  a log, in a list of what runs.
- **An app that widens the server**: one that holds the owner's
  password or a sign-in, or tells the server something its owner did
  not.
- **A browser sent somewhere by what the server wrote**: the server's
  log names folders, and a folder is named by whoever made it.
- **Two servers on one set of records**, or a server that runs on with
  nothing left to stop it.
- **Questions of the system's that name a program nobody knows**: a
  person asked whether "ecran-server" may find devices on their
  network has no reason to say yes.
- **An image that is not the project's, taken for it.**
- **A program taken for a newer version of the app, and put in its
  place.**

## What comes in the image

`ecran-server-<version>-macos.dmg` holds one app, `Ecran Server.app`,
for both of a Mac's processors. Inside it:

- **The app's own program**, some hundreds of lines of Swift
  ([`apps/server/macos`](../../apps/server/macos)): the menu, and what
  starts the server and reads it.
- **The server, twice**: the release's two macOS programs
  (`ecran-server-<version>-macos-arm64` and `-amd64`), each the very
  program the release's list names, under Apple's signature.

The app, the two servers and the image are signed with a Developer ID,
with the hardened runtime, and notarized; the app and the image each
carry their ticket, so that either opens on a Mac that reaches nobody.
The app asks for no entitlement, and is not sandboxed: the server reads
the folders its owner names, wherever they are.

## What the app does

1. **It makes the records' folder**,
   `~/Library/Application Support/Ecran Server/records`, for its person
   alone. The server makes no folder itself
   ([first-start.md](first-start.md)).
2. **It starts the server as its own child**, told where the records
   are (`ECRAN_DATA_DIR`), the home its owner's list of folders begins
   at (`HOME`), and, where the app is a release's, what installs a newer
   version here (`ECRAN_INSTALLED_BY`: `image` where the app can put a
   newer one in its own place, `hand` where it cannot). Nothing the app
   was itself started with is handed on. Everything else the server is
   told at its page.
3. **It reads what the server writes**, from a pipe, a line at a time.
4. **A first start's word goes to the browser and nowhere else.** The
   app takes the word from the lines that carry it, opens
   `http://localhost:32726/?word=…` in the person's browser, and has the
   word no more. The page shows it in its field; its person chooses a
   password.
5. **It says how the server stands** in its menu: starting, running,
   stopped, or not running and why, in the server's own last words; and
   that a newer version is out, or one that mends a fault of security
   in the one that runs, where the server said so.
6. **It opens at sign-in**: set so the first time it is opened, shown
   and switched in its menu, and under the system's Login Items.
7. **Quit ends the server**: asked first, and ended where it is still
   there ten seconds later.
8. **It keeps what the server wrote since its last start** in
   `~/Library/Logs/Ecran Server/server.log`, for its person to read:
   the app has no window. Not the word; at most 1 MiB.
9. **It installs a newer version that the server fetched**, where it
   can put one in its own place: from its menu, "Install version … and
   restart", which asks once, since what plays is cut; or on the
   server's line that its owner asked for it at the page, which asks
   nobody. The server says that same line by itself where its owner
   switched on "Install a newer version by itself" and no device has
   played for 30 minutes ([releases.md](releases.md), "A newer version,
   installed by itself"): the app reads one sentence, and does not know
   who said it. It opens the image the server kept, by a name it writes
   itself, for reading alone and in no window; copies the app in it
   beside itself; asks the system whether that copy is signed by the
   team that signed the app that runs; and starts the copy's own program
   with the word `install`. Then it quits, which ends the server. The
   newer program waits for that, puts its app in the old one's place,
   and opens what stands there.

## Why each part

- **The server is the app's child, and not a job the system starts.**
  The system has a way to start a program from inside an app's bundle
  by itself, and to keep it running. Run both ways, it is the child
  whose questions carry the app's name: asked as the system's own job,
  the server's question for the home's network named the program
  inside, `ecran-server`. And a job of the system's is told its
  variables and where its output goes by fixed lines inside the signed
  app, which have no word for a person's home: the server would have to
  find its own records and write its own log, and its word would be in
  a file.
- **The word in a pipe.** Whoever can read the pipe started the server.
  A file can be read later, by anything that runs as the same person.
- **The word in the address.** The app cannot type into a browser. An
  address with a query is what a browser is handed; the page takes it
  as what stands in a field and as nothing else, tries no word that
  came so, and writes only what could be a word into the page
  ([first-start.md](first-start.md)). The word is in the browser's
  history afterwards: it is taken once, for ten minutes, by a server
  that had no owner.
- **Only `localhost` is opened.** The one address the app takes from
  the server's lines is the one the server writes for its own machine,
  and it is held to `http://localhost:<a port>/` exactly. Every other
  address the app opens is that one with a path of the app's own.
- **What a line means is held strictly, and means little.** A line is
  the server's sentence whole (its day and time first, where the log
  writes them) or it is nothing. The most a made-up line can do is put
  a sentence into the menu: the app never acts on one but to open the
  server's own page.
- **No password, no cookie, no request.** The app asks the server
  nothing: it knows that the server runs from the line that says it
  listens. What needs the owner is done at the page, by the owner.
- **A server left behind is ended first.** An app that was ended by
  force leaves its server running, and a second server beside it is
  refused by the first one's hold on the records. So before the app
  starts its server it ends whatever still runs from its own server's
  file, and nothing else. One app runs at a time: a second one that is
  opened ends itself before it looks.
- **One file of the server's sentences.** The lines the app reads are
  files beside the server's code
  (`apps/server/core/cmd/ecran-server/testdata/said`). The server's tests
  hold each to what the server writes, and the app's tests read the
  same files: a sentence cannot change on one side alone.

## A newer version

- **Only where the app can put one in its own place**
  (`Install.canReplaceItself`): in a folder its person can change, not
  opened from its image, and not the copy the system runs of an app
  that was never moved by hand. Elsewhere it tells the server `hand`:
  nothing is fetched, the page "This server" says that the newer
  version is installed by hand there, and nobody is asked for a
  password. An app that is no release, or that nobody signed, tells the
  server nothing.
- **Of what the server says, the app takes a version alone**, and only
  one after its own, which it reads whole from its bundle
  (`EcranVersion`): the image it opens is the file it named itself, in
  the folder it named.
- **The server held the image to the signed list; the app holds the app
  in it to Apple's signature.** What the system is asked
  (`Signed.holds`): that it is a Developer ID's app, of the team that
  signed the app that runs, under this app's own identifier, every
  program in it and for each processor. So a list signed with a key
  that was taken puts nothing in the app's place by itself: that takes
  the project's key at Apple too. **The system looks at nothing by
  itself here**: a file that a program fetched carries no mark that
  makes its gate ask.
- **The copy is what is held, and what is started**: held once it
  stands beside the app, and taken away where it is not held.
- **The newer app takes the place itself** (its word `install`): an
  app that runs is not written over. The word moves an app of the app's
  own name, in the folder the newer one stands in, and nothing else. It
  waits a minute for the program that ran to end, and moves nothing
  while that runs; the old app is put back where the newer one could
  not be moved into its place.
- **A release's app is held to the same words as it is signed**
  (`tools/release.sh mac`), so that an app which no older one would
  take is no release's. A test holds the script's words to the app's.

## The system's questions

A Mac asks its person before a program may do some things, once, and
remembers the answer for the app.

| Asked | When | Without it |
|---|---|---|
| To find devices on the local network | at the first start | no device finds the server by itself: "This server", at the page, says so, and the address is typed on a device ([finding.md](finding.md)). The server tries again every ten seconds, so an answer given later is enough |
| A folder in Downloads, Documents or the Desktop, on a drive, on a share | when such a folder is named as the collection's, or walked to in the list | the server is refused the folder, and reads nothing of it |
| A login item was added | told, not asked | |

A folder under Movies is asked about by no question.

## The image and the release's list

`tools/release.sh mac` makes the image, on a Mac, from a release that
was built into a folder. It holds each of the two macOS programs to its
line of the list before it signs it, builds the app from the same
commit, and writes the image's line into the list, which is then signed
([releases.md](releases.md)). **A release's image is made by the CI**,
on a Mac of its host's: Apple's certificate and the notary's credential
are put into a keychain that is made for the run and taken away after
it, and the script is handed that keychain and reads no secret. Beside
them go Apple's two certificates that stand between a Developer ID and
Apple's own, fetched from Apple's address and each held to its hash: a
machine may have neither, and takes no Developer ID without its one. The
notary is asked in two calls, what is sent and the wait for its answer,
each made again where the network dropped: a wait that ended is not a
submission that did.

**The image is a line of a list that no second machine can write.**
Apple's signature carries the moment it was made, and the key that
makes it is the project's alone: the image cannot be built twice to the
same bytes. So:

- **That the image is the project's** is what the list's signature
  says, as of every file of a release.
- **That it is the source** can be held for the bare programs, by
  anybody who builds the commit. Of the image it is not shown: the
  server inside
  differs from the list's own program by Apple's signature and by a few
  bytes at its head that say where the signature is, and nothing here
  compares the two for a stranger; the app's own program is built by
  one machine.

## What this does not answer

- **Nothing starts the server before somebody signs in.** A Mac that
  restarts and waits at its sign-in window runs no server.
- **A server that ends by itself stays ended** until it is started from
  the menu, or the app is opened again.
- **Nobody has seen the app put a newer one in its own place.** Its
  parts are held by the package's tests: the server's two lines, the
  app's place, an image opened and its app copied, an app held or not
  held by its signature, two apps exchanged in a folder. A release's
  run holds the signed app to what an older one asks. The menu's press,
  the app's end and the newer program's start were run by nobody, and
  no release whose app installs was yet followed by a newer one.
- **What the system asks when one app changes another** in the folder
  of applications was not met: the program that moves the app is signed
  by the same team. Not seen.
- **A newer version is installed by hand where the app cannot replace
  itself**: the app is quit, the new one dragged over it, and opened.
  The records are not in the app. An account that is no
  administrator's cannot change `/Applications`, and is asked for no
  password.
- **The records and the lines stay when the app is put in the Trash.**
- **A second person of the same Mac** who opens the app has a server of
  their own, on their own records, and the port is the first one's.
- **The system's firewall**, where it is switched on, may ask whether
  the app takes connections. Not seen here.
