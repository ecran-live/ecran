# A release, and a newer version

What a release is (the server, and the app for a Mac beside it), what
proves that one is the project's, and how a server that is a release
tells its owner that a newer one is out, and that the one it runs has a
fault of security. Where what started the server can install a
release's file, the server has the newer version's file ready, held to
the signed list. It installs nothing itself: it passes on its owner's
word to install, and says that word by itself only where its owner
switched that on.

```
 a tag, v0.1.0 or v0.1.0-beta.1
     │  the CI builds the server for six systems, and what a Linux
     │  machine installs it from
     ▼
 for what a system's own gate asks a signature for:
   Windows   Microsoft's signature on the two programs, the two setups
             built over them as they are signed, and signed themselves
   a Mac     the app that starts the server, and the app that plays, each
             in an image, signed by Apple's certificate and notarized
     ▼
 the list, over the files as they are signed: each file's name, size and
 SHA-256, under the version
     │  ssh-keygen -Y sign -n ecran-release, with the release's key
     ▼
 the release: those files, the list, its signature
     │  anybody builds the tag and holds the list to what they built
     │  (tools/release.sh same)
     │  at the update feed: the files a server fetches, and the one
     │  Ecran on a Mac fetches for itself, under
     │  releases/<version>/, and then the newest list of each kind with
     │  its signature, as one file: stable.txt, beta.txt
     ▼
 a server that is a release asks the feed once a day, holds the answer to
 the keys it was built with, and says "version 0.2.0 is out" on its page
     │  where what started it installs a release's file
     ▼
 it fetches that one file, holds it to its line of the list, keeps it,
 and says that it can be installed; its owner's press is passed on,
and where the owner switched that on, the server says the same by
itself once no device has played from it for 30 minutes
```

## What is feared

- **A program that is not the project's, taken for one**: put where a
  release is downloaded from by whoever took the host, its storage or
  an account there.
- **A program that is the project's by its signature and is not what
  the source says**: built on a machine that was changed, or from a
  tree that is not the tagged commit.
- **A signing key in the wrong hands**, or lost, with every server
  already installed holding to it.
- **A release made by whoever can start a run of the CI**, with every
  signature on it.
- **A server told of a version that does not exist**, or sent to fetch
  one, by whoever answers in the feed's place.
- **A program that is not the project's, kept by a server as a newer
  version of itself** and offered to its owner to install: given by
  whoever answers in the feed's place, or put where the real one waits.
- **A beta told to somebody who follows the stable releases**, by a
  list that is signed, and is of the other kind.
- **A fault of security that a server's owner never hears of**, or an
  alarm raised by whoever answers in the feed's place.
- **An old list given again**, signed as it ever was, to a server that
  started a moment ago and remembers nothing.
- **A feed that learns who runs a server**, which version, on which
  system, and when they are at home.
- **A server made to read, keep or wait for whatever a host sends.**
- **A signature made for one use taken for another.**

## A release's files

A release has a version, three numbers as in `0.1.0`, and is made from
the tag `v0.1.0`. **A beta's version has its own number after them, from
1: `0.1.0-beta.1`**, and nothing else follows three numbers: no other
word, and no second number. A beta is before the stable release of its
three numbers and after the one before that; betas go by their number,
so the tenth is after the ninth. **Whether a release is stable or a beta
is the shape of its version and is said nowhere else**: nothing can call
a release the other kind than its version is of.

The version is written whole in a file's name and in the list. Two
places write it their own way, since each has a grammar of its own:

- **A package for Linux says `0.1.0~beta.1`** inside
  ([on-linux.md](on-linux.md)): to the system's tools a hyphen begins a
  package's own revision, which would make a beta newer than its stable
  release, and a tilde sorts before anything, the end of a version too.
  The package's file keeps the release's name.
- **A Mac's app says the three numbers alone**: a bundle's version is
  three numbers to its system.

Its programs are the server built for macOS, Linux
and Windows, each for `arm64` and `amd64`:
`ecran-server-0.1.0-macos-arm64`, `ecran-server-0.1.0-linux-amd64`,
`ecran-server-0.1.0-windows-amd64.exe`. **For Linux there are two files
more a processor**, each with that processor's program in it: a package
with the server's service (`ecran-server-0.1.0-linux-arm64.deb`) and
the image of a container (`ecran-server-0.1.0-linux-arm64-image.tar`,
[on-linux.md](on-linux.md)). **For Windows there is one file more a
processor**, a setup with that processor's program in it
(`ecran-server-0.1.0-windows-amd64-setup.exe`,
[on-windows.md](on-windows.md)). For a Mac there is one file more, a disk
image with an app in it that starts the server
(`ecran-server-0.1.0-macos.dmg`, [on-a-mac.md](on-a-mac.md)). Each is a
line of the list as a program is.

**And one file that is no part of the server**: Ecran itself, the app
that plays, for a Mac, in a disk image of its own
(`ecran-0.1.0-macos.dmg`,
[the Mac app's README](../../apps/client/mac/README.md), "A build for other
Macs"). A file of a release is the server's, and says so in its name,
or an app's, which is the product by its bare name; an app's file is a
line of the same list, under the same signature.

**The list** is `ecran-0.1.0.txt`:

```
ecran-release 1
version 0.1.0
day 2026-01-31
safe 0.1.0
<the SHA-256, 64 characters>  <the size in bytes>  ecran-server-0.1.0-linux-amd64
<the SHA-256, 64 characters>  <the size in bytes>  ecran-server-0.1.0-linux-arm64
```

Plain ASCII, a line feed after every line, two spaces between a file's
three, the files in the order of their names. `day` is the day of the
tagged commit, in UTC: a day that every machine that builds the commit
writes the same. `safe` is the lowest safe version (below). **There is
one way to write a list**, since it is
signed as its bytes stand; the server reads it as strictly
(`domain.ReadRelease`), and a test holds the script that writes it to
that reader.

## The lowest safe version

Every list says one version more: `safe`, the lowest safe version of
its kind. **Every version below it has a fault of security that a newer
one mends**, and a server below it says so to its owner, loudly.

- **It is in every list**, of a release that mends nothing too, where
  it is what it was before. There stays one way to write a list, and a
  list without it is no list.
- **There is no word for how grave a release is.** A release is a
  security fix for exactly the servers below its lowest safe version; a
  second word could only disagree with the first.
- **A person writes it, before the tag**, into
  [`tools/release-safe.txt`](../../tools/release-safe.txt): two lines,
  `stable <version>` and `beta <version>`. It is never worked out from
  anything. The change is a commit like any other, so every machine that
  builds the tagged commit reads the same, and the history says when a
  floor was raised.
- **The script refuses what a server would refuse**: a lowest safe
  version above the release that is built, and of the stable releases a
  beta. A test holds the kept file to the same.
- **It is under the list's signature**, as the version is: whoever
  answers in the feed's place, without a key, can neither raise an
  alarm nor take one away.

## The same bytes, whoever builds

`tools/release.sh build` is how a release's programs are built, on the
CI and anywhere else. What makes the bytes the same on every machine:

- **No cgo and no path of the machine** (`CGO_ENABLED=0`, `-trimpath`).
- **The Go that `go.mod` names, and no newer one a machine happens to
  have** (`GOTOOLCHAIN` set to the `toolchain` line).
- **The version put in by the linker**, and nothing else that differs
  by release.
- **A checkout without changes.** Go writes the commit, and whether the
  tree was changed, into a program; the script refuses a checkout that
  has changes, and builds into a folder outside it.

The system a program is built on is no input: a program for Windows
built on Linux is the one built on a Mac.

**The packages and the images for Linux are the same bytes too.** They
are written by a program of this repository's own, with Go's standard
library and the same Go, out of the programs built a moment before
([on-linux.md](on-linux.md), "The release's list"): no tool of a
system's packs them, every time in them is the tagged commit's, and
nothing in them names the machine. **And the setups for Windows**:
each is a Go program as the server is, of a module beside the server's,
built the same way with the same Go, a program for Windows taken into
it ([on-windows.md](on-windows.md), "The setup and the release's
list").

**So anybody can build a release again and hold it to its list**
(`tools/release.sh same <version> <the list> <the folder its files are
in>`): the tagged commit, built on their own machine from a clean clone.
No release waits for that: a list is signed by the run that built its
files, once. What a second build holds:

| A file | Held |
|---|---|
| A program for macOS or Linux, a package, a container's image | By its line: the same hash, so the same bytes. |
| A program for Windows, and a setup | **As the built one under a signature.** Microsoft's signature is put on after the build and changes the file, so its line is nobody's who builds the commit. What a signature may write is three things (a table after the program's last byte, where that table is, and a checksum), and a program of this repository's own holds that the signed file differs from the built one in those alone ([on-windows.md](on-windows.md), "The setup and the release's list"). |
| The two images for a Mac | Not at all: each is made on one machine (below). |

## The signature

The list is signed with OpenSSH's own tool, by an Ed25519 key:

```bash
tools/release.sh sign ecran-0.1.0.txt <the key>   # ssh-keygen -Y sign -n ecran-release; writes ecran-0.1.0.txt.sig
```

- **By the run that made the release, as its last step.** The key is a
  secret of the CI's environment `release`, which a release's tag and
  the main branch alone may use. It is handed to the one job that signs
  the list, is written into a file for the one command, and that job
  then holds the signature to the keys the server is built with. **The
  key is in no repository**, and nobody reads it back out of the CI.
- **Whoever can push a tag makes a release.** No person's approval
  stands between a tag and a signed list. What that rests on is who may
  push to the repository, and who may change the environment.
- **Two keys are trusted**: the one in use, and a spare that is in no
  CI, is kept elsewhere and signs nothing while the first is there. A
  key that is lost or taken is replaced by a release the other one
  signs; a server built before it trusts that release.
- **For this use alone.** A signature names what it was made for, its
  namespace, and that name is inside what is signed. Only
  `ecran-release` holds a list; a signature the same key made of the
  same bytes for anything else does not. **A dry run's list is signed
  for a use of its own**, `ecran-dry-run`: the key is tried, and what
  it wrote is a release's list to no server.
- **The keys are one file**,
  [`apps/server/core/internal/signed/keys`](../../apps/server/core/internal/signed/keys),
  a line a key as OpenSSH's file of allowed signers has them. The
  server is built with it, and `tools/release.sh held` hands the same
  file to OpenSSH. **An app that holds a list itself carries the same
  lines**, in its own source (Ecran for a Mac:
  `packages/apple-kit/Sources/Releases/ReleaseKeys.swift`), and a test
  of the server's holds them equal to the file: there is no list of
  keys that can differ from it unseen. A build whose file names no key
  trusts no list.

Anybody holds a release with a tool they have already:

```bash
tools/release.sh held ecran-0.1.0.txt ecran-0.1.0.txt.sig
shasum -a 256 ecran-server-0.1.0-macos-arm64    # and look for the hash in the list
```

The server holds a list itself, with Go's standard library alone
(`internal/signed`): it reads the signature as OpenSSH writes it, takes
Ed25519 and nothing else, a signer that is one of its keys, the
namespace, and then the signature. Its tests hold it to a signature
that OpenSSH's own tool made. **Every way a list is not held is one
answer**, "not signed": which way it was is told to nobody.

**An app that installs a newer version of itself holds a list the same
way, and is held to the server's reading of one.** Ecran for a Mac is
the first: the installer inside it is handed a list and its signature
and holds both itself, in Swift, before anything of a newer app is
opened ([the app's README](../../apps/client/mac/README.md), "A newer
version"). What is a version, what is a list, which signature holds,
how what the feed gives is taken apart and what is made of the newest
list of each kind are written once as vectors
([packages/contract](../../packages/contract/README.md), "A release's
list, and its vectors"), and the server's tests and the app's are both
held to that file: the two cannot come to read the same bytes two ways.

## How a release is made

A tag is pushed, `v0.1.0` or of a beta `v0.1.0-beta.1`, and the CI
([release.yml](../../.github/workflows/release.yml)) does the rest, a
job a step:

1. **`ready`** holds the version, that every signature can be made,
   that the feed can be written, and that the release's own words are
   there ([docs/releases](../releases)): a release that would lack any
   of them is not begun.
2. **`build`**: `tools/release.sh build`, the six programs and what a
   Linux machine installs from. It restores no cache.
3. **`windows`**, on a Windows machine: Microsoft's signature on the
   two programs; the two setups built over them as they are signed
   (`tools/release.sh setups`), and signed in their turn. Windows' own
   word is read back of each (`tools/signed.ps1`), and each is held to
   the one that was built.
4. **`mac`**, on a Mac, beside it: `tools/release.sh mac` and
   `mac-app`, with Apple's certificate and the notary's credential in a
   keychain that is made for the run and taken away after it.
5. **`list`**: `tools/release.sh list`, over the files as they are
   signed. The lines of the files nobody signed are held to the build's
   own.
6. **`installed`**: a setup out of that list installed, started and
   taken away on Windows, a processor each
   ([on-windows.md](on-windows.md)): a signature that left a program
   unable to start is found before the list is signed.
7. **`sign`**: the list signed and held, as above.
8. **`publish`** makes the release public, in this order:
   - **the container's image** handed to the registry under the
     release's version ([on-linux.md](on-linux.md), "The container"):
     the two files' own parts and one list over them, held after it to
     the digest the files themselves give;
   - **the release's page**, first a draft with every file, the list
     and its signature, then public: what it says is written by the run
     (`tools/release.sh page`: of a beta that it is one, which file is
     for what, how the list is held) and under it the release's own
     words;
   - **the files a server fetches, at the update feed** (below), each
     where a server fetches it, and with them the image that Ecran on a
     Mac fetches for itself;
   - **the list at the update feed** (below), last: no server and no
     app is told of a version whose files cannot be downloaded, or
     fetched;
   - **the names at the registry that move**.

   A step that finds its work done does not do it again, so the job is
   run again after a failure: a page that is public is left as it is,
   and a list that stands at the feed is not put a second time.

**What a job hands the next is held there by its hash**, which goes
another way than the files do.

**What signs is in the environment and in no file here**: Microsoft's
account, Apple's certificate and the notary's credential, the
release's key, and the key that writes the update feed. A job is handed
the ones it names.

**Run by hand, with a version typed, the workflow is the dry run**: the
same jobs, and neither a tag nor a release; its list is signed for a
use no server takes (above). **It makes nothing public**: the image is
copied into a folder by the tool that would hand it on and held there,
the page's text is said with the run, and the files a server fetches
and the list are put at the feed under `dry-run/`, where no server
asks, and read back from there. A dry
run goes on without what is not in the environment, and says so at its
top: the programs for Windows are then as they were built, and an image
for a Mac is under a name no list takes.

### How the list comes to stand at the feed

The feed's two files are kept in a bucket at Cloudflare (R2,
`ecran-updates`), which the name `updates.ecran.live` is connected to.
A file there is a release's list with its signature's lines after it,
as `tools/release.sh feed` writes it: what a server takes apart again,
and no larger than a server reads.

- **A stable release's run writes `stable.txt`, a beta's `beta.txt`,
  and neither writes the other's.**
- **One run at a time writes the feed, whatever its tag**, and **a list
  is not put over one of a newer version** (`tools/release.sh over`),
  whichever run ends last, nor over its own version with other bytes:
  the run reads what stands there first. What stands there and is no
  list is put over, which is its mend.
- **What was put is read back as a server asks for it**, at the feed's
  own name, with what a server says of itself and nothing followed, and
  is held as a server holds it: the same bytes, and the signature over
  the list by the keys' file.
- **The key that writes there reads and writes that one bucket**, and
  nothing else of the account it is in. Whoever holds it can put any
  file at the feed, or take one away; a server takes only a signed list
  of the right kind that is no older than the one it held, so what they
  can do is keep servers from hearing of a newer version (below, "A
  list that is withheld"), and nothing more.

### The files a server fetches, at the feed

A server that something installs a newer version for fetches one file
of a release (below, "A newer version, fetched"). Those files stand in
the same bucket, at
`https://updates.ecran.live/releases/<version>/<the file's name>`:
the two setups for Windows and the image for a Mac. **One more stands
with them, which no server fetches**: the image of Ecran for a Mac, the
app that plays, `ecran-<version>-macos.dmg`. That app asks the feed
itself whether a newer version of it is out, reads the same two lists
as a server does, and fetches its own image there
([the app's README](../../apps/client/mac/README.md), "A newer
version", has what it asks, what it holds, and what the feed's host
then sees of a Mac). No other file of a release is at the feed. Every
file of a release is on the release's page, which is where a person
downloads one.

- **Which they are is one word of the script** (`tools/release.sh
  fetched`), held by a test to the names a server writes and to the
  name the app writes for its own: a list that lacks one is no
  release's.
- **Put before the list**, so that no server and no app is told of a
  version whose file is not there.
- **Each is put once, and never over.** The put says that nothing may
  stand there; where something does, the run reads it, and goes on only
  where it is the very bytes. Two runs of one tag that made different
  files are not settled by the later one: the run fails.
- **Each is read back as a server fetches it**: at the feed's own name,
  with what a server says of itself, nothing followed and nothing
  unpacked, and held to its line of the list by its size and its hash.
- **A dry run's are put under `dry-run/releases/`**, over whatever dry
  run's stand there: a signature carries its moment, so no two runs
  write the same setup.

What the feed's key can do here is what it can do to a list: put any
file, or take one away. A server throws away what is not its line of a
signed list, and so does the app, so whoever holds the key keeps a
server or an app from having the file, and gives it nothing.

## A newer version

A server asks the project's update feed whether a newer version is out.
The feed is one host, `updates.ecran.live`, with two files: the newest
stable release's list (`stable.txt`) and the newest beta's
(`beta.txt`), each with its signature's lines after it. It is the first
of the two things the server asks the internet by itself
([what the feed sees](../server/the-update-feed.md)).

```
 a server on the channel "Stable"      GET stable.txt
 a server on the channel "Beta",
 or one that runs a beta               GET stable.txt   GET beta.txt
```

- **Asked as a file plugin's fetch is**, through the one place of the
  server that asks the internet ([file-plugins.md](file-plugins.md),
  "The fetch"): `https://`, the one host by its exact name, every
  address a connection is made to held to the internet's, no proxy, no
  redirect followed, nothing unpacked, a time, a new connection each
  time.
- **The ask says nothing of the server.** It says that an Ecran server
  asks (`Ecran-server (https://ecran.live)`): no version, no name, no
  id, no cookie, nothing of what its owner chose. The feed cannot tell
  one server from another but by the address a home asks from, and by
  which of the two files it asks for.
- **Only a signed list is looked at.** The answer is at most 16 KiB, a
  list and after it its signature's lines. The signature is held
  first, and nothing of an answer that is not signed is read as a list.
  Whoever answers in the feed's place, without a key, can say nothing
  here but nothing.
- **A list is taken only at the address of its own kind.** Both kinds
  are signed by the same keys, so a beta's list is a signed list
  wherever it is put: at the stable releases' address it is refused, and
  a stable release's at the betas'. Else whoever holds the feed, with
  no key, tells a beta to everybody who follows none.
- **A stable release overtakes a beta by the server's own arithmetic.**
  A server that follows the betas reads both lists and tells of the
  higher. Nothing copies a stable release's list into the betas' place,
  so no step of a release can leave the betas' followers behind.
- **A feed that has no release of a kind yet says so** (`404`), and
  that is no failure: the server asks again in a day. One that had a
  list and has none now took back what it said.
- **The feed does not take back what it said**: a list of an older
  version than one the server held is not taken, and the page says so.
  **What was held is kept in the records**, the newest list of each
  kind: a server that starts again tells its owner what it told before,
  before it asks anybody, and an old list given to it a minute later is
  refused as it was the day before.
- **Who asks nobody**: a server whose owner chose to hear nothing; one
  started with `ECRAN_UPDATES=off`; and a server that is no release,
  since it has no version to hold a list's against (one built from the
  repository says `0.0.0`), or that was built with no key. Its page
  says which it is.

### When it asks

A little after it starts and then once a day; after an ask that learnt
nothing, again within the hour. And when its owner asks: "Ask now" on
the page, and a change of the channel, which asks by itself. **Never
more often than once a minute, whoever wants the second ask**: a button
on a page is pressed as often as a browser likes, and a press within
that minute asks nobody, the page saying what the last ask learnt and
when.

While an ask is on its way the page says so, and asks for itself again
after two seconds: a line of its head, and no script.

### What its owner chooses

On the page "This server", under "Updates", for the signed-in owner:

| | |
|---|---|
| **Check for updates** | "All releases": told of every newer version. "Security fixes only": told only where the version that runs is below the lowest safe one. "Off": the feed is asked nothing, and nothing is told, a security fix neither. |
| **Channel** | "Stable": the stable releases. "Beta": the betas too, and the newest of the two is what is told. |
| **Fetch a newer version by itself** | Only where something installs a newer version on the server's machine (below). Ticked, which it is until its owner says otherwise: the file of the version the owner is told of is fetched once they are told. Not ticked: nothing is fetched but on the page's button, and a file that was fetched goes. |
| **Install a newer version by itself** | Only where something installs a newer version on the server's machine. **Not ticked, until its owner ticks it**: nothing is installed but on a press. Ticked: a version whose file is kept is installed by the server's own word, once no device has played from the server for 30 minutes (below, "A newer version, installed by itself"). |

Until its owner chooses, a server is told of every release of the kind
it is itself: one that was installed as a beta follows the betas.
None of the four is an act that widens the server, and none asks for
the password again: they change what the server tells, what it asks
the feed for, and when it passes on the word to install a file that
the project's signed list names. What that last one does give is said
under "What this does not answer". **Where `ECRAN_UPDATES=off` is set it
rules**: the page has nothing to choose and says so in the variable's
name, and what was chosen before is kept and not used.

### Which lowest safe version a server is held to

That of the kind of version it runs, whatever it follows:

| A server that runs | Is held to | And asks for |
|---|---|---|
| a stable release | the stable list's lowest safe version | the stable list; the beta's too where it follows the betas |
| a beta | the beta list's, and the stable list's too | both lists, whatever it follows |

So nobody on a safe stable release is alarmed by a fault that was only
ever in a beta, though they follow the betas and are told of the next
one as news. And a server that runs a beta hears of a beta's fault
though its owner went back to the stable releases: that is why it asks
for the betas' list whatever its channel says.

### What it tells

- **It tells, and installs nothing.** Of what a list names, one file
  is fetched, and only where something installs it (below): no other
  program, and no address.
- **Of a version above its own, of those it follows, and of no
  other**, where its owner chose every release. A list of its own
  version, or of an older one, is no news.
- **Of a version that mends its own, whatever its owner chose but to
  hear nothing**: that the version it runs has a fault of security, and
  which version mends it. It is the loudest thing the page says, and is
  said on the first page too.
- The page "This server" says which version is out and of which day,
  when the feed was last asked and what it gave, and where an ask
  learnt nothing, why, in a sentence of the server's own. The first
  page says only that a version is out. The log has one line for a
  version that is out, another for one that mends a fault of security,
  and one for a failure, each once; the apps that start the server on a
  Mac and on Windows read the first two, and say them in their menu.

### A newer version, fetched

**Where what started the server can install a release's file, the
server has that file ready.** Today that is the app that starts the
server on Windows, which is a release's setup
([on-windows.md](on-windows.md)), and the app that starts it on a Mac,
where that app can put a newer one in its own place
([on-a-mac.md](on-a-mac.md)): each tells the server so as it starts
it, in a variable (`ECRAN_INSTALLED_BY`: `setup`, `image`;
[configuration.md](../server/configuration.md)). A server at a
terminal, a package's service and a container are told of nothing that
installs, fetch nothing, and say on their page that a newer version is
installed as this one was. **The app on a Mac that cannot replace
itself where it is says that** (`hand`): nothing is fetched for it, and
the page says why the newer version is installed by hand there.

```
 the signed list of 0.2.0, held to the server's keys
     │  the one line of the file installed here, by the name the server
     │  writes itself: ecran-server-0.2.0-windows-amd64-setup.exe
     ▼
 GET https://updates.ecran.live/releases/0.2.0/<that name>
     │  written under no name anything is run by, and never more bytes
     │  than the line says
     ▼
 its size and its SHA-256 are the line's?  no ──▶ thrown away
     │ yes
     ▼
 kept under its name, in the folder "updates" beside the records,
 alone; the log says "version 0.2.0 of the server is fetched"
     │  the owner's press at the page, passed on in a second line
     ▼
 what started the server installs it
```

- **The file is the project's by its line of the list, and by nothing
  else.** The list was held to a key the server was built with; the
  file is held to the list by its size and its SHA-256. Where it was
  fetched from proves nothing: whoever answers in the feed's place,
  without a key, gives a server a file it throws away.
- **The server writes the file's name itself**, from the version it
  read and, of a setup, the processor it runs on (a Mac's image is one
  for both of a Mac's processors), and takes the list's line of that
  very name. No word of the feed's is a file's name or an address.
- **One file, of the version its owner is told of**: every newer
  version where they chose every release, only one that mends the
  version that runs where they chose security fixes, nothing where they
  chose to hear nothing.
- **Fetched as everything the server asks the internet is**
  (`adapters/fetch`): the one host by its exact name, every address a
  connection is made to held to the internet's, no proxy, no redirect
  followed, nothing unpacked. **Never more bytes than the line says**:
  a host that says another length is refused before a byte is written,
  one that goes on is cut at the byte after, and a line that says more
  than 256 MiB is not fetched at all. A fetch has 30 minutes, and one
  that is cut begins anew.
- **Under no name until it was held.** What comes is written into a
  file whose name nothing is run by, in a folder the server opens as a
  root, so that no name leads out of it. It is given its own name only
  once its bytes are the line's.
- **Kept in the folder `updates` in the records' folder, one file at
  the most** ([records.md](../server/records.md)). It goes when the
  server that starts is that version or a newer one, when a newer
  release takes its place, when its owner chooses to hear nothing or
  switches the fetching off, and when it is no longer its line's by its
  bytes, which are read anew at every start and at the press to
  install. The one line of the file is kept in the records with the
  list it is of: a server that starts again holds the file without
  asking anybody.
- **By itself, once its owner is told of the version; an hour after a
  fetch that kept nothing; and at the page's button**, "Fetch version
  …", which is there where the file is not: never two fetches within a
  minute.
- **The server installs nothing, and starts nothing.** It says one line
  of its log when a file is kept, and one more when its signed-in owner
  presses "Install version … and restart": the app that started it
  reads them (`testdata/said`), and does the rest. **The press takes a
  sign-in and no password**: what is installed is a file the project
  signed for, of a newer version than runs, and the press gives the
  server no reach it had not. The page says that an install stops the
  server, and how many plays flow then.

### A newer version, installed by itself

**Where its owner switched that on, the server says the word to install
by itself.** The box is "Install a newer version by itself", on the
page "This server", there only where something installs a newer version
on the server's machine, and not ticked until its owner ticks it.

```
 a version's file is kept, and held to its line of the signed list
     │  the owner ticked "Install a newer version by itself"
     ▼
 no device has played from the server for 30 minutes?   no ──▶ it waits
     │ yes
     ▼
 this version was said by itself before?   yes ──▶ nothing: the button does
     │ no
     ▼
 the file's bytes are read anew and are still its line's?   no ──▶ thrown away
     │ yes
     ▼
 the try is kept in the records: the version, and the moment
     │  the same line of the log as the owner's press
     ▼
 what started the server installs it, asking nobody
```

- **The word is the owner's own, to the letter**: the one line of the
  log that a press at the page writes (`testdata/said/install.txt`).
  What started the server reads one sentence, whoever said it, and acts
  on it as on a press at the page, which asks nobody. The server still
  installs nothing and starts no program.
- **Only of the version its owner is told of, whose file is kept**:
  what is installed by itself is what the button would install, and
  nothing else. An owner who chose security fixes alone has only a
  version that mends the one that runs installed by itself; one who
  chose to hear nothing has nothing fetched, and so nothing installed.
- **Once no device has played from the server for 30 minutes**
  (`domain.InstallQuiet`): an install stops the server, and what plays
  from it is cut. The count of plays says whether one flows, and since
  when none has: the moment the last connection of a play closed, or
  the server's start where none did since. **It is in memory, and of no
  device**: nothing of it is kept, and a server that just started has
  played nothing since its start, so that its 30 minutes begin there.
- **A play is bytes that flow, and the server knows of no pause.** A
  film that is paused is a play for as long as its connection stays
  open, which is a minute after the last byte moved
  ([play.md](play.md)); after that it is none. **A film paused for more
  than half an hour is not held against an install**: a device that
  goes on with it then may find the server away for a moment, and asks
  again.
- **A version is tried once by itself.** The install ends the server,
  so the try is kept in the records, the version and the moment, before
  the word is said: the server that starts after it knows by that
  whether it was installed by itself, and says so on its page, with the
  moment; or that the install left the old server running, and then
  says that, and does not say the word of that version by itself again.
  Else an install that fails would be tried again every half hour. **A
  try that cannot be kept is not made.** The button tries as often as it is
  pressed; a newer release is another version, and is tried.
- **The file is held to its line once more**, by its bytes as they
  stand, as at a press: one that was changed where it is kept is thrown
  away, and nothing is said.
- **Never twice within a minute, whoever said the first**: a press a
  moment ago is not said again by the server.
- **Switching it on takes a sign-in and no password**, as the three
  choices beside it. It gives the server no new reach and no new file:
  what it changes is that nobody presses.

## What this does not answer

- **A list that is withheld.** A feed that goes on giving an old list,
  or none, keeps a server from hearing of a newer version, and of a
  fault of security in its own, and nothing signed runs out. The page
  says when the feed was last asked and what it gave; the release's own
  page is the other place to look.
- **Who asks for the betas, hidden from the feed.** Which of its two
  files a home asks for is seen by whoever serves the feed.
- **The system a server runs on, and the version it is about to be,
  hidden from the feed**, where the server fetches a file. Which file a
  home asks for says both, at each release, whether its owner installs
  it or not. Switching the fetching off at the page tells the feed of
  it only when its owner presses the button; a server that nothing
  installs for asks for no file.
- **A setup changed where it waits, between the server's look and the
  install.** The server reads the file's bytes anew at its start and at
  its owner's press at the page; what runs the setup reads none
  ([on-windows.md](on-windows.md)). Whoever can write to that folder
  runs as the server's own person, and can write to the installed
  programs as well. On a Mac the app in the image is held once more,
  to Apple's signature of the team that signed the app that runs
  ([on-a-mac.md](on-a-mac.md), "A newer version").
- **A fault of security said finer than one number a kind.** A lowest
  safe version says that everything below it has the fault. A fault
  that is in some versions and not in the ones before them is said too
  widely by it, or not at all: which, is a person's to weigh when they
  write the line.
- **A key that is taken, until a release its holder did not make
  replaces it.** Whoever has a key and the feed can announce a version,
  or a fault of security in every version there is. On a server that
  nothing installs for, what they gain is a sentence on a page. **On
  one that fetches, they have a program of theirs fetched, held as the
  project's and offered to its owner to install**: on Windows the
  list's signature is the one thing between the feed and what a home
  installs; on a Mac the app asks the system for Apple's signature of
  the project's team as well. A release
  signed with the spare key, which replaces the key that was taken, is
  what ends that, for the servers that are installed by then.
- **The same, with nobody pressing, where the owner switched on
  installing by itself.** Whoever has a key and the feed then has a
  program of theirs installed in that home once nothing has played for
  30 minutes: on Windows behind the list's signature alone, on a Mac
  behind Apple's signature of the project's team as well. That is what
  the box gives away for a server that keeps itself new, and why it is
  not ticked until its owner ticks it.
- **A pause, known as one.** The server counts bytes. Under a film
  that is paused for longer than 30 minutes and a minute, the server
  may install a newer version by itself.
- **A whole install by itself, seen.** The rule, the count, the try
  and the line are each held by a test; no server of a release was
  seen to install a newer release by its own word.
- **A source that is itself wrong.** The same bytes from a second
  machine show that a program is the tagged commit, and nothing about
  what the commit holds.
- **A release that nobody built again.** The list is signed by the run
  that built its files, on machines of the CI's host. That a file is
  the tagged source is something anybody can hold afterwards, and
  nothing holds before the signature: a machine that built something
  else is found by whoever builds again, and by nobody until then.
- **A tag pushed by the wrong hand**, or a workflow changed on the main
  branch: either makes a release with every signature, public and at
  the feed, and no person is asked. A tag cannot be taken back: a
  release that should not have been made is followed by a newer one.
- **A release's page changed after the run.** Whoever may write to the
  repository can change a page's files; the list at the feed and its
  signature say what the files were, to whoever holds a file to its
  line.
- **The keys that sign, at the CI's host.** Whoever holds an account
  that may change the environment, or the host itself, can sign. The
  spare key is what is left to the project then.
- **The Mac's image, built twice.** It is made on one machine and
  carries the moment Apple signed it: no second machine writes the same
  bytes, and its line rests on the machine that made it. The list's
  signature says that the image is the project's; that it is the source
  can be held for the programs, the packages and what is for Windows
  ([on-a-mac.md](on-a-mac.md)). **Of the image of the app that
  plays, no second machine wrote any part**: nothing inside it is a
  line of the list, it is built by Xcode on the one Mac, and the
  libraries linked into it were built by MPVKit's project and are taken
  as that project published them, held to the hashes its package names.
- **What is inside a signature.** A signed program for Windows is held
  to the built one but for its signature, and nothing here reads the
  signature's own bytes: that it is Microsoft's, made for the project's
  publisher, is Windows' own word.
- **One version for the server and an app.** A release has one version
  and one list, and an app's file is a file of it. A release made for
  an app's sake is a newer version to every server, which says so on
  its page, though the server in it may be the one that runs.
- **The system's own word on a program** (a signature a system's own
  gatekeeper asks for) is beside the list's signature and never in its
  place: Apple's and Microsoft's say who signed, and not that the bytes
  are this release's.
- **What a run has seen, and what none has.** A dry run's own jobs saw
  each signature made and held: Microsoft's on the four files for
  Windows, each held to the one that was built (`windows`); a signed
  setup installed, started and taken away on both processors
  (`installed`); Apple's certificate in the run's keychain, both apps
  notarized and each image taken by the Mac's own gate (`mac`); the
  list signed for a dry run's use and held to the keys' file (`sign`);
  the image for both processors copied with its parts unchanged, and
  the list put at the feed under `dry-run/` and read back (`publish`).
  **A tag's run saw the rest**: a list signed for a release's use, the
  image at the registry under the digest the two files give, the page
  made public, and the list at the feed, read back as a server asks for
  it and held as a server holds it. **Seen by no run**: a stable
  release, and so the names `stable` and `latest` at the registry and a
  newer list put over an older one at the feed, which the script's own
  test holds. **And a server that fetches a release's file**: the
  server's tests fetch from a host of their own, the run reads each
  file back as a server would, and the app on Windows is seen to
  install on a stand-in's lines ([on-windows.md](on-windows.md)); no
  server of a release has fetched a newer release from the feed where
  anything saw it. And by no job at all: a person who opens a
  downloaded image or setup on a machine of their own.
