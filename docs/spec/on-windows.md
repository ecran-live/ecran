# On Windows

How the server is installed on a Windows machine without a terminal,
what the app that comes with it does, and what it is kept from doing.

**All of this was run on machines that a job starts and throws away, a
processor each, and by no person at a machine of their own.** What a
person sees of it that no job sees is said here from Windows' own pages,
and is listed at the end as not seen.

```
 one file a processor:  ecran-server-0.1.0-windows-amd64-setup.exe
     │  opened
     ▼
 one question:  "Install Ecran Server 0.1.0 for you on this PC?"
     │  itself and the server into its person's own folder of programs
     │  a line in the Start menu and in Windows' list of what is installed
     │  an administrator asked once, for one thing: the firewall's rule
     ▼
 "Ecran Server": a mark in the tray, no window
     │  starts the server that is beside it, and reads what the server writes
     ├─ a first start's word ──▶ the browser, at localhost, with the word
     │                           in the address: "Make this server yours",
     │                           the word in its field
     ├─ "listens"            ──▶ the menu: The server is running
     ├─ a newer version      ──▶ the menu: Version 0.2.0 is out
     ├─ its setup, fetched   ──▶ the menu: Install version 0.2.0 and restart
     └─ why it did not start ──▶ the menu, in the server's own words
 at sign-in it opens again; quit, and the server is stopped
 taken away from Windows' own list: the programs go, the records stay
```

## What is feared

- **A first start's word where somebody else reads it**: in a file, in
  a log, in a list of what runs.
- **An app that widens the server**: one that holds the owner's
  password or a sign-in, or tells the server something its owner did
  not.
- **A browser sent somewhere by what the server wrote.**
- **A setup that takes more of the machine than it says**: one that
  installs for everybody, leaves something that runs as the system, or
  takes away what is not its own.
- **A program run as an administrator on somebody else's word.**
- **A newer version that is not the project's, or an older one,
  installed by the app** on a line that something made up.
- **A server that no device finds, with nothing to say why.** Windows'
  firewall writes a rule against a program the first time it listens,
  before anybody answered its question, and the rule stays.
- **Two servers on one set of records**, or a server that runs on with
  nothing left to stop it.
- **A file that is not the project's, or not the source, taken for
  it.**

## What a release has for Windows

For each processor (`amd64`, `arm64`) two files:

- **The program**, `ecran-server-<version>-windows-<processor>.exe`: the
  server as a terminal runs it ([running.md](../server/running.md)).
- **The setup**, `ecran-server-<version>-windows-<processor>-setup.exe`:
  the app that starts the server, which installs itself. **The program
  above is inside it, byte for byte.**

The setup is one program with two lives. Opened from the folder it is
installed into, it is the app in the tray. Opened from anywhere else,
it is the setup.

## What the setup does

1. **It asks one question**: whether to install Ecran Server for the
   person who opened it. There is nothing else to choose: the folders
   and the name are said at the server's page
   ([collection.md](collection.md), [finding.md](finding.md)).
2. **It ends an Ecran Server that runs**, and its server with it:
   Windows writes over no program that runs.
3. **It copies itself and writes the server out**, into
   `%LOCALAPPDATA%\Programs\Ecran Server`, and makes the records'
   folder, `%LOCALAPPDATA%\Ecran Server\records`. The server makes no
   folder itself ([first-start.md](first-start.md)).
4. **It writes the app into Windows' list of what is installed, into
   the Start menu, and to be opened at sign-in**: each in its person's
   own half of the registry and own folders. Nothing is written that is
   anybody else's, and for none of it is an administrator asked.
5. **It asks an administrator once, for one thing**: that Windows'
   firewall lets the devices of the home reach the server. This is
   done before the server first listens (below, "The firewall").
6. **It says where the app's mark is**, since Windows keeps a new mark
   behind the small arrow of the tray, and starts the app.

**A newer version is the newer setup, opened**, by its person or by the
app itself once the server fetched it (below, "A newer version"): it
installs over the older one, with the records as they were. No administrator is asked
again where the firewall's rule was let be added, and whoever switched
opening at sign-in off still has it off.

**It is taken away from Windows' own list of what is installed**
("Installed apps", then "Uninstall"), which runs the app with one
word. The app that runs is ended, its lines in the registry, in the
Start menu and at sign-in are taken out, an administrator is asked once
more where a rule of the firewall's was added, and the two programs are
removed. **The records stay**, in `%LOCALAPPDATA%\Ecran Server`: a
server installed again finds its owner.

## What the app does

1. **It starts the server as its own child**, with no window, told
   three things: where the records are (`ECRAN_DATA_DIR`), the home its
   owner's list of folders begins at (`USERPROFILE`), and that a setup
   installs a newer version here (`ECRAN_INSTALLED_BY=setup`), so that
   the server fetches one. Nothing the app
   was itself started with is handed on. (Go gives every child on
   Windows one variable more, the system's own folder, without which a
   program there reaches no network; and on some processors Windows
   itself tells every program which processor it runs on.)
2. **It reads what the server writes**, from a pipe, a line at a time.
3. **A first start's word goes to the browser and nowhere else.** The
   app takes the word from the lines that carry it, opens
   `http://localhost:32726/?word=…` in the person's browser, and has the
   word no more.
4. **It says how the server stands** in its menu: starting, running,
   stopped, or not running and why, in the server's own last words; and
   that a newer version is out, or one that mends a fault of security
   in the one that runs, where the server said so.
5. **It opens at sign-in**, and its menu switches that.
6. **Quit ends the server**: asked first, and ended where it is still
   there ten seconds later. So does a sign-out.
7. **It keeps what the server wrote since its last start** in
   `%LOCALAPPDATA%\Ecran Server\server.log`, for its person to read: the
   app has no window. Not the word; at most 1 MiB.
8. **"Let devices reach this server"** asks an administrator for the
   firewall's rule again, where none let it be added.
9. **It installs a newer version that the server fetched**: from its
   menu, "Install version … and restart", asked once more since an
   install cuts what plays; and on its owner's press at the server's
   page, which the server passes on (below, "A newer version"). The
   server says that same line by itself where its owner switched on
   "Install a newer version by itself" and no device has played for 30
   minutes ([releases.md](releases.md), "A newer version, installed by
   itself"): the app reads one sentence, and does not know who said it.

## A newer version

The server fetches the setup of a newer version and holds it to the
project's signed list ([releases.md](releases.md), "A newer version,
fetched"); the app installs it. Neither does the other's part.

```
 the server                                   the app
   fetches the setup, holds it to its line
   of the signed list, keeps it in
   records\updates
   "version 0.2.0 of the server is fetched,  ──▶ the menu: Install
    and can be installed; …"                     version 0.2.0 and restart
   the owner's press at the page:
   "version 0.2.0 of the server is to be     ──▶ the same, with nobody
    installed now; …"                            asked again
                                                  │
        the setup, started with the word `install`, outside the app's job
        ends the app and its server, writes both anew, starts the app
```

- **The server fetches and holds, since it reads a list's signature and
  the app does not.** The app is a module that requires no other and
  holds no code for a signature: what it installs rests on the server
  having held the file to the list.
- **Of what the server said, the app takes a version and nothing
  else.** The file it runs is in the folder the app itself named for
  the records, under the name the app writes from that version and the
  processor it runs on. No path, and no name, comes from a line.
- **Only a version newer than the app's own.** A line that names the
  app's own version, an older one, or what is no version, installs
  nothing: nothing the server says takes a machine back to an older
  release.
- **The owner's word at the page is taken only of the version the
  server said it fetched, since the app started it.**
- **Asked once, by whoever was told what it ends**: the menu's line
  asks before it installs, since an install stops the server and cuts
  what plays; the page said so before its button was pressed, and the
  app then asks nobody.
- **The setup is started outside the app's job.** Everything the app
  starts ends with the app (above); the setup ends the app, and has to
  go on. The job lets a program out where whoever starts it says so,
  and the app says so of the setup alone: the server is started within.
- **It installs as the setup does with nobody to ask** (`install`): no
  window, no question, no administrator where the firewall's rule was
  let be added before.
- **The server that starts then is that version, and takes the setup
  away.**

## Why each part

- **For its person, and no service.** Windows can start a program
  before anybody signs in, as a service, and such a program is somebody
  else: it never sees a drive its person mapped to a letter, it asks a
  machine that shares films as the computer and not as the person, and
  under an account of its own it reads no folder until each is granted
  by hand. A server that reads films is where films are, which is its
  person's. What that costs is said below: nothing runs before a
  sign-in.
- **The app beside the server, and not one program.** A program built
  for a terminal opens a black window when it is opened by a
  double-click, at every sign-in. One built without a console writes
  nothing to a terminal, so whoever runs the server there, as the guide
  has it, would see no line of it and no first start's word. So the
  server stays the program a terminal runs, the very one a release's
  list names, and the app is a second one.
- **The server is ended with the app, however the app ends.** The app
  puts itself into a job that Windows ends whole when the app is over.
  An app that was ended by force leaves no server behind, which a second
  one would be refused beside.
- **Asked to end as a terminal asks.** A program on Windows is asked to
  end through a console. The server is started with one nobody sees, in
  a group of its own, and the app borrows that console for the moment
  it sends what Ctrl+Break sends. The server then ends as it ends at a
  terminal: it says goodbye to the home's network and closes its
  records.
- **The word in a pipe.** Whoever can read the pipe started the server.
  A file can be read later, by anything that runs as the same person.
- **The word in the address.** The app cannot type into a browser. An
  address with a query is what a browser is handed; the page takes it
  as what stands in a field and as nothing else, tries no word that
  came so, and writes only what could be a word into the page
  ([first-start.md](first-start.md)). **Where the browser was not
  running, Windows starts it with the address, and the word then stands
  on the browser's own command line**, which a program that runs as the
  same person can read, and an administrator; and it is in the
  browser's history afterwards. The word is taken once, for ten
  minutes, by a server that had no owner.
- **Only `localhost` is opened.** The one address the app takes from
  the server's lines is the one the server writes for its own machine,
  and it is held to `http://localhost:<a port>/` exactly. Every other
  thing the app opens is that address with a path of the app's own, or
  the file of the server's lines.
- **What a line means is held strictly, and means little.** A line is
  the server's sentence whole or it is nothing. The most a made-up line
  can do is put a sentence into the menu.
- **No password, no cookie, no request.** The app asks the server
  nothing: it knows that the server runs from the line that says it
  listens.
- **One app at a time.** A second one that is opened ends itself before
  it looks.
- **As an administrator the app does one thing, and takes no word for
  it.** It is started again with one word, and Windows asks. What it
  then tells the firewall names the server that stands beside that very
  program, and nothing it was handed; the tool it tells it with is
  Windows' own, found by Windows' own word for its folder and by no
  variable; and it writes nothing else, the registry least of all,
  since an administrator who answers for somebody else is another
  person.
- **An uninstall removes its two programs, and the folder when it is
  empty.** A program cannot remove the file it runs from, so the last
  step is left to Windows' own shell, as one line: the two files by
  their names, and the folder without what is in it. No line of it
  removes a folder with its contents. A folder whose name the shell
  would read as more than a name is given to no shell, and the two
  files then stay.
- **No module.** The app is Go's standard library, with Windows' own
  calls written by hand; each of Windows' libraries it names is one
  Windows loads from its own folder whatever stands beside the program.
  A test holds its file of modules to naming none.
- **Never an administrator by itself.** Windows may take a program
  whose name holds "setup" for one that wants an administrator's
  rights. The app says, in the words Windows reads of a program, that
  it runs as whoever opened it.
- **One file of the server's sentences.** The lines the app reads are
  files beside the server's code
  (`apps/server/core/cmd/ecran-server/testdata/said`). The server's tests
  hold each to what the server writes, and the app's tests read the
  same files: a sentence cannot change on one side alone.

## The firewall

Windows' firewall lets nothing in to a program it has no rule for. The
first time such a program listens, Windows asks its person, in a window
that names the program by its file ("ecran-server", "Publisher:
Unknown"), **and writes a rule against the program at once, before the
answer**. The rule stays where the answer is no, where the window is
closed, and where the person is no administrator; it stays after the
program is gone; and a rule against wins over a rule that allows. A
server so ruled against is found by no device, and can itself not tell
([finding.md](finding.md)).

**So the rule is there before the server first listens.** The setup
asks an administrator, once, and the app as an administrator:

1. **takes out every rule that names the server's program**, which are
   the rules Windows wrote against it and a rule of an older install;
2. **adds one**: what comes in for the server's program, on every kind
   of network, **from the local subnet and from nowhere further**.

With that rule Windows asks nothing and writes no rule of its own.

- **Every kind of network**, because Windows calls a network it has not
  seen before Public, a home's too: a rule for the networks it calls
  Private would do nothing in most homes, and nothing would say so.
- **The local subnet alone**, because that is the home. What comes
  from further comes through the proxy its operator named, which is on
  the home's network or on the machine ([outside.md](outside.md)).
- **The program, and no port**: a port that is open is open to
  whatever listens on it.

**Where no administrator lets it**, the install goes on and says so,
and Windows' own window comes with the server's first listen. "Let
devices reach this server", in the app's menu, asks again, and takes
Windows' rules against the server out with it.

## Windows' own questions

| Shown | When | What it is |
|---|---|---|
| "Windows protected your PC" | the setup is opened after it was downloaded, where Windows has seen that program on few machines | A release's setup carries Microsoft's signature, and Windows may still say this of a program that is new to it: "More info", which names the publisher, then "Run anyway", runs it. Of a setup that is no release's, which nobody signed, it says so always, and a machine set to run only what Windows knows refuses that one. |
| "Do you want to allow this app to make changes to your device?", with its publisher | as the setup installs, and as it is taken away | The one thing the app does as an administrator: the firewall's rule. Of a release's setup Windows names the publisher its signature was made for; of one nobody signed, "unknown publisher". Answered no, the install goes on. |
| "Do you want to allow public and private networks to access this app?" | the server first listens, and only where no rule was added | Windows' firewall, about "ecran-server". "Allow" lets devices in; anything else leaves the rule against it. |

## The setup and the release's list

The setups are lines of a release's list, as the programs are
([releases.md](releases.md)). **A setup is a Go program as the server
is**, of a module beside the server's
([`apps/server/windows`](../../apps/server/windows)), built by the
release's script the same way with the same Go: so any machine that
builds the commit over the same program for Windows writes the same
setup, byte for byte.

**The app's picture and its own words are written by a program of this
repository's own** (`cmd/make-resource` there), from the brand's
numbers, into the file Go's linker takes them from. The file is kept,
and a test holds it equal to what the program writes: no tool of
anybody's stands behind what a setup holds.

**A release's four files for Windows carry Microsoft's signature**:
the two programs and the two setups. Windows' own gate asks for one,
and says whose it is. It is beside the list's signature and never in
its place: that a setup is the project's is what the list says, as of
every file of a release. Anybody holds a setup, and the server it
installed, to a release's list:

```powershell
Get-FileHash ecran-server-0.1.0-windows-amd64-setup.exe   # and look for the hash in the list
Get-FileHash "$env:LOCALAPPDATA\Programs\Ecran Server\ecran-server.exe"   # the list's own program for the processor
```

**A signature is put on after the build, in this order**: the two
programs are signed; the two setups are built over them as they are
signed (`tools/release.sh setups`), since a setup holds the program it
installs and the program installed is the list's own; the setups are
signed. Every signature carries a time from Microsoft's clock, and
Windows' own word is read back of each file (`tools/signed.ps1`).

**A signed file is still held to the source.** A signature changes a
file, so a signed program's hash is nobody's who builds the commit. What
a signature may write is set down by its format, and is three things:
a table of certificates after the program's last byte, that byte
brought to a multiple of eight by noughts first; the eight bytes of the
program's head that say where the table is; the four that are the
file's checksum.
[`cmd/same-but-signed`](../../apps/server/windows/cmd/same-but-signed)
holds that a signed file differs from the built one in those alone,
with the standard library and on any system:

```bash
go run ./cmd/same-but-signed <the signed file> <the file that was built>      # in apps/server/windows
```

The release's run holds each of the four so before the list is written,
and `tools/release.sh same` does it for anybody, out of the folder a
release's files were downloaded into: a program to the one built there,
a setup to the one built there over the release's signed program. **It
judges nothing of the signature itself**: whose it is, and whether it
holds, is Windows' to say.

`tools/installed.ps1`, which the CI runs on a machine it throws away,
a processor each, installs a setup out of a release built there, has
the app install it once more on a stand-in's word for the server's, and
holds each step of this page to what Windows then says: of a setup
nobody signed, that nobody did, and in a release's run
(`tools/installed.ps1 <a folder> signed`) that Windows takes the
signature on the setup it installs.

## What this does not answer

- **Nothing starts the server before somebody signs in**, and it is
  ended when they sign out. A machine that restarts and waits at its
  sign-in screen runs no server.
- **A person who is no administrator, with none at hand**, installs a
  server that Windows rules against at its first listen: no device
  finds it until an administrator lets the rule be added, from the
  app's menu.
- **On a network that is not the home's the local subnet is somebody
  else's**: whoever is on it reaches the server's port, as on any
  machine that carries a server about. The owner's pages are behind the
  password there, and a first start behind its word.
- **The word is on the browser's command line and in its history**
  (above).
- **A server that ends by itself stays ended** until it is started from
  the menu, or the app is opened again.
- **A newer version is not installed by itself, unless the server's
  owner switched that on at its page**: the server has it ready, and
  its owner chooses "Install version … and restart", or opens the newer
  setup. Switched on, the server says the word once nothing has played
  for 30 minutes, and **between the feed and what is installed then is
  the list's signature alone**: the app reads no signature
  ([releases.md](releases.md), "What this does not answer"). A server
  that is stopped fetches nothing.
- **A setup changed where it waits.** The server read its bytes anew at
  its start, and at its owner's press at the page; the app reads none
  before it runs it. Whoever can write into the records' folder runs as
  the same person, and can write over the two installed programs as
  well.
- **A server that says what it should not.** The app installs what the
  server says is fetched: a server that was taken over has its person's
  rights already, and the most it gains by a line is a setup run from
  the records' folder, of a newer version by its name.
- **Windows' own word on the setup is not asked for by the app.** A
  release's setup carries Microsoft's signature, and the app does not
  read it: that the file is the project's is what the list says.
- **The records, and the server's lines, stay when the app is taken
  away.** They are removed by hand, with their folder.
- **A second person of the same machine** who installs the app has a
  server of their own, on their own records, and the port is the first
  one's.
- **The numbers of a version that Windows reads in the app's file are
  noughts**: the file's own words are the same for every release. The
  version is in Windows' list of what is installed, and in the setup's
  name.
- **Only two processors, and Windows as Go still builds for it**: a
  32-bit Windows has no program.
- **Seen by a job through a stand-in, and by no server of a release**:
  the app installing on the server's word. `tools/installed.ps1` puts a
  stand-in in the server's place
  ([`cmd/server-standin`](../../apps/server/windows/cmd/server-standin)),
  which says the server's two lines of a version that does not exist,
  with this very release's setup under that version's name: the app
  starts it, is ended by it, and runs again with the release's own
  server. A test of Windows' own calls holds that what is started
  outside the job outlives it. **No server of a release has fetched a
  newer release from the feed and had the app install it where anything
  saw it**, and the menu's line was chosen by no hand.
- **Not seen by any job, and so by nobody**: Windows' warning on a
  downloaded setup, with a signature and without one, and a machine
  that refuses it; the publisher Windows names; the question for an
  administrator, answered yes, answered no, and asked of a person who
  is none; a sign-out and a sign-in; a device of a home finding the
  server through the rule; a drive mapped to a letter and a shared
  folder named at the page; a browser that already runs when the
  address is handed over, and another browser than the one Windows
  comes with; the mark in a tray, chosen by a hand; Windows 10.
