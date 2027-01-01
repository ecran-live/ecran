# Running the server

The server is one program, `ecran-server`, and one folder it keeps its
records in. **This page is the server at a terminal**: built from this
repository, started by hand, and told what it is told in variables. A
server installed from a release's one file, which on a Mac and on
Windows takes no terminal, has a page of its own:
[installing.md](installing.md).

**This page downloads nothing.** What a release has for each system is
on the repository's releases page, and is built from this repository by
a script ([installing.md](installing.md)); the server by itself is
built with one command, below. This page begins at nothing.

**And nothing plays from it without an app.** There is an app for an
Apple TV, one for a Mac and one for an iPhone and an iPad, and none is
in a store: each is built from this repository with Xcode ("Pair a
device", below), and the one for a Mac is a file of a release too.
Without one, what this
page leads to is a server that is yours and knows your films, seen in
its own pages.

## From nothing

What it takes:

- **A computer of your home that is on while somebody watches**: a
  Mac, or one that runs Linux or Windows. A laptop will do for a first
  try ("Keeping it running", below).
- **Go**, which builds the program: any version from 1.21 on, from
  [go.dev/dl](https://go.dev/dl/). The first build fetches, from Go's
  own servers, the version of Go the server is built with and the
  modules it uses.
- **Some 3 GB of memory free while the program is built.** One file
  of the server is a whole interpreter as Go source
  ([what it is for](../spec/file-plugins.md)), and compiling it takes
  Go 2.3 GB. The server, once built, runs in a few tens of megabytes:
  it is the build alone that a small computer cannot do today.
- **This repository**: by `git`, as below, or as an archive from its
  page, unpacked as the folder `source` where the lines below clone
  it.

One folder of yours holds everything: the repository, the program
built from it, and what the program keeps. Here it is `ecran`, in your
home folder.

```bash
mkdir -p ~/ecran/records
cd ~/ecran
git clone https://github.com/ecran-live/ecran.git source
(cd source/apps/server/core && go build -o ~/ecran/ecran-server ./cmd/ecran-server)
```

The first build writes a line for each thing it fetches
(`go: downloading …`); a later one writes nothing. It went well when
it ends without a line that says otherwise, and the program is there:
`~/ecran/ecran-server`. **Every command of this page is run in that
folder** (`cd ~/ecran`), and writes the program as `./ecran-server`.

On Windows, in PowerShell, the same is:

```powershell
mkdir $HOME\ecran\records
cd $HOME\ecran
git clone https://github.com/ecran-live/ecran.git source
cd source\apps\server
go build -o $HOME\ecran\ecran-server.exe .\cmd\ecran-server
cd $HOME\ecran
```

There a variable is set on a line of its own and stays for the window,
as in `$env:ECRAN_DATA_DIR = "$PWD\records"`; the program is then
`.\ecran-server.exe`; and two folders of the collection have `;`
between them. **The lines for Windows are written by PowerShell's own
rules and were not run by hand**; the server's tests run on Windows.

To build it anew once the repository has changed: stop the server,
`(cd source && git pull)`, and the `go build` line again.

## Start it

```bash
cd ~/ecran
ECRAN_DATA_DIR=$PWD/records ./ecran-server
```

**It runs in that window until it is stopped: press Ctrl-C there.**
What the server is told by a variable, it is told when it starts. So
wherever this page gives a line that starts it with something more (a
plugin, a name it is reached by, its folders of films where they are
not named at the page), stop it first, and start it with that line in
place of this one.

- **The records' folder is made by you**, as above. The server does
  not make it, and refuses to start when it is not there. A folder
  that goes missing is nearly always a disk that is not mounted, and a
  server that made an empty folder in its place would be a server
  waiting for a new owner.
- **Any folder will do.** On a machine kept as a server it is where
  such things are kept there, as `/srv/ecran`, made for the account
  the server runs as.
- **Keep the folder to the account the server runs as.** The records
  file in it is written readable by that account alone.
- **One server a folder.** A second one that is pointed at the same
  folder refuses to start.
- It listens on every address of the machine, on port 32726, unless
  `ECRAN_LISTEN` says otherwise
  ([configuration.md](configuration.md)).
- It tells the home's network that it is there, under the name "Ecran"
  ("Being found", below).

## Make it yours

A server that starts without an owner writes a long word, once, where
only whoever started it reads: its own output, which is the terminal,
the service's log, or `docker logs`.

```
This server has no owner yet. To make it yours, open Ecran on a Mac, an iPhone or an iPad, or open the server in a browser, and type this word:

    ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ23-4567

On this machine, open it at http://localhost:32726/

The word is taken for 10 minutes. After that, start the server again for a new one.
```

A dated line follows, which says where the server listens; every
later start writes that line and no address to open, since the server
is where it was.

**On the server's own machine**, open that address in a browser, type
the word and choose a password of twelve characters or more. The
server is then yours, and that browser is signed in.

**Or from Ecran on a Mac, an iPhone or an iPad of your home**: choose
the server, type the word at "Make this server yours", and choose the
password in the server's own page, which the app shows next. The app
is then the server's first device, with no code typed. The word is
proved and never sent, and the page is shown encrypted, held to the
server's key ([first-start.md](../spec/first-start.md), "From an
app"). An Apple TV shows no page, and says that the server is to be
made yours from one of the others.

**A browser on another machine is not shown the page**: the word and
the password would cross your home's network readable. It is shown one
page that says these ways in ("Reaching it at home", below). For a
machine with no screen and no Ecran app at hand,
[installing.md](installing.md) has a line of SSH that brings the
machine's own page to another computer.

- **It names `localhost`, and no address of your home's network**,
  unless you let the pages through in plain HTTP ("Reaching it at
  home", below): then it names the addresses the machine has there
  too. In a container those are the container's own: open the
  machine's.

- The word is taken for ten minutes and ten wrong tries. After either,
  the page says so, and the server is started again for a new word.
- A server that has an owner never writes a word, and takes none.
- **A lost password is not recovered through the page.** Whoever can
  reach the records' folder can stop the server, take the `owner` out
  of `records.json` (or move the file away), and start it again: it
  then has no owner and writes a new word.

## Name the collection's folders

The server plays the films and episodes in the folders you name, by
itself ([collection.md](../spec/collection.md)). On the page, open
"Collection", and there "Add a folder":

1. The page lists the folders of the machine the server runs on:
   your home folder, the drives, and everything on the machine. Go
   into them, a folder at a time, until you stand in the folder your
   films are in: the field under the list then holds that folder's
   path, and the list, which never shows a file, may be empty there.
   Or type a path into the field yourself, whole, from the machine's
   root: `/Users/you/Films`, not `~/Films`.
2. Type your password under it, and press "Add it to the collection".

The folder is read at once, and the page counts the films and series
it knows there: the server is not started again. A file whose name
carries no id is not counted yet, and stands under "Without an id"
(below). Add your series' folder the same way. "Remove", beside a
folder, takes it out of the collection again; nothing in the folder is
touched.

- The list shows folders, never a file. A hidden folder and a link are
  not listed: type the path of one.
- If more than ten minutes passed since you gave your password, the
  page asks for it before it shows the list.
- **On a Mac the system may ask**, on the server's own screen, whether
  the server may read a folder (Downloads, Documents, the Desktop, a
  drive): the folder is added only if the answer is yes.

**Or name them as the server starts**, in a variable, where a server
is set up by its settings and not by hand. Stop the server (Ctrl-C),
and start it with its folders named:

```bash
ECRAN_DATA_DIR=$PWD/records ECRAN_COLLECTION=$HOME/Films:$HOME/Series ./ecran-server
```

Each is a whole path, wherever your films are, with `:` between two.
Where a path has a space in it, the whole value stands in quotes:
`ECRAN_COLLECTION="/Volumes/My Disk/Films:$HOME/Series"`. The server
writes a line for each folder it was named, and is at the address it
was at before (`http://localhost:32726/` on its own machine). Sign in
again there with your password: a sign-in ends with the server.
**While the variable is set, it rules**: the page names no folder, and
says so.

The server reads the folders when it starts, every hour, when one is
added, and when you press "Read the folders again" on the page. It
writes nothing into them, so they may be read-only to the account it
runs as. A folder that holds nothing yet is said to hold nothing: add
it once something is in it, or press "Read the folders again" then.

**Each film and each series is told to the server once, by its IMDb
id** (`tt0063350`: the end of its page's address on IMDb). The server
asks nobody on the internet to find it. There are two ways:

- **On the page, with nothing renamed.** Open "Collection": every film
  whose name carries no id stands there, under the name and year read
  from it, with a link that looks it up; a series stands there once,
  by its folder, with how many episodes it has. Paste the id, or the title's
  address on IMDb, and press "Keep": once for a film, once for a
  whole series. It then leaves that list, its folder's counts go up by
  it, and it stands under "Ids you typed". The server keeps what you typed.
- **In the name**, which takes no typing and goes with the files to
  any server. The IMDb id is read from a file's name, its folder's, or
  an NFO file beside it, as the media servers and the tools that
  rename files write them:

```
Films/Night of the Living Dead (1968) [imdbid-tt0063350]/Night of the Living Dead (1968) - 1080p.mkv
Series/Friends (1994) [imdbid-tt0108778]/Season 01/Friends - S01E02.mkv
```

- Any of the spellings those tools write is taken: `[imdbid-tt0063350]`,
  `{imdb-tt0063350}`, `[imdb=tt0063350]`, or the id alone.
- An NFO in Kodi's form does the same: the one beside a film, named as
  it is, or `movie.nfo` in its folder; `tvshow.nfo` in a series'
  folder. A file that holds only the title's address on IMDb is one.
  The tools that rename and tag files write them when told to.
- An episode is `S01E02` (or `1x02`) in its file's name, below its
  series' folder. A file of two is `S01E02-E03`; specials are season 0.

Hidden files, samples, trailers, a film's extras folders and links are
passed over. A folder that cannot be read when it is read (a drive not
mounted, a share away) keeps what was found before, and the page says
why: nothing is taken off the list until its folder is read again whole.

## Pair a device

**The app is in no store yet**, so this is for whoever has built it
(the end of this section).

Open Ecran on the device and choose the server, or type its address:
the machine's own on your home's network, as the first start wrote it
and as your router lists it (`192.0.2.10`; the port is filled in). The device
shows a code of eight digits. On the server's page, signed in, open
"Devices", then "Pair a device", and type the code. (The server's
pages are opened in an Ecran that is paired already, at "Manage this
server…" in its settings, or in a browser on the server's own machine:
"Reaching it at home", below.) The page names the
device once it is paired; it takes a few seconds, since the device
asks the server every few seconds whether its code was typed.

- **Type only a code you read yourself, on a screen of your own.**
  Whoever's device shows the code you type can play what the server
  has.
- A code that does not match pairs nothing. The device then shows a
  new one.
- "Devices" lists every device with the day it was last used. **Take
  back** a device that is gone or that you do not know: it is refused
  from its next request on, and what it plays stops at once.

Three apps pair: the Apple TV's
([apps/client/apple-tv](../../apps/client/apple-tv/README.md)), the Mac's
([apps/client/mac](../../apps/client/mac/README.md)) and the one for iPhone and iPad
([apps/client/ios](../../apps/client/ios/README.md)). Today each is built from this
repository with Xcode, and for a device, by whoever has an account of
Apple's for developers (each README has how). **Until a device has the
app, the server has nothing to play to**: what can be seen without it
is the server's own pages.

## Keeping it running

**The server runs for as long as the window it was started in is open
and the machine is awake.** Nothing starts a server that was started
as this page has it. What starts one by itself is what a release has
for each system: an app on a Mac and on Windows, which opens when its
person signs in, and on Linux a package's service or a container,
which start with the machine ([installing.md](installing.md)). No
release is out yet. Where this page speaks of a service or a
container, it is one of those, or one of your own making: the
service's own file, which a server built here can be started by today,
is in [on-linux.md](../spec/on-linux.md).

- **A machine that sleeps takes the server with it**: what plays
  stops, and no device finds the server. A laptop is kept awake (its
  system's settings for power, or for the battery, say when it
  sleeps), and open, while somebody watches.
- **Give the machine an address that stays**, in your router (often
  called a reservation). A device keeps the address it was paired at:
  when the machine gets another, the device no longer finds its server
  and is paired again. The router's list of its devices has the
  machine's address, should the first start's lines be gone.
- **A start loses nothing**: the owner, the devices and the guests are
  in the records' folder. The owner's sign-in in a browser ends with
  the server, and is typed again.

## Let a guest in

"Guests", then "Let a guest in": a name, what they see, and their last
day ([guests.md](../spec/guests.md)). Then one of two ways to their first
device, and to each one more:

- **They are at your home**: "Pair a device", type the code their device
  shows, and choose whose device it is.
- **They are elsewhere**: on their page, "Make a link", and send it
  yourself. It is shown once, pairs one device, and is over after seven
  days. It needs a name of the server's with `https://`
  (["From outside the home"](#from-outside-the-home)).

They are shown what you chose and nothing else, play two things at once,
and their lists start no download. **What they play a plugin may fetch.**

- **The last day ends at four the next morning**, by the clock of the
  machine: in a container that is UTC unless the container is told
  otherwise (`TZ`, where its image knows the world's zones; the
  project's own image is handed the machine's clock,
  [on-linux.md](../spec/on-linux.md)). Give
  them another day on their page, and their devices play again.
- **"Take back"** ends a guest with every device of theirs, at once.

Give the server a name they know (on the page, "This server"): the
link's page says whose server it is by that name alone.

## Being found

The server announces itself on the home's network, so that a device can
list it instead of having its address typed
([finding.md](../spec/finding.md)). **On the page, "This server" says
whether devices find it now**, under which name, and where they do not,
why, with the address to type into an app meanwhile (none, where the
server listens on its own machine alone). Its log says the
name too:

```
the server is announced on the home's network as "Ecran"
```

- **Two servers, or a name of your own**: on the page, "This server",
  type the name and your password. The network is told at once.
  Without one the second server on a network is "Ecran (2)". Where a
  server is set up by its settings, `ECRAN_NAME="Ecran upstairs"` as
  it starts does the same, and then rules: the page gives no name.
- **Not at all**: `ECRAN_ANNOUNCE=off`. The address is then typed.
- **In a container it is not found**, since what it says does not leave
  the container's network. Type the machine's address; or, on Linux,
  give the container the machine's own network
  (`network_mode: host` in Docker Compose), which is how a container
  of the server is run for another reason too
  ([on-linux.md](../spec/on-linux.md)). On a Mac or on Windows,
  where containers run in a machine of their own, that does not help.
- **A firewall** has to let in port 5353 over UDP beside the server's
  own port: without it the server is seen when it starts and not found
  after.
- **macOS may ask** whether the server may find devices on the local
  network: it is found only if the answer is yes. It can be changed
  under Privacy & Security, Local Network, in the system's settings.
  Until then "This server" says that macOS has not let it; some ten
  seconds after the answer it is found, without being started again.
- Where the devices are on another subnet, or the Wi-Fi keeps its
  devices apart from each other as a guest network does, it is not
  found: type the address.

## Run a plugin beside it

A service plugin is a program you run beside the server; the server
asks it what there is to play and what to show on a device's first
screen ([plugins.md](../spec/plugins.md)). You name it to the server;
the owner turns it on at the page.

1. **Make a key for it**, in a folder of the plugins' keys, as a file
   named as the plugin, readable by the server's account and the
   plugin's alone:

   ```bash
   mkdir -p keys
   openssl rand -hex 32 > keys/media
   chmod 600 keys/media
   ```

2. **Run the plugin** with the same key, listening where nothing but
   the server reaches it: on the loopback, or in a container on the
   server's network with no port published.
3. **Name it to the server**, and start the server again:

   ```bash
   ECRAN_PLUGINS=media=http://127.0.0.1:32727 ECRAN_PLUGIN_KEYS=$PWD/keys \
     ECRAN_DATA_DIR=$PWD/records ./ecran-server
   ```

4. **Turn it on**: on the server's page, signed in, open "Plugins",
   then "Turn a plugin on". The page asks for the password again, says
   what the plugin says it is and what it answers, and that **a plugin
   is a program on your machine: it can do what any program there can,
   and it is told every title this server's people open.** Turn on only
   a plugin you know.

In Docker Compose, a plugin in its own container is named by the
service's name, and the key is a secret both read:

```yaml
services:
  server:
    environment:
      ECRAN_DATA_DIR: /data
      ECRAN_PLUGINS: media=http://media:7000
      ECRAN_PLUGIN_KEYS: /run/secrets
    secrets: [media]
  media:
    # the plugin's own image; no ports: published
    secrets: [media]
secrets:
  media:
    file: ./keys/media
```

The server reaches a plugin on this machine or the home's network, and
nowhere else; it uses no proxy to reach it and follows no redirect.
**Over the home's network the questions and the key travel in plain
HTTP**: a plugin on the same machine, or in a container on the
server's network, keeps them on the machine.

### The stand-in

`ecran-standin` is a plugin that stands in for a real one: it answers
made-up versions of any title and a row of films out of copyright, and
plays made-up bytes in ranges, the same for the same place every time:
no film, nothing a player can show. It is there to see the page, a
device's questions and a play work, and it can be told to behave as a
plugin must not, to see what the server makes of it.

It is built as the server is
(`(cd source/apps/server/core && go build -o ~/ecran/ecran-standin ./cmd/ecran-standin)`),
and given a key as any plugin (`keys/standin`):

```bash
./ecran-standin -key-file keys/standin            # listens on 127.0.0.1:32727
./ecran-standin -key-file keys/standin -behave lies
./ecran-standin -key-file keys/standin -behave stalls -delay 30s -in-plays-alone
```

`-behave` with no word lists every behaviour: it holds, ends short,
answers without end, lies, redirects, fails, stalls, says a version is
not there yet or gone, refuses. `-in-plays-alone` keeps a behaviour to
plays, so that the plugin can still be turned on and asked.

## Add a file plugin

A file plugin is one file of JavaScript that gives rows for a device's
first screen ([file-plugins.md](../spec/file-plugins.md)). Nothing is
run beside the server for it, and nothing is named to the server: the
owner pastes the file at the page.

1. Open "Plugins" at the server's page, then "Add a file plugin".
2. Paste the file, whole, and press "Read it". Nothing of it is run by
   that. This one fetches nothing, and shows one row with one film:

   ```js
   // ==ecran-plugin==
   // {"name": "picks", "version": "1", "kinds": ["rows"], "hosts": []}
   // ==/ecran-plugin==
   export async function rows(ask) {
     const film = { kind: "movie", ids: { imdb: "tt0063350" } };
     return { rows: [{ id: "picks", name: "Picked on " + ask.date, titles: [film] }] };
   }
   ```

3. The next page says what the file says it is, and **names every site
   it wants to fetch from**: each of them would see your home's address
   on the internet. This file names none. Give your password and press
   "Approve it".
4. Back at "Plugins", press "Try it". The file is asked now, which may
   take a minute; the page then lists its rows, or says what went wrong,
   with one text to paste back to whoever wrote the file.
5. A paired device shows the row on its first screen. The server asks
   the file again by itself, a little after each start and every six
   hours.

**A file that fetches a real list** is in the repository:
[prize-winners](../../plugins/prize-winners/README.md), four rows of
films that won a prize, from Wikidata. From the folder this guide works
in it is `source/plugins/prize-winners/prize-winners.js`: paste it the
same way. Its approval names two sites, both Wikidata's.

**To have a file written for you**, the page where a file is pasted has
the text to give an assistant: copy all of it, write what you want
after its last line, and paste the assistant's reply into the box
below it. The reply may hold a sentence or two around the file; it
must hold the whole file in one block. Where the server refuses the
file, or the file fails when it is tried, the page gives one text to
paste back to the assistant. **Where the assistant works in a
terminal, paste the file it saved, not what the screen shows**: a
terminal sets every line in and cuts the long ones, and the server
refuses such a copy and says so.

**Somebody else wrote a file plugin, and nobody has read it for you.**
The server runs it where it reaches no file and no network, and fetches
for it only from the sites you approved; what it shows on your devices
is its own. "Take out" ends it.

To run a server that takes none, start it with `ECRAN_FILE_PLUGINS=off`.

## Reaching it at home

By its address, or as `localhost` on its own machine, the server
answers with nothing set. **By a name it answers only when the name is
given to it**, as in `ECRAN_ORIGINS=http://nas.example.net:32726` for a
name of the home's own network.

**At home nothing has to be set for a device**: once it is paired it speaks to the server encrypted, on the
same port, and holds it to the key it was handed
([encryption.md](../spec/encryption.md)).

**Your own pages are opened where nothing crosses the network
readable:**

- **In Ecran on a Mac, an iPhone or an iPad** that is paired with the
  server: "Manage this server…" in its settings. The app shows the
  server's own pages encrypted, held to the same key.
- **In a browser on the server's own machine**, at
  `http://localhost:32726/`. From another computer the same page is
  reached through SSH ([installing.md](installing.md), "A machine with
  no screen").
- **By a name with a certificate**, where you set one up ("From outside
  the home", below).

**A browser on another machine that opens the server's address is shown
none of them**, and one page that says these ways. A browser holds to
no key: over plain HTTP, whoever is on the network between it and the
server reads the password as it is typed, the sign-in, a code you type
for a device, and every page.

**A home with none of the three** (no Ecran that shows a page, nobody at
the server's machine, no name) can have the pages as they were: start
the server with `ECRAN_PLAIN_PAGES=home`
([configuration.md](configuration.md)). They are then answered in plain
HTTP on your home's network, each page says that it crossed the network
unencrypted, and whoever listens there while you are at them reads
what you type. A device's requests over plain HTTP are refused either
way.

**A server set up anew is another server to its devices**: its key went
with its records. Each device says so and is paired again; or the records'
folder is moved along, and nothing changes for them.

## From outside the home

A device away from home, and a guest's, reach the server by a name, over
HTTPS, through a proxy of yours that holds the name's certificate. The
server opens no port of your router by itself, and nothing of the
project's stands between a device and your home
([outside.md](../spec/outside.md)).

What it takes:

1. **A name that leads to your home**: one of a domain of yours, or one
   of a service that follows a home's changing address.
2. **Ports 80 and 443 of your router sent on to the machine the proxy
   runs on.** Not the server's own port: the proxy is what the internet
   reaches.
3. **A proxy that fetches the certificate.** With Caddy that is the
   whole of its file:

   ```
   ecran.example.com {
   	reverse_proxy 127.0.0.1:32726
   }
   ```

4. **The server told the name, and where the proxy connects from**:

   ```bash
   ECRAN_ORIGINS=https://ecran.example.com ECRAN_PROXY=127.0.0.1 \
     ECRAN_DATA_DIR=$PWD/records ./ecran-server
   ```

   It does not start with the name and no proxy named. Under that name
   it answers the proxy alone, so that nobody else can say the name and
   be taken for it.

On a device, type `https://ecran.example.com` where it asks for the
server. A guest is sent their link, which is made under that name
("Let a guest in", above).

- **Your own pages are not answered outside your home.** From anywhere
  else the server answers an app and a guest's link, and refuses its
  sign-in, its pages and the first start's word. At home, open them as
  before ("Reaching it at home", above), or by the name where your
  router leads it back inside. To have them from elsewhere, say from
  where:
  `ECRAN_OWNER_FROM=100.64.0.0/10` for a private network laid over the
  internet, or `ECRAN_OWNER_FROM=anywhere`, after which your password is
  all that stands there.
- **A device that is at home some days and away on others** is paired
  under the name, and uses it at home too. One that was paired by the
  machine's address is found at home alone.
- **What a proxy must do**: pass the `Host` on as it came, and write
  the address it was asked from last in `X-Forwarded-For`. Caddy does
  both by itself. In nginx:

  ```
  proxy_set_header Host $host;
  proxy_set_header X-Forwarded-For $remote_addr;
  ```

  A proxy that sends that header and is not named in `ECRAN_PROXY` is
  refused, with a line that says so.
- **In containers** the proxy connects from the containers' network,
  not from the loopback: name that network, as in
  `ECRAN_PROXY=172.18.0.0/16`, and give it that range in the Compose
  file so that it stays the same:

  ```yaml
  networks:
    default:
      ipam:
        config:
          - subnet: 172.18.0.0/16
  ```

- **A certificate that is over, or for another name, stops every
  device**: the app says that the name's certificate is not in order.
  Caddy renews its own; look at its log when devices say so.
- **Put the server behind the name only once it has its owner.** It
  would not give itself to anybody outside (the word is taken at home
  alone), but there is nothing for the internet to find there before.

### Where no port can be sent on

Some providers give a home an address it shares with others, and then
no port of the router is reached from outside. The router then shows an
address for itself that is not the one a "what is my address" page
shows, often one of `100.64.0.0` to `100.127.255.255`.

- **Ask the provider for an address of your own.** Many give one when
  asked.
- **A private network laid over the internet** (below) needs no port.
- **Not a tunnel of Cloudflare's under a public name**: its terms keep
  video off such a name on the Free, Pro and Business plans.

### By Tailscale

**This way is written from Tailscale's own documentation and was not
run with Ecran.** Tailscale puts your devices on a private network of
their own, across the internet, with no port sent on. Its `serve`
stands in front of a program of the machine it runs on, under a name of
that network, with a certificate
([its documentation](https://tailscale.com/kb/1312/serve) has the
command). The server is told that name, and that the proxy is on its
own machine:

```bash
ECRAN_ORIGINS=https://server.example.ts.net ECRAN_PROXY=127.0.0.1 \
  ECRAN_DATA_DIR=$PWD/records ./ecran-server
```

- **Every device needs Tailscale** and to be let into that network:
  there is an app of Tailscale's for Apple TV. A guest needs an account
  there, and the machine shared with them.
- **Not its `funnel`**, which opens the same to the internet: it limits
  how much may pass, and does not say by how much.
- Callers come from `100.64.0.0/10`, which is not the home: add
  `ECRAN_OWNER_FROM=100.64.0.0/10` to open your own pages there. That
  says from where and not how: they are answered there under the name
  with its certificate, and in plain HTTP at the machine's address only
  with `ECRAN_PLAIN_PAGES=home` beside it, since the server cannot know
  that a network encrypts by itself.

### A play through a proxy

A play is one long answer, for as long as a film plays
([play.md](../spec/play.md)). A proxy in front of the server must let
it flow:

- **No end to an answer's length**, and a minute or more between two
  of its writes. nginx's `proxy_read_timeout` and `send_timeout` are a
  minute by default, which is enough; a limit on a whole answer is not.
- **Bytes passed on as they come**: `proxy_buffering off` in nginx, so
  that the proxy neither holds them nor writes them to its disk.
- **A play's address in the proxy's log plays that version** until its
  day ends or its device is taken back. Leave the path out of the log
  for `/v1/play/` (nginx: `access_log off;` in a `location /v1/play/`
  block; Caddy writes no access log unless it is told to), or keep the
  log as the records are kept. The same for `/invite/`: a guest's link
  stands until it is used.

## A newer version

A server built from this repository, as above, is no release: its page
says version `0.0.0`, and it asks nobody whether a newer one is out. It
is made newer as it was made: `git pull` in `source`, the same line that
built it, and a start.

A server that is a release asks the project's update feed once a day
whether a newer one is out, and its page, "This server", says so when
one is, and loudly when the version that runs has a fault of security;
it installs nothing by itself, and a server at a terminal fetches
nothing of a release either. What it tells of (every release,
security fixes only, nothing) and which releases it follows (the stable
ones, or the betas too) its owner chooses on that page. The feed is told
nothing of the server ([what it sees](the-update-feed.md)), and
`ECRAN_UPDATES=off` as the server starts does not ask it. How the newer one is then installed, a
system each, is in [installing.md](installing.md), "A newer version".
What a release is, and how anybody holds one to the project's key or
builds the same bytes, is in [releases.md](../spec/releases.md).

## Stopping it, and its files

Ctrl-C in its window, which is an interrupt; a service sends it a
`SIGTERM`. On either it ends cleanly: it tells the network that it is
gone, and gives requests in flight, plays among them, five seconds.
**It writes nothing as it ends**: the window's prompt comes back.
Every sign-in ends with it; the owner signs in again after a start.

What is in the records' folder, and what a copy of it holds, is in
[records.md](records.md).
