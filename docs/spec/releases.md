# A release, and a newer version

What a release is (the server, and the app for a Mac beside it), what
proves that one is the project's, and how a server that is a release
tells its owner that a newer one is out, and that the one it runs has a
fault of security. It tells, and installs nothing.

```
 a tag, v0.1.0
     │  the CI builds the server for six systems, and what a Windows and a
     │  Linux machine install it from, and writes their list: each file's
     │  name, size and SHA-256, under the version
     ▼
 a draft: the programs, the setups for Windows, the packages and images
 for Linux, one list, no signature
     │  a second machine builds the same commit and holds its list
     │  equal to the CI's, byte for byte (tools/release.sh same)
     ▼
 the list signed, by a person, with a key that is at no host of code
     │  ssh-keygen -Y sign -n ecran-release
     ▼
 the release: those files, the list, its signature
     │  the newest list of each kind and its signature, as one file, at the
     │  update feed: stable.txt, beta.txt
     ▼
 a server that is a release asks the feed once a day, holds the answer to
 the keys it was built with, and says "version 0.2.0 is out" on its page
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
- **A server told of a version that does not exist**, or sent to fetch
  one, by whoever answers in the feed's place.
- **A beta told to somebody who follows the stable releases**, by a
  list that is signed, and is of the other kind.
- **A fault of security that a server's owner never hears of**, or an
  alarm raised by whoever answers in the feed's place.
- **An old list given again**, signed as it ever was, to a server that
  started a moment ago and remembers nothing.
- **A feed that learns who runs a server**, which version, and when
  they are at home.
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
nothing in them names the machine. So `same` holds them with the
programs. **And the setups for Windows**: each is a Go program as the
server is, of a module beside the server's, built the same way with the
same Go, the program built a moment before taken into it
([on-windows.md](on-windows.md), "The setup and the release's list").

So a signature never rests on the CI alone. **A list is signed only
after a second machine built the same commit and wrote the same list**
(`tools/release.sh same <version> <the CI's list>`). And anybody can do
the same later: a program whose hash is in a signed list is the tagged
source, built as the script builds it.

## The signature

The list is signed with OpenSSH's own tool, by an Ed25519 key:

```bash
ssh-keygen -Y sign -f <the key> -n ecran-release ecran-0.1.0.txt   # writes ecran-0.1.0.txt.sig
```

- **By a person, each release.** The key is in a file under a
  passphrase, on that person's machine. It is in no repository, not at
  the host of the code and not in the CI: whoever takes those can
  build and publish, and cannot sign.
- **Two keys are trusted**: the one in use, and a spare that is kept
  elsewhere and signs nothing while the first is there. A key that is
  lost is replaced by a release the other one signs; a server built
  before it trusts that release.
- **For this use alone.** A signature names what it was made for, its
  namespace, and that name is inside what is signed. Only
  `ecran-release` holds a list; a signature the same key made of the
  same bytes for anything else does not.
- **The keys are one file**,
  [`apps/server/core/internal/signed/keys`](../../apps/server/core/internal/signed/keys),
  a line a key as OpenSSH's file of allowed signers has them. The
  server is built with it, and `tools/release.sh held` hands the same
  file to OpenSSH: there is no second list of keys to differ from it.
  A build whose file names no key trusts no list.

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

## How a release is made

1. A tag `v0.1.0` is pushed. The CI
   ([release.yml](../../.github/workflows/release.yml)) builds the
   programs and the list from it and makes a draft release of them,
   with no signature. Its build restores no cache.
2. On a second machine, at the tagged commit:
   `tools/release.sh same 0.1.0 ecran-0.1.0.txt`, over the list the
   draft holds. It builds the six programs again from a clean clone and
   says whether its list is the same: the six programs, the setups for
   Windows, and the packages and images for Linux.
3. On a Mac, over the folder the six programs are in:
   `tools/release.sh mac 0.1.0 <the folder> <a Developer ID> <a notary's profile>`.
   It holds the two macOS programs to their lines of the list, makes
   the app and its image from them, has Apple sign for both, and writes
   the image's line into the list. And for the app that plays, at the
   same commit:
   `tools/release.sh mac-app 0.1.0 <the folder> <a Developer ID> <a notary's profile>`.
   It builds the app from a clean clone, holds it, has Apple sign for it
   and its image, and writes that image's line into the list too.
4. Only then the list is signed, as above; the list, its signature and
   the two images are added to the draft, which is published.
5. The newest list, with its signature's lines after it, is put at the
   update feed as one file, at the address of its kind.

The workflow can also be run by hand, with a version typed: the same
build, its files kept with the run for a day, and neither a tag nor a
release.

**A beta is built by the same word of the script**
(`tools/release.sh build 0.1.0-beta.1 <a folder>`), and its list is
written and held the same way. The workflow is started by a stable
release's tag alone.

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

Until its owner chooses, a server is told of every release of the kind
it is itself: one that was installed as a beta follows the betas.
Neither choice is an act that widens the server, and neither asks for
the password again: they change what the server tells, and which of the
feed's two files it asks for. **Where `ECRAN_UPDATES=off` is set it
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

- **It tells, and installs nothing.** Nothing a list names is fetched:
  not a program, not an address.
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

## What this does not answer

- **A list that is withheld.** A feed that goes on giving an old list,
  or none, keeps a server from hearing of a newer version, and of a
  fault of security in its own, and nothing signed runs out. The page
  says when the feed was last asked and what it gave; the release's own
  page is the other place to look.
- **Who asks for the betas, hidden from the feed.** Which of its two
  files a home asks for is seen by whoever serves the feed. Every server
  asking for both would hide it for as long as no file of a release is
  fetched from the same feed, and no longer.
- **A fault of security said finer than one number a kind.** A lowest
  safe version says that everything below it has the fault. A fault
  that is in some versions and not in the ones before them is said too
  widely by it, or not at all: which, is a person's to weigh when they
  write the line.
- **A key that is taken, until a release its holder did not make
  replaces it.** Whoever has a key and the feed can announce a version,
  or a fault of security in every version there is; since the server
  installs nothing, what they gain is a sentence on a page.
- **A source that is itself wrong.** The same bytes from a second
  machine show that a program is the tagged commit, and nothing about
  what the commit holds.
- **The Mac's image, built twice.** It is made on one machine and
  carries the moment Apple signed it: no second machine writes the same
  bytes, and its line is the one line of a list that rests on the
  machine that made it. The list's signature says that the image is the
  project's; that it is the source is shown for the six bare programs
  alone ([on-a-mac.md](on-a-mac.md)). **Of the image of the app that
  plays, no second machine wrote any part**: nothing inside it is a
  line of the list, it is built by Xcode on the one Mac, and the
  libraries linked into it were built by MPVKit's project and are taken
  as that project published them, held to the hashes its package names.
- **One version for the server and an app.** A release has one version
  and one list, and an app's file is a file of it. A release made for
  an app's sake is a newer version to every server, which says so on
  its page, though the server in it may be the one that runs.
- **The system's own word on a program** (a signature a system's own
  gatekeeper asks for) is beside the list's signature and never in its
  place: Apple's says who signed, and not that the bytes are this
  release's. A setup for Windows carries none: Windows says of it that
  its publisher is unknown ([on-windows.md](on-windows.md)).
