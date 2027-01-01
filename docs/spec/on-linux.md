# On Linux

How the server is installed on a Linux machine: as a package that brings
its service, or as a container. There is no app of its own beside it:
the server is started with the machine, and its page is its face.

```
 a release has, for Linux, a processor each (arm64, amd64):

 ecran-server-0.1.0-linux-arm64             the program
 ecran-server-0.1.0-linux-arm64.deb         a package, with the program in it
 ecran-server-0.1.0-linux-arm64-image.tar   a container's image, with the program in it

 the package (Debian, Ubuntu, Raspberry Pi OS)       the container
 ────────────────────────────────────────────       ─────────────
 sudo apt install ./ecran-server-…-arm64.deb         docker load -i ecran-server-…-arm64-image.tar
   │ the program into /usr/bin, an account of        docker compose up -d
   │ its own, the records in /var/lib/ecran-server,    │ on the machine's own network, not as root,
   │ started now and with the machine                  │ nothing of it written but the records, in a
   ▼                                                   ▼ volume; the films mounted to be read
 the word: said as the install ends, and             the word: docker logs
 in the service's journal
   └───────────►  http://localhost:32726/   "Make this server yours"   ◄───────────┘
                  then the folders and the name, at the page
```

## What is feared

- **A service that has more of the machine than it needs**: a server
  that was broken into, or a file plugin that left its box, with the
  rights of root or of a person.
- **A first start's word where somebody else reads it.**
- **A package that does more than put its files down**: one that adds
  a source of packages or a key to the machine, fetches something as it
  installs, or leaves the machine changed after it is removed.
- **A container that cannot tell the home from everywhere else.** The
  owner's pages are answered at home alone
  ([outside.md](outside.md)), and the server knows the home by the
  address a request came from.
- **A server that trusts no authority, or trusts on a machine's
  word**: an image with nothing of a system in it has no list of the
  authorities a host's certificate is held to.
- **A file that is not the project's, or not the source, taken for
  it.**

## The package

`ecran-server-<version>-linux-<processor>.deb`, for Debian and what is
built on it. It is installed with the system's own tool, by whoever may
install on the machine:

```bash
sudo apt install ./ecran-server-0.1.0-linux-arm64.deb
```

**A beta's package says its version with a tilde**: the file
`ecran-server-0.1.0-beta.1-linux-arm64.deb` is, to the system, version
`0.1.0~beta.1`. A hyphen there begins a package's own revision, and the
system would hold `0.1.0-beta.1` to be newer than `0.1.0`; a tilde
sorts before anything, so the stable release is installed over its beta
as a newer version and never the other way. A test asks the system's
own tool for that order, where there is one.

It holds the program (`/usr/bin/ecran-server`, the very program the
release's list names for that processor), the service's unit
(`/usr/lib/systemd/system/ecran-server.service`), and the project's
licence and notices (`/usr/share/doc/ecran-server`). As it is
installed:

1. **An account is made for the service**, `ecran-server`, with a group
   of the same name: no home, no shell, no password.
2. **The service is set to start with the machine, and started.**
   systemd makes its records' folder first, `/var/lib/ecran-server`,
   for that account alone; the server makes no folder itself
   ([first-start.md](first-start.md)).
3. **A first start's words are said**, once, as the install ends: the
   word, where the server is opened, and for how long the word is
   taken. They are the server's own lines, read from the service's
   journal. A server that has an owner already writes none, and the
   install says none.

A newer version is installed the same way, over the old: the service is
started again once, with its records as they were. **Removing the
package** stops the service and takes the program; the records stay.
**Purging it** (`sudo apt purge ecran-server`) takes the records too.
The account stays either way: its number may own files elsewhere, and a
number that is given again would own them.

The package asks for one other, `adduser`, which makes the account. It
adds no source of packages and no key, fetches nothing, and its scripts
do what is said here and nothing else: they are in the repository,
beside the unit ([`apps/server/core/internal/linux/files`](../../apps/server/core/internal/linux/files)).

## The service

The unit starts the server under its own account and gives it the
least a server that reads films and writes its records needs.

- **An account of its own, and not a person's.** It starts with the
  machine, before anybody signs in. And a person's account reads
  everything that person has: a server under it would too.
- **One folder to write.** The rest of the machine is read-only to the
  service (`ProtectSystem=strict`); its records are the one folder
  given back to it (`StateDirectory=`).
- **No way to more rights**: no capability, no new privileges, no
  device, no namespace of its own making, the system's calls a service
  needs and no other, memory that is written never run. A file
  plugin's box is a child of the server and has less still
  ([file-plugins.md](file-plugins.md)); the unit bounds the server
  around it.
- **The network's families a server needs**: the internet's two, and
  the one a system tells its networks through, by which the server
  finds the home's to be announced on ([finding.md](finding.md)).
- **People's homes are not hidden from it.** systemd can hide every
  home from a service; films are often in one. What the service reads
  there is what the home's owner lets its account read.
- **A server that fell is started again; one that refused to start is
  not.** A server that refuses (a variable it cannot read, a port that
  is taken) ends with its reason as its last line, and would refuse
  again: `systemctl status ecran-server` shows the line.
- **It is told one variable**, its records' folder. Everything else is
  its owner's to say at the page. A variable of
  [the table](../server/configuration.md) is given in a file of the
  machine's owner, which no package writes over:

  ```bash
  sudo systemctl edit ecran-server      # and in the file that opens:
  [Service]
  Environment="ECRAN_NAME=Ecran upstairs"
  ```

  The file opens in the system's editor, which on Debian is nano
  unless its person chose another (there Ctrl-O and Enter save, and
  Ctrl-X leaves). It says in its own first lines where the two lines
  go: in the empty lines above "Lines below this comment will be
  discarded".
  The file saved, the service is started again, since a variable is
  read when the server starts:
  `sudo systemctl restart ecran-server`. The file is the machine
  owner's and stays when the package is purged.

### The films, and the account that reads them

The server reads the collection's folders as its account, and that
account is nobody's: it reads what everybody on the machine may read.

- **A folder everybody may read** (as most are that were made for
  sharing, under `/srv` or on a drive mounted for the machine) is read
  with nothing more said.
- **A home that is closed to others**, as a person's home is on many
  systems, is not: the page's list shows the home's name and does not
  go into it, saying that there is no such folder or that the server
  is not let into it. Its owner lets the account in, to the one
  folder:

  ```bash
  setfacl -m u:ecran-server:x /home/you             # through the home, and nothing of it listed
  setfacl -R -m u:ecran-server:rX /home/you/Films   # the films, to be read
  ```

  The home itself still cannot be listed at the page: the folder's
  whole path is typed there.
- **A drive that a desktop mounts when its person signs in** is
  mounted for that person alone, as a closed home is, and is there
  only while they are signed in.

## The first start's word

The server writes the word to its own output, once
([first-start.md](first-start.md)). Under systemd that is the service's
journal, which root reads, and whoever the system lets read every
service's lines (on Debian and Ubuntu the group `adm`). Another person
of the machine is refused it.

**The install says the word**, so that whoever installs the server
need not know where a service writes. What apt printed is kept by apt
in a log of its own, for the same readers as the journal's. The word
is taken for ten minutes, from the home's network alone, by a server
that has no owner; after that either place holds a word that opens
nothing.

```bash
sudo journalctl -u ecran-server       # the words again
sudo systemctl restart ecran-server   # a new word, when ten minutes are over
```

## On another Linux system

A system that takes no `.deb` is given the same three things by hand:
the program, the unit, the account. The unit is the package's own file.

```bash
sudo install -m 755 ecran-server-0.1.0-linux-arm64 /usr/bin/ecran-server
sudo install -m 644 ecran-server.service /etc/systemd/system/
sudo useradd --system --user-group --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin ecran-server
sudo systemctl daemon-reload
sudo systemctl enable --now ecran-server
sudo journalctl -u ecran-server       # the first start's words
```

The package's own steps are these, and are run by the tests; these
lines, on a system that is not Debian's, were run by nobody.

## The container

`ecran-server-<version>-linux-<processor>-image.tar` is an image of a
container, as one file, loaded by the engine itself:

```bash
docker load -i ecran-server-0.1.0-linux-arm64-image.tar    # it is then ecran-server:0.1.0
```

**Or pulled from a registry**, where a release's run hands it under the
release's version, one name for both processors:

```bash
docker pull ghcr.io/ecran-live/ecran-server:0.1.0          # it is then ghcr.io/ecran-live/ecran-server:0.1.0
```

What is pulled is the file's own image: the run hands the registry the
parts of the two files, unchanged, and over them one list that names
each processor's image by its digest
(`tools/release.sh together`, which says the digest the registry then
says the image has). So the image a machine pulls for its processor has
the digest of the one inside the file the release's list names, and
anybody who has the two files writes the digest of the name for both:

```bash
tools/release.sh together 0.1.0 <the folder the two files are in> both.tar    # sha256:…
docker buildx imagetools inspect ghcr.io/ecran-live/ecran-server:0.1.0       # Digest: the same
```

Three names there move: `beta` is the newest beta, and a newer stable
release in its place, since a name cannot compare two versions;
`stable` is the newest stable release; and `latest`, which is what is
pulled where no name is typed, stands beside `stable` and is not there
before a first stable release. **A name that moves is not the signed
list's word**: whoever wants to know which version runs pulls a version.
The registry is GitHub's, and sees the address an image is pulled from.

**It holds the program, and nothing of a system**: no shell, no
library, no account; the project's licence and notices, and an empty
folder for the records. The program is the very one the release's list
names. A container made from it runs the server as the number 65532,
which is no account of any machine and not root.

It is started as this file of Docker Compose has it:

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

```bash
docker compose up -d
docker compose logs       # a first start's words
```

- **The records are a volume**, at `/records`: a container is thrown
  away and made again, and the owner, the devices and the guests are
  not. A named volume is made with the folder's owner as the image has
  it; a folder of the machine that is put there instead has to be
  owned by 65532.
- **The films are mounted to be read**, and have to be readable by
  everybody, or by that number. They are named at the page by where
  they are in the container (`/films`), which is what the server sees.
- **Nothing of the image is written, and the server has no capability
  there.** It needs none.
- **The machine's clock is handed in.** The image has no list of the
  world's time zones: without the machine's own file the server's day
  is UTC's, which is when a guest's last day ends
  ([guests.md](guests.md)). A `TZ` variable is not read there.
- **A variable** of [the table](../server/configuration.md) is given
  under `environment:` in the same file.

### The machine's own network, and why

**A container of the server is run on the machine's network**
(`network_mode: host`), and not on a network of the engine's own with
a port sent on to it. On the engine's network three things the server
says are not so, and it cannot know:

- **Where a request came from.** Through a port that is sent on, the
  engine may show the server its own address in place of the asker's:
  an address of a private network, which is a home's. It does so for
  everybody where it runs without root's rights, for what comes in
  over IPv6 to a container that has no IPv6, and for everybody where
  the engine is itself inside another machine, as it is on a Mac and
  on Windows. Everybody is then at home, and nobody on the server's
  own machine: the first start from an app and the owner's pages over
  TLS are answered to whoever reaches the port, nothing counts a caller
  from outside apart, and no browser is shown the owner's pages in
  plain HTTP, not the one on the machine that runs the container
  ([encryption.md](encryption.md), "Plain HTTP is refused to a browser
  on another machine").
- **Whether devices find it.** What the server announces stays in the
  engine's network. The page says that the server is found there, and
  no device of the home sees it.
- **Where it is opened.** A first start names `localhost` and the
  server's own port, whatever port was sent on to it; and a browser on
  the machine that opens the port sent on comes to the server from the
  engine's address, not the machine's.

On the machine's network the server sees what a server installed on
the machine sees. **Where a container must stand on the engine's
network, no port is sent on to it from outside the home**: the server
cannot hold its owner's pages to the home there. On a Mac the server
is started by an app instead ([on-a-mac.md](on-a-mac.md)); a container
there, or on Windows, is inside a machine of the engine's own, and is
found by nothing.

### The authorities, without a system

A host's certificate is held to the authorities the system trusts
([file-plugins.md](file-plugins.md), "The fetch"). The image has none,
and a machine set up with the least may have none either: every host
would be refused, in words that blame the host.

**So the server is built with a list of its own**, the Go team's copy
of the authorities Mozilla trusts, and uses it where the system gives
none, and nowhere else. A system's own list is kept up by the system,
which is why it is the one used wherever there is one. The built-in
list is as old as the build: an authority that was distrusted since is
trusted by an old server in a bare image until a newer one is
installed.

## The release's list

The package and the image are lines of a release's list, as the
programs are ([releases.md](releases.md)). **Both are written by a
program of this repository's own**
([`apps/server/core/cmd/ecran-linux`](../../apps/server/core/cmd/ecran-linux)),
with Go's standard library and the Go a release is built with, and by
no tool of a system's: every time in them is the commit's, every owner
a number, every list in a fixed order, and nothing is compressed by
anything but Go. So a second machine that builds the commit writes the
same package and the same image, byte for byte, and
`tools/release.sh same` holds them by their lines. Nothing a Linux
machine installs rests on the one machine that made it.

Anybody shows that the program inside is the list's own:

```bash
ar -p ecran-server-0.1.0-linux-arm64.deb data.tar.gz | tar -xzOf - ./usr/bin/ecran-server | shasum -a 256
docker cp <a container of it>:/usr/bin/ecran-server - | tar -xO | shasum -a 256
```

**The image is read two ways, and says the same both**: as the Open
Container Initiative lays an image out, which newer engines read, and
by the list older engines read. One file for both processors would be
read by the newer alone: that is what a registry is handed, and no
file of a release. `tools/installed.sh`, which the CI runs on a
machine it throws away, installs the package and loads the image out
of a release built there, and holds each to what this page says.

## What this does not answer

- **No newer version arrives by itself.** The project keeps no source
  of packages for a machine to ask: the server says at its page that a
  newer version is out ([releases.md](releases.md)), and its owner
  installs it as the first. A container that was started from a name
  that moves is a newer version only once it is pulled and started
  again, by its owner or by what they run to do so.
- **A name at the registry that was moved by the wrong hand.** Whoever
  may write to the registry can put another image under a name; the
  digest of a version's image is what the release's two files give, and
  a name is held by nobody who does not ask for it.
- **A newer package starts the server again**, which ends what plays;
  and it starts a server its owner had stopped, though not one they
  had switched off (`systemctl disable`).
- **Only Debian's kind of package**, and only two processors: a system
  of another kind is given the program by hand, as above, or the
  container; a 32-bit system has no program.
- **A machine that runs containers has their networks too**, and the
  server cannot tell them from the home's: the server is announced on
  them, and where its operator let its pages through in plain HTTP a
  first start names their addresses among "another machine of your
  home".
- **A system that confines its services further** (SELinux, AppArmor)
  was not looked at: the unit is all that bounds the service here.
- **The package is not as Debian's own are**: the program is one file
  that asks nothing of the system's libraries and keeps what a
  debugger reads, since it is the list's own bytes, and Debian's
  checker says so. It has no manual page.
- **Not seen**: the editor that `systemctl edit` opens, used by a
  hand; a package opened by a double-click on a desktop; a
  NAS's own screen for containers; an engine old enough to need the
  older list, which is written for it and was read by none here.
