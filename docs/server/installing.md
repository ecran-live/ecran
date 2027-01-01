# Installing the server

The server is installed from one file, and a release has one for each
kind of machine. This page begins where you hold that file, and ends at
a server that is yours and knows your films. On a Mac and on Windows
nothing here is typed into a terminal; on Linux one line is, and for a
container three and a file.

**The releases so far are betas.** A release's files are on
[the repository's releases page](https://github.com/ecran-live/ecran/releases),
with the list that names them and its signature. The same files are
built from this repository by whoever has Go and a terminal
([releases.md](../spec/releases.md) has the two commands). A server can
also be had with none of them, built and started by hand:
[running.md](running.md).

**What plays from it is an app.** Ecran for a Mac is a file of a
release, as the server's are (`ecran-0.1.0-macos.dmg`). The apps for an
Apple TV and for an iPhone and an iPad are in no store, and are built
from this repository ([running.md](running.md#pair-a-device), "Pair a
device"). Without an app, what this page leads to is a server that is
yours and knows your films, seen in its own pages.

## What it takes

- **A computer of your home that is on while somebody watches**, with
  your films in a folder on it or on a drive it reaches.
- **A browser**, on that computer or on another one of your home.
- **The file for that computer.** The names here are those of version
  0.1.0; a release's own version stands in their place.

| The computer | The file | |
|---|---|---|
| A Mac, with either of Apple's processors, macOS 13 or newer | `ecran-server-0.1.0-macos.dmg` | ["On a Mac"](#on-a-mac) |
| Windows, on most PCs | `ecran-server-0.1.0-windows-amd64-setup.exe` | ["On Windows"](#on-windows) |
| Windows, on a PC with an ARM processor | `ecran-server-0.1.0-windows-arm64-setup.exe` | ["On Windows"](#on-windows) |
| Debian, Ubuntu or Raspberry Pi OS, 64-bit | `ecran-server-0.1.0-linux-amd64.deb` or `-arm64.deb` | ["On Linux"](#on-linux) |
| A Linux machine that runs containers | `ecran-server-0.1.0-linux-amd64-image.tar` or `-arm64-image.tar` | ["As a container"](#as-a-container) |

The other files of a release are the server as a bare program, a
system each, for whoever starts it at a terminal
([running.md](running.md)).

## On a Mac

1. **Open the file.** A window shows "Ecran Server" and the
   Applications folder: drag the first onto the second.
2. **Open "Ecran Server"** from Applications. macOS asks, once, whether
   to open an app that was downloaded from the internet: open it.
3. **It has no window.** Its mark is in the menu bar, at the top of the
   screen, among the marks at the right. It starts the server.
4. **Your browser opens** at "Make this server yours", with a long word
   already in its first field. Choose a password of twelve characters
   or more, type it twice, and press "Make this server mine". The
   server is then yours, and that browser is signed in.
5. **macOS asks whether "Ecran Server" may find devices on your local
   network.** Allow it: without that, no device finds the server by
   itself. macOS also says that a login item was added, which is the
   app, set to open when you sign in to the Mac.

Then [name your films' folders](#name-your-films-folders).

- **The browser did not open, or more than ten minutes passed**: in
  the mark's menu choose "Stop the server", then "Start the server".
  A server without an owner writes a new word each time it starts, and
  the page opens with it.
- **The menu says "The server is not running"**: the line under it says
  why, in the server's own words.
- **The menu**: how the server stands; "Open the server's page"; "Stop
  the server" or "Start the server"; "Open at sign-in", which switches
  that; "Show what the server wrote"; "Quit Ecran Server", which stops
  the server too.

What the app does, and what it is kept from doing, is in
[on-a-mac.md](../spec/on-a-mac.md).

## On Windows

**These steps were run on test machines that a job starts and throws
away, and by no person at a PC of their own.** What Windows itself
shows on the way is said from Windows' own pages.

Which of the two files: under Settings, "System", "About", the line
"System type" says "x64-based processor" on most PCs (`amd64`), and
"ARM-based processor" on some (`arm64`).

1. **Open the file.** The setup carries Microsoft's signature. Windows
   may still say "Windows protected your PC" of a program that is new
   to it: "More info", which names the publisher, then "Run anyway".
2. **The setup asks one question**: "Install Ecran Server 0.1.0 for you
   on this PC?" Answer yes. It installs for you alone.
3. **Windows asks whether to allow the app to make changes to your
   device, and names its publisher.** Answer yes: it is for one thing,
   that Windows' firewall lets the devices of your home reach the
   server. Answered no, the install goes on, and devices may not find
   the server until "Let devices reach this server" is chosen in the
   mark's menu.
4. **The setup says that Ecran Server is installed, and where its mark
   is**: in the tray, at the right end of the taskbar, where Windows
   keeps a new mark behind the small arrow. It has no window. It starts
   the server.
5. **Your browser opens** at "Make this server yours", with a long word
   already in its first field. Choose a password of twelve characters
   or more, type it twice, and press "Make this server mine".

Then [name your films' folders](#name-your-films-folders).

- **The browser did not open, or more than ten minutes passed**: in
  the mark's menu choose "Stop the server", then "Start the server",
  for a new word and the page with it.
- **The menu** is the Mac's, with one line more, "Let devices reach
  this server". "Ecran Server" in the Start menu opens the app again
  after it was quit.

What the setup and the app do, and why each part, is in
[on-windows.md](../spec/on-windows.md).

## On Linux

For Debian and what is built on it. Which of the two files:
`dpkg --print-architecture` prints `amd64` or `arm64`.

1. **In a terminal, in the folder the file is in**:

   ```bash
   sudo apt install ./ecran-server-0.1.0-linux-amd64.deb
   ```

   With your own file's name: `arm64` in the place of `amd64` where
   that is the machine's processor. The `./` before the name is
   needed: it tells apt that this is a file.
2. **The install ends with the server's own first words**:

   ```
   This server has no owner yet. To make it yours, open Ecran on a Mac, an iPhone or an iPad, or open the server in a browser, and type this word:
       ABCD-EFGH-2345-6723-ABCD-EFGH-2345-6723
   On this machine, open it at http://localhost:32726/
   The word is taken for 10 minutes. After that, start the server again for a new one.
   (To read this again: sudo journalctl -u ecran-server)
   ```

3. **Open the server in a browser on the machine itself**, at the
   address the words give. At "Make this server yours" type the word
   into its field, "The word from the log", choose a password of
   twelve characters or more, type it twice, and press "Make this
   server mine".

   **Or from Ecran, where you have the app** on a Mac, an iPhone or
   an iPad of your home: choose the server there, type the word at
   "Make this server yours", and choose the password in the server's
   page, which the app shows next. The word and the password cross
   your home's network encrypted
   ([first-start.md](../spec/first-start.md), "From an app").

   **A browser on another computer is not shown that page**: there
   the word and the password would cross your home's network readable.
   It is shown one page that names the ways in.

Then [name your films' folders](#name-your-films-folders).

- **A machine with no screen**, and no Ecran on a Mac, an iPhone or an
  iPad at hand: its own page is brought to another computer through
  SSH. Run this on the other computer, with your own account on the
  machine and the machine's address:

  ```
  ssh -L 32726:localhost:32726 you@192.0.2.10
  ```

  Leave it open, and open `http://localhost:32726/` in that computer's
  browser: it is then the machine's own page, reached through SSH, and
  what you type crosses the network inside it. Nobody followed this
  line.
- **The words again**: `sudo journalctl -u ecran-server`. Each line
  stands there behind its date and the service's name, among the
  service's other lines, the newest last.
- **A new word**, when ten minutes are over:
  `sudo systemctl restart ecran-server`, and the words again. The
  older word is still written there, above the new one: the last one
  is the one that is taken.
- **Where the first start names more than one address for another
  machine**, the machine has networks of its own beside your home's,
  as one that runs containers has: the address to open is the one your
  router gave the machine.
- **The server runs as an account of its own**, which reads what
  everybody on the machine may read. Films in a home that is closed to
  others are opened to it with two lines
  ([on-linux.md](../spec/on-linux.md), "The films, and the account that
  reads them").

The server is started now and with the machine, as a service. What the
package brings, and what the service is kept from, is in
[on-linux.md](../spec/on-linux.md); a system that takes no `.deb` is
given the same by hand there.

## As a container

On a Linux machine with Docker and its Compose. **On a Mac or on
Windows a container runs inside a machine of the engine's own, and no
device finds a server there**: use the app. Which of the two files:
`uname -m` prints `x86_64` (`amd64`) or `aarch64` (`arm64`). Where
Docker on the machine takes its commands from root alone, each `docker`
line here has `sudo` before it.

1. **Load the image**, in the folder the file is in:

   ```bash
   docker load -i ecran-server-0.1.0-linux-amd64-image.tar
   ```

   With your own file's name: `arm64` in the place of `amd64` where
   that is the machine's processor. The image is then
   `ecran-server:0.1.0`.
2. **Save this as `compose.yaml`**, in a folder of its own, with the
   folder of your films in place of `/the/folder/of/your/films`:

   ```yaml
   services:
     ecran:
       image: ecran-server:0.1.0
       network_mode: host                   # the machine's own network: see below
       restart: unless-stopped              # with the machine, and after a fall
       read_only: true                      # nothing of the image is written
       cap_drop: [ALL]
       security_opt: ["no-new-privileges:true"]
       volumes:
         - records:/records                 # the records, kept when the container goes
         - /the/folder/of/your/films:/films:ro
         - /etc/localtime:/etc/localtime:ro # the machine's clock
   volumes:
     records:
   ```

3. **Start it, and read its first words**, in that folder:

   ```bash
   docker compose up -d
   docker compose logs
   ```

   They begin "This server has no owner yet", each line behind the
   container's name, and say the word, the addresses to open the
   server at, and for how long the word is taken.
4. **Open the server in a browser on the machine itself**, at the
   address the words name; or from Ecran on a Mac, an iPhone or an
   iPad of your home, as under [On Linux](#on-linux). At "Make this
   server yours" type the word into its field, "The word from the
   log", choose a password of twelve characters or more, type it
   twice, and press "Make this server mine". A browser on another
   computer is not shown that page: the line of SSH under
   [On Linux](#on-linux) brings the machine's own page to it here too.

Then [name your films' folders](#name-your-films-folders). **The list
of folders there is the container's own**, and not the machine's: your
films are at `/films`, under `/`.

- **A new word**, when ten minutes are over: `docker compose restart`,
  and `docker compose logs` again. The older word is still written
  there, above the new one: the last one is the one that is taken.
- **The films have to be readable by everybody on the machine**, as a
  folder made for sharing is, or by the number 65532, which is what
  the server runs as there. A folder that only its owner reads is
  refused at the page.
- **A second folder, as one for your series, is a second line** under
  `volumes:`, as `- /the/folder/of/your/series:/series:ro`. It is then
  `/series` at the page, once the container is made anew:
  `docker compose up -d`.
- **Every `docker compose` line of this page is run in the folder
  `compose.yaml` is in.**
- **Leave `network_mode: host` as it is.** On a network of the engine's
  own the server cannot tell your home from everywhere else, and is
  found by no device ([on-linux.md](../spec/on-linux.md), "The
  machine's own network, and why").

## Name your films' folders

On the server's page, signed in, open "Collection", then "Add a
folder". The page lists where to begin on the machine the server runs
on (your home folder where it has one, the drives, and everything on
the machine): go into the folders from there until you stand in the
folder your films are in. The
field under the list then holds that folder's path. Type your password
under it, and press "Add it to the collection". The folder is read at
once. The same again for your series.

- **Each film and each series is told to the server once, by its IMDb
  id**, in its name or at the page: a film whose name carries none
  stands under "Without an id", with a field for it
  ([running.md](running.md#name-the-collections-folders), "Name the
  collection's folders", has both ways).
- **On a Mac the system may ask** whether Ecran Server may read a
  folder in Downloads, Documents or the Desktop, or on a drive: the
  folder is added only if the answer is yes.
- **On Linux, as a package**, the server goes into the folders its
  account may read ("On Linux", above). A home that is closed to
  others is listed by its name and not gone into. Once it is opened to
  the account, a folder in it is added by its whole path, typed into
  the field under the list: `/home/you/Films`.

## What comes next

Each is done at the server's page, and is in [running.md](running.md)
under the name given here:

- **"Pair a device"**: an app shows a code, and you type it at the
  page.
- **"Being found"**: the page "This server" says whether devices find
  the server now, and where they do not, why. The server's name is
  given there too.
- **"Let a guest in"**, at your home.
- **"Add a file plugin"**: rows for a device's first screen, from one
  file you paste.

## It starts by itself

| | Starts | Ends |
|---|---|---|
| On a Mac, on Windows | when you sign in to the machine | when you quit the app, sign out, or the machine sleeps |
| On Linux, as a package | with the machine, before anybody signs in | with the machine |
| As a container | with the machine, once Docker starts | with the machine |

- **A machine that sleeps takes the server with it**: what plays
  stops, and no device finds the server. Keep it awake while somebody
  watches (its system's settings for power say when it sleeps).
- **Give the machine an address that stays**, in your router: a device
  keeps the address it was paired at
  ([running.md](running.md#keeping-it-running), "Keeping it running").
- **A start loses nothing**: the owner, the devices, the guests, the
  folders and the name are in the server's records. Your sign-in in a
  browser ends with the server, and is typed again.

## What an installed server is not told

Some of what a server can do, it is told by a variable as it starts
([configuration.md](configuration.md)): a name it is reached by from
outside your home, which a guest's link needs; a service plugin; a
port of its own.

| | A variable is given |
|---|---|
| On a Mac, on Windows | **nowhere**: the app tells the server where its records are, and nothing else. |
| On Linux, as a package | in a file of the machine's owner, and the service is started again ([on-linux.md](../spec/on-linux.md), "The service", has the lines) |
| As a container | in `compose.yaml`, and the container is made anew (below) |

In `compose.yaml` a variable stands under the service, beside its
`image:` line, its value in quotes:

```yaml
services:
  ecran:
    environment:
      ECRAN_NAME: "Ecran upstairs"
```

Then `docker compose up -d` in that folder, which makes the container
anew from the file, and ends your sign-in in a browser as every start
does. `docker compose restart` does not take the variable: it starts
the old container again, as it was told before.

So a server installed by the Mac's app or by the Windows setup plays to
the devices of its home, and does not yet do what
["From outside the home"](running.md#from-outside-the-home) and
["Run a plugin beside it"](running.md#run-a-plugin-beside-it) describe.
For those the server is started at a terminal, as
[running.md](running.md) has it.

## A newer version

A server that is a release asks the project's update feed once a day
whether a newer version is out, and says so: on its page, under "This
server", and in the mark's menu on a Mac and on Windows. **It installs
nothing by itself, unless you switch that on** (below). The feed is told nothing of the server
([what it sees](the-update-feed.md)).

**On Windows the server has the newer setup ready**: it fetches it
from the update feed once it tells you of the version, holds it to the
project's signed list, and the mark's menu and the page "This server"
then have "Install version … and restart". Nothing is installed until
you choose that. "Fetch a newer version by itself", on that page,
switches the fetching off. **Nobody has seen a server of a release
fetch a newer release from the feed and install it**: each part was
tried apart ([releases.md](../spec/releases.md), "What this does not
answer").

**On a Mac the same, where Ecran Server is in a folder you can
change**, which Applications is for an administrator: the server
fetches the newer image, and the mark's menu and the page "This server"
have "Install version … and restart". Before the newer app takes the
old one's place, macOS is asked whether the team that signed the one
you run signed it. Opened from its image, or in a folder you cannot
change, the page says that the newer version is installed by hand.
**Nobody has seen Ecran Server put a newer version in its own place on
a Mac**: each part was tried apart
([on-a-mac.md](../spec/on-a-mac.md), "What this does not answer").

**"Install a newer version by itself"**, on the page "This server"
where the mark's menu can install one, is not ticked. Ticked, the
server has a newer version installed once it is fetched and no device
has played from the server for 30 minutes; a film that is paused counts
for about a minute. Each version is tried once so, and the page says
afterwards that the server installed itself, and when. **Nobody has
seen a server of a release install a newer release by itself**: its
parts were tried apart ([releases.md](../spec/releases.md), "A newer
version, installed by itself").

**A server built from this repository with no version asks nobody**: it
says it is version `0.0.0`, which is no release's, and has no version to
hold an answer's against. Its page says so, under "This server": that
it is no release of the project's.

| | The newer version is installed |
|---|---|
| On a Mac | "Install version … and restart", in the mark's menu or on the page "This server", once the server says the newer version is fetched; or quit Ecran Server, drag the newer app onto Applications in place of the old, open it, as before |
| On Windows | "Install version … and restart", in the mark's menu or on the page "This server", once the server says the newer version is fetched; or open the newer setup, as before |
| On Linux, as a package | the same line, with the newer file |
| As a container | load the newer image with the line that loaded the first, write its version into `compose.yaml`, `docker compose up -d` |

The records are kept through each: the server is who it was. **Each
starts the server again**: what plays stops, and your sign-in in a
browser is typed again. On Linux apt says nothing of the server as it
ends. The older image of a container stays on the machine until it is
removed: `docker image rm ecran-server:0.1.0`, with the older version
in the place of `0.1.0`.

## Taking it away

| | The server is taken away | The records |
|---|---|---|
| On a Mac | quit Ecran Server, and put the app in the Trash | stay, in `~/Library/Application Support/Ecran Server` |
| On Windows | Settings, "Apps", "Installed apps", "Ecran Server", "Uninstall" | stay, in `%LOCALAPPDATA%\Ecran Server` |
| On Linux, as a package | `sudo apt remove ecran-server` | stay, in `/var/lib/ecran-server`; `sudo apt purge ecran-server` takes them too |
| As a container | `docker compose down` | stay, in the volume; `docker compose down --volumes` takes them too |

A server installed again over its records finds its owner, its devices
and its folders. What the records hold is in [records.md](records.md).

- **On Linux, three things of yours stay after a purge too**: the
  service's account, a file of variables you wrote
  (`/etc/systemd/system/ecran-server.service.d`), and what you opened
  of a home to the account. A server installed later is told the
  variables in that file again.
- **A container's image stays**, and `compose.yaml`:
  `docker image ls ecran-server` lists the versions that are there,
  and `docker image rm ecran-server:0.1.0` takes one away, with its
  version in the place of `0.1.0`.
- **On Linux apt asks before it removes**: answer yes. A package
  installed again over records that stayed says no first words: the
  server has its owner.

## Whether a file is the project's

A release comes with a list of its files, each with its size and its
SHA-256, and the list with a signature of the project's key. A file
whose hash is in a list that is held to the key is the project's, and
is the source built as anybody can build it again
([releases.md](../spec/releases.md) has how each is shown, with tools a
machine has already). Apple's own word on the Mac's image, and
Windows' on a setup, say other things, and are beside it.

## What was run, and what was not

The files behind this page were a release built from this repository,
as its script builds one.

- **On Linux, as a package**: followed from this page alone, by a
  reader who had not written it, on Debian 12 on an ARM processor: the
  install and its words, a new word, the folders, a closed home opened
  to the server, a variable given to the service, a newer version over
  an older, the removal, an install over the records that stayed, the
  purge. The machine was a container that runs systemd. The project's
  tests install the same package on Ubuntu, on the other processor.
- **As a container**: followed the same way, with Docker's engine
  inside a Mac, on an ARM processor: the load, the file, the words, a
  new word, the films, two variables, a newer version, and taking it
  away with the records and without. The project's tests load and run
  the other processor's image on Linux itself.
- **On a Mac**: the app was opened and its steps walked by a person at
  one Mac, from an image that Apple had not notarized, before this
  page was written. Nobody followed that section of the page; and
  nobody opened an image that was downloaded, which is where macOS
  asks its first question.
- **On Windows**: the setup was installed, started, installed over
  itself and taken away on test machines, a processor each, and by no
  person. Nobody followed that section.
- **The line of SSH for a machine with no screen**: followed by
  nobody. It is SSH's own way of reaching a machine's port from
  another, and the server then sees a browser on its own machine.
- **Making a server yours from Ecran**: followed by nobody, and no
  hand typed a word into an app. The project's tests prove a word to a
  server left at its first start, as an app does, and are handed its
  page.
- **Seen by nobody on any system**: a device finding an installed
  server on a home's network; a second computer opening it; a machine
  started again, to see the server come back by itself; a release that
  was downloaded, since none is out.
