# Ecran

Ecran is a server you run at home for watching films and series, and the
apps that play from it.

**It is being built, and the two halves speak to each other.** What this
repository holds today is the server, the apps for Apple TV, for a Mac
and for iPhone and iPad, and the brand. The server starts, is made its
owner's by a word it writes into its log, signs its owner in, pairs a
device by a code the device shows, plays the films and episodes in the
folders its owner names at its page, asks the service plugins its
operator runs beside it what else there is to play and passes a
version's bytes on from them to a paired device, takes a file plugin
its owner pastes and approves (one file of JavaScript that gives rows
for a device's first screen, run where it reaches nothing; the page has
the text to give an assistant that is to write one), keeps who watches
and where each of their films stands, so that a film goes on at its
minute on another device, says what a film or a series is (its words
and its pictures, asked of TMDB with a key its owner gives it, and
kept), and tells the home's network that it is there. An app finds it
there, is paired with it, shows its library, plays what it has and says
in plain words why something cannot play yet. What installs the server
from one file is written for a Mac, for Windows and for Linux, and is
built by a script here. **The releases so far are betas**: the server
for a Mac, for Windows and for Linux, and Ecran for a Mac, on
[the releases page](https://github.com/ecran-live/ecran/releases). No
app is in a store, and the apps for other devices are not written.

## What is here

- **The server** ([apps/server/core](apps/server/core/README.md)), in Go: one
  program and one folder of records. So far the first start, the
  owner's sign-in, pairing a device, asking service plugins and playing
  what they give, playing a folder of films and series, letting a guest
  in by a link, keeping who watches, where each of their films was
  left, the history of their plays, their list and what they chose, so
  that each follows them to another device, the catalogue (what an app
  shows of a title, asked of TMDB with a key its owner gives at the
  page, and kept: [docs/server/tmdb.md](docs/server/tmdb.md)), what a
  press of Play does for whoever watches, file plugins run in a box,
  the text an assistant writes one from, and its owner's pages for all
  of it, with what each is there against written
  down ([docs/spec](docs/spec)), how it is installed from one file
  ([docs/server/installing.md](docs/server/installing.md)) and how it
  is run at a terminal ([docs/server/running.md](docs/server/running.md)).
- **What installs the server**, a system each: on a Mac an app in the
  menu bar that starts it ([apps/server/macos](apps/server/macos/README.md));
  on Windows an app in the tray that is its own setup
  ([apps/server/windows](apps/server/windows/README.md)); on Linux a
  package that brings the server's service, and the image of a
  container ([docs/spec/on-linux.md](docs/spec/on-linux.md)). Each is a
  file of a release, which a script builds to the same bytes on every
  machine (`tools/release.sh`,
  [docs/spec/releases.md](docs/spec/releases.md)). The releases so far
  are betas.
- **The contract** ([packages/contract](packages/contract/README.md)):
  what an app asks a server, and what a server asks a service plugin,
  as two OpenAPI documents, a schema a kind and example answers that
  the server's tests and every app's read.
- **A file plugin of the project's own**
  ([plugins/prize-winners](plugins/prize-winners/README.md)): four rows
  of films that won a prize, from Wikidata. It is the file that works
  in the text an assistant is given.
- **The Apple TV app** ([apps/client/apple-tv](apps/client/apple-tv/README.md)): a
  home page with what was being watched and rows to browse, a title's
  page with one button that plays it, a player that says in plain words
  what it waits for, a search, a list, profiles, and a row on the Apple
  TV's home screen. Its README is its design record: what each screen
  does, how it is built, and why a number is what it is.
- **The Mac app** ([apps/client/mac](apps/client/mac/README.md)): it finds a server,
  is paired with it by a code, or makes a new server its owner's by the
  server's word with nothing readable on the network, and shows its
  library in a window, under
  a pointer and a keyboard: a title's page and its versions, a search,
  a list, profiles, settings in a window of their own, and a player
  with a Mac's manners. A script builds it for other Macs as a signed
  disk image, a file of a release (`tools/release.sh mac-app`); its
  README says what is still to come.
- **The app for iPhone and iPad** ([apps/client/ios](apps/client/ios/README.md)),
  one app for the two: it finds a server, is paired with it by a code
  or makes a new one its owner's as the Mac's app does, and shows its
  library under a finger, with a bar of tabs on an iPhone
  and a side bar on an iPad: a title's page and its versions, a search,
  a list, the history of a person's plays, profiles, settings, and a
  player with a phone's manners. It was run in simulators alone, and no
  build of it is made for others; its README says what is not built.
- **The Swift packages under the three**: `packages/apple-kit`, everything
  of the apps for Apple's devices that is not a view, and
  `packages/apple-player`, the playback engine over libmpv.
- **The brand** (`packages/brand`): the mark, the wordmark, the font
  and the colours, for every platform to draw from.
- **The scan** (`tools/scan.sh`, with the git hooks that run it): what
  stands before every commit.

## What Ecran is not

Ecran comes with no films, no series and no list of where to find them.
It hosts nothing and the project runs no service: each copy is run by
its owner, on their own machine, with their own accounts and keys.
Whoever runs Ecran answers for what they play with it, for the law
where they live, and for the terms of every service they point it at.

Ecran is not affiliated with Stremio, TMDB, Trakt, Wikidata or any
streaming service, nor endorsed or certified by them. Their names and
marks belong to their owners.

- This product uses TMDB and the TMDB APIs but is not endorsed,
  certified, or otherwise approved by TMDB.
- Ecran uses Trakt but is not endorsed or certified by Trakt.

## Working on it

Needs Node 22 or newer, pnpm 10 and Go (the server names the version
it is built with, and a Go from 1.21 on fetches it by itself). The
apps need a Mac with Xcode; each one's README has the commands that
build it and run it: the Apple TV's
([apps/client/apple-tv](apps/client/apple-tv/README.md), "Build and
test"), the Mac's ([apps/client/mac](apps/client/mac/README.md), "Build
and run") and the iPhone's and iPad's
([apps/client/ios](apps/client/ios/README.md), "Build and run").

```bash
pnpm install          # also points git at the hooks in tools/hooks
pnpm turbo test       # the tests of every package (the Swift package's on a Mac)
pnpm turbo typecheck
pnpm turbo lint       # each package's own lint: the server's gofmt and go vet
pnpm biome check .    # lint and format, for what is not Go or Swift
```

Before every commit a scan looks for keys and tokens in what is staged
and in the message (`tools/scan.sh`, run by the hooks). It needs
[gitleaks](https://github.com/gitleaks/gitleaks) installed.

## Reporting and contributing

A fault or an idea is an [issue](https://github.com/ecran-live/ecran/issues);
a vulnerability is reported in private ([SECURITY.md](SECURITY.md)).
Pull requests are not taken for now:
[docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) says why, and how the
repository is worked on.

## Licence

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE); what
Ecran uses that others wrote is in
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
