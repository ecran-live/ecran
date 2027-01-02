# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Ecran: a server run at home for watching films and series, and the apps
that play from it. A pnpm and Turborepo monorepo under the Apache
License 2.0, and public.

**The server has begun, and the Apple TV app speaks to it.** What the
repository holds is the beginning of the server in Go (`apps/server/core`:
the first start, the owner's sign-in, pairing a device by a code,
letting a guest in by a link, keeping who watches (the profiles of the
home's people and of a guest's), where their films and episodes
stand, the history of their plays, their lists and what they chose,
asking the service plugins its operator
names what there is to play, passing a version's bytes on from them,
playing by itself the folders its owner names at the page or its
operator in a variable, telling the home's network that it is there and
its owner whether it is found, the file plugins its owner pastes and approves, each run in a box and
fetched for by the server, the text an assistant is given to write one
from, asking the project's update feed whether a newer version of it is out,
by the channel its owner chose, and saying loudly when the one it runs has a fault of security,
having that newer version's setup ready where the app on Windows started it, fetched and held to the signed list,
the catalogue (what an app shows of a title, asked of TMDB with a key
its owner gives at the page, and kept), what a press does (what a
profile has to go on with, what plays next, what it has finished, said
from its places and the catalogue),
and its owner's pages for all of it), a file plugin of the project's
own (`plugins/prize-winners`),
the contract it, the apps and a plugin speak (`packages/contract`: what
a server is, a pairing, a device, versions, skip, started, rows, play,
profiles, places, the history, a list, the choices, a title and its
pictures, what a press does; and a plugin's side), the Apple TV app, which finds a server, pairs with
it, shows its rows and plays from it, the Mac app
(`apps/client/mac`: it finds a server, pairs with it, shows its library and
plays from it, and is built for other Macs as a signed image, with what puts a newer version in its place inside it; a release of it asks the update feed for a newer version of itself), the app for iPhone and iPad
(`apps/client/ios`: it finds a server, pairs with it, shows its library
and plays from it), the Swift packages they are built over
(`packages/apple-kit`, and the playback engine, `packages/apple-player`),
a stage to try an app against (`apps/server/core/cmd/ecran-stage`), the
brand, the scan, and how a
release of the server is built and proved, the app that starts the
server on a Mac (`apps/server/macos`), what a Linux machine installs
the server from: a package that brings its service, and the image of a
container (`apps/server/core/internal/linux`), and the app that starts the
server on Windows, which is its own setup (`apps/server/windows`).

The code is being carried in, piece by piece, from a private repository
where the product grew under another name. Until a piece is carried,
its folder does not exist here.

## Commands

```bash
pnpm install          # needs pnpm 10 and Node 22 or newer; also sets core.hooksPath to tools/hooks
pnpm turbo test       # the tests of every package
pnpm turbo typecheck
pnpm turbo lint       # each package's own lint: the server's gofmt and go vet
pnpm turbo build
pnpm biome check .    # lint and format, for what is not Go or Swift
pnpm lint:fix
tools/scan.sh         # the scan (below), over the files and the whole history
tools/release.sh same 0.1.0 <a list> <a folder>   # a release built again from a clean clone, and held to its list: a file nobody signed by its line, a program for Windows out of the folder the release's files are in, by what is under Microsoft's signature
tools/release.sh setups 0.1.0 <a folder>  # the two setups for Windows alone, over the two programs for Windows in the folder: a release's are built between Microsoft's two signatures
tools/release.sh sign <a list> <a key>    # a list signed by OpenSSH's own tool; `dry-run` after them signs for a use no server takes
(cd apps/server/windows && go run ./cmd/same-but-signed <a signed program> <the one built>)   # a signed program for Windows held to the one that was built
tools/release.sh held <a list> <its .sig> # a release's list held to the project's keys, by OpenSSH's own tool
tools/release.sh feed <a list> <its .sig> # what the update feed gives of a release, written out: the list, and its signature's lines after it
tools/release.sh over <what stands | none> <a feed's file>   # whether a feed's file is put where another stands: `put`, `same`, or refused over a newer one
tools/release.sh fetched <a list>         # the files of a list that are fetched from the update feed, a name a line: those a server fetches, and the image Ecran on a Mac fetches for itself
tools/release.sh together 0.1.0 <a folder> <a file>   # the two images for Linux in the folder as the one a registry is handed, and its digest
tools/release.sh page 0.1.0 <a list>      # what a release's page says, with the release's own words under it
tools/release.sh mac 0.1.0 <a folder> <a Developer ID> <a profile>   # on a Mac: the app and its image, from a release built into the folder; `none` for the profile sends nothing to Apple; a keychain other than the login's is named last
tools/release.sh mac-app 0.1.0 <a folder> <a Developer ID> <a profile>   # on a Mac: Ecran itself, the app that plays, and its image, built from a clean clone of the commit that is checked out; `none` and a keychain the same way
packages/apple-player/licences.sh         # the licence texts of what the player's package links, fetched anew from each library's own source
packages/apple-player/licences.sh held    # the same folder held to its list, asking nobody
sudo tools/installed.sh package <a folder>   # on a Linux machine that is thrown away after, the CI's: a release's package installed by apt, removed, purged, each held; never where a server is kept
tools/installed.sh image <a folder>          # where Docker is, on Linux: a release's image loaded, run and removed
powershell -ExecutionPolicy Bypass -File tools/installed.ps1 <a folder>   # on a Windows machine that is thrown away after, the CI's: a release's setup installed, started and taken away, each held; `signed` after the folder where Microsoft signed it; never where a server is kept

pnpm --filter @ecran/brand test         # one package's tests

pnpm --filter @ecran/server test        # the server's tests: `go test -race ./...` in apps/server/core
pnpm --filter @ecran/contract test      # the contract held to itself: schemas, examples, the document
(cd apps/server/core && go test -race -run TestTheHostIsHeld ./internal/web)    # one test
(cd apps/server/core && go build -o dist/ecran-server ./cmd/ecran-server)       # the program
(cd apps/server/core && go build -o dist/ecran-standin ./cmd/ecran-standin)     # the stand-in plugin
(cd apps/server/core && go test -tags budget -run TestBudgets -v -timeout 15m ./cmd/ecran-server)  # a play's budgets, measured; no test runs it
(cd apps/server/core && go test ./internal/adapters/box)                        # the box without the race detector: its slowest attacks run only so
(cd apps/server/core && go generate ./internal/adapters/box/qjs)                # the interpreter's Go source, made anew; the CI holds it equal

pnpm --filter @ecran/server-macos test  # the tests of the app that starts the server on a Mac (`swift test` in apps/server/macos; on a Mac)

pnpm --filter @ecran/server-windows test   # the tests of the app that starts the server on Windows: `go test -race ./...` in apps/server/windows, on any system; Windows' own calls are tested on Windows, which is the CI's
(cd apps/server/windows && GOOS=windows go vet ./...)                       # that the rest of it builds
(cd apps/server/windows && go run ./cmd/make-resource)                      # the app's picture and words as the linker takes them, made anew; a test holds the kept files equal

pnpm --filter @ecran/apple-kit test     # the Swift package's tests (`swift test` in packages/apple-kit; on a Mac)
pnpm --filter @ecran/apple-tv icons     # the app's images, drawn anew from packages/brand
(cd apps/client/apple-tv && xcodegen)          # Ecran.xcodeproj, after a file was added or removed there
xcodebuild -project apps/client/apple-tv/Ecran.xcodeproj -scheme Ecran-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation) (at 1080p)' \
  -derivedDataPath apps/client/apple-tv/build/DerivedData build

pnpm --filter @ecran/mac e2e            # the Mac app's end-to-end spec, against a stage it starts: takes the pointer and the keyboard for a minute (on a Mac)
pnpm --filter @ecran/mac e2e:kit        # the Swift package's ways to a server, against a stage it starts: seconds, and no screen (on a Mac)
pnpm --filter @ecran/mac icons          # the Mac app's images, drawn anew from packages/brand
(cd apps/client/mac && xcodegen)               # the Mac app's Ecran.xcodeproj, after a file was added or removed there
xcodebuild -project apps/client/mac/Ecran.xcodeproj -scheme Ecran-macOS \
  -destination 'platform=macOS' -derivedDataPath apps/client/mac/build/DerivedData build

pnpm --filter @ecran/ios e2e            # the iPhone's and iPad's end-to-end spec, in a simulator, against a stage it starts: takes nothing of the Mac's screen (on a Mac)
pnpm --filter @ecran/ios icons          # that app's images, drawn anew from packages/brand
(cd apps/client/ios && xcodegen)               # that app's Ecran.xcodeproj, after a file was added or removed there
xcodebuild -project apps/client/ios/Ecran.xcodeproj -scheme Ecran-iOS \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.6' \
  -derivedDataPath apps/client/ios/build/DerivedData build

pnpm --filter @ecran/flutter test       # the Flutter app's kit and its pages under a remote: `flutter test` in apps/client/flutter/kit and in apps/client/flutter, where Flutter is installed; seconds, no device
(cd apps/client/flutter/kit && flutter analyze)
(cd apps/client/flutter && dart tool/make_icons.dart)    # the Flutter app's banner and icon for Android, written anew from packages/brand
(cd apps/client/flutter && flutter build apk --debug)     # the Flutter app for Android: it needs Android's SDK and a Java
(cd apps/client/flutter && swift tool/known_pictures.swift)   # on a Mac: the pictures the Flutter kit's encoder is held to, made anew by macOS's own encoder
apps/client/flutter/tool/kit-against-a-stage.sh   # the kit's ways to a server, against a stage it starts: seconds, no device; it needs Go and Flutter
```

## Layout

```
ecran/
├─ apps/
│  ├─ client/                        the apps that play, a folder a device
│  │  ├─ apple-tv/  @ecran/apple-tv  the Apple TV app: one Xcode project, over packages/apple-kit
│  │  │  ├─ tvOS/                    the Apple TV's views and wiring
│  │  │  ├─ TopShelf/                the row on the Apple TV's home screen
│  │  │  ├─ UITests/                 the remote's tests of the app, in the simulator
│  │  │  └─ Config/  project.yml     build settings; the project is made by xcodegen
│  │  ├─ mac/       @ecran/mac       the Mac app: one Xcode project, over packages/apple-kit
│  │  │  ├─ macOS/                   the Mac's views and wiring
│  │  │  ├─ Installer/               the one file of the installer: what puts a newer version in the app's place
│  │  │  ├─ UITests/                 the app's end-to-end spec, and what starts a stage for it and for the package's tests against one
│  │  │  └─ Config/  project.yml     build settings; the project is made by xcodegen
│  │  ├─ ios/       @ecran/ios       the app for iPhone and iPad: one Xcode project, over packages/apple-kit
│  │  │  ├─ iOS/                     the iPhone's and the iPad's views and wiring
│  │  │  ├─ UITests/                 the app's end-to-end spec, in a simulator, and what starts a stage for it
│  │  │  └─ Config/  project.yml     build settings; the project is made by xcodegen
│  │  ├─ flutter/   @ecran/flutter   the app in Flutter, for Google TV first, then Android phones, Windows and Linux: its kit, the pages of a first launch, and the library's
│  │  │  ├─ kit/                     everything that is not a page: a Dart package that names no Flutter
│  │  │  └─ android/                 what Android is handed: the manifest, the Kotlin behind the three doors, the pictures
│  │  └─ web/  tizen/  webos/                           later
│  └─ server/                        the server, and what starts it on a system
│     ├─ core/      @ecran/server    the server: a Go module, `ecran.live/server`
│     │  ├─ cmd/ecran-server/        the composition root, and the one reader of the variables
│     │  ├─ cmd/ecran-standin/       the stand-in plugin, to run beside a server
│     │  ├─ cmd/ecran-linux/         what writes a release's package and container's image for Linux, and the image a registry is handed
│     │  ├─ cmd/ecran-stage/         a server to try an app against, for an app's end-to-end spec
│     │  └─ internal/                domain, acts, adapters, contract, web; cpace, the pairing's proof; signed, a release's; linux, a release's package and image, with the service's unit; standin (and the tests' doubles)
│     ├─ macos/     @ecran/server-macos  the server on a Mac: the app in the menu bar that starts it, a Swift package
│     │  ├─ Sources/Piece/           everything that is not the menu
│     │  ├─ Sources/ServerApp/       the menu and the wiring
│     │  └─ Config/                  the bundle's Info.plist; the icons, drawn from packages/brand at each build
│     └─ windows/   @ecran/server-windows  the server on Windows: the app in the tray that starts it and installs itself, a Go module, `ecran.live/server-windows`
│        ├─ cmd/ecran-server-windows/  the wiring, and the picture and words the linker takes in
│        ├─ cmd/make-resource/       what writes those
│        ├─ cmd/server-standin/      a stand-in for the server, which the CI's script puts in its place
│        └─ internal/                piece, everything that is not a call of Windows'; child, the server as the app's child; win, Windows' own calls; inside, the server a setup carries; resource
├─ packages/
│  ├─ apple-kit/   @ecran/apple-kit EcranKit, the Swift package under the apps for Apple's devices: everything that is not a view
│  ├─ apple-player/ @ecran/apple-player  EcranPlayer, the Swift package of the playback engine over libmpv
│  ├─ brand/       @ecran/brand     the mark, the wordmark, the font, the colours; and the marks of others that an app must show
│  ├─ contract/    @ecran/contract  what an app asks a server, and a server a plugin: two OpenAPI documents, schemas, examples, vectors
│  ├─ i18n/  spec/  core/  ui/                         later
│  ├─ plugin-sdk/  @ecran/plugin-sdk  for those who write a plugin; later
├─ plugins/                          the plugins the project itself ships
│  └─ prize-winners/                 a file plugin: its one file, and its page
├─ tools/
│  └─ scan.sh  hooks/  release.sh    the scan and the git hooks that run it; a release's programs and their list
│     signed.ps1                     Windows' own word on a program that was signed, read back by the release's run
│     release-safe.txt               the lowest safe versions a release's list is written with, a person's to raise before a tag
│     installed.sh  installed.ps1    a release's package and image, and its setup for Windows, installed on a machine the CI throws away
├─ docs/                             how the repository is worked on
│  ├─ releases/                      a release's own words, a version a file, written before its tag
│  ├─ server/                        how the server is installed and run, its variables, what it keeps, what it asks the update feed
│  └─ spec/                          what the server does and against what, a subject a file
├─ .github/                          the CI's workflow, the Mac's job of it, the release's, the two issue forms
└─ package.json  pnpm-workspace.yaml  turbo.json  biome.json  tsconfig.base.json
   LICENSE  NOTICE  THIRD-PARTY-NOTICES.md  README.md  CLAUDE.md
   SECURITY.md  CODE_OF_CONDUCT.md
```

**A folder is made when its first file is, not before.** Of the above,
`apps/client/apple-tv`, `apps/client/flutter`, `apps/client/ios`, `apps/client/mac`, `apps/server/core`, `apps/server/macos`, `apps/server/windows`, `packages/apple-kit`, `packages/apple-player`, `packages/brand`, `packages/contract`,
`plugins/prize-winners`, `tools/` (the scan, the hooks, the release's
script and the one that installs what it built), `docs/`,
`.github/` and the files at the root exist so far. The
workspace (`pnpm-workspace.yaml`) names `apps/*/*` and `packages/*`: a
package made under another folder adds that folder there.

Dependencies run from `apps/` to `packages/`, never the other way;
nothing depends on a tool. The Swift app and the Go server each have a
thin `package.json` so that `pnpm turbo test` runs their tests with
the others', and so have the Mac's app for the server and the one for Windows. The server's tests read the contract's files and the brand's, so
`@ecran/server` names `@ecran/contract` and `@ecran/brand`; and they hold the keys an app carries to the server's own, so it names `@ecran/apple-kit` too; the app for Windows draws its picture from the brand's numbers, so `@ecran/server-windows` names `@ecran/brand`. The Swift package's tests read the contract's files too, so `@ecran/apple-kit` names `@ecran/contract`, and the Apple TV app is built over the package, so `@ecran/apple-tv` names `@ecran/apple-kit`; the Mac app is built over it too and draws the brand from its files, so `@ecran/mac` names `@ecran/apple-kit` and `@ecran/brand`. Both apps play through the player's package, so each names `@ecran/apple-player`, which names `@ecran/apple-kit`; and the Mac app's end-to-end spec starts the server's stage, so `@ecran/mac` names `@ecran/server`. The app for iPhone and iPad is built over the kit, draws the brand from its files and starts the stage for its spec, so `@ecran/ios` names `@ecran/apple-kit`, `@ecran/brand` and `@ecran/server`; and it plays through the player's package, so it names `@ecran/apple-player` as the other two. The Flutter app's kit is held to the contract's files too and starts the server's stage for its tests against one, so `@ecran/flutter` names `@ecran/contract` and `@ecran/server`; its colours are held to the brand's file by a test, so it names `@ecran/brand`.

## The docs

`docs/CONTRIBUTING.md` (issues are taken, pull requests are not, and
how the repository is worked on) and the app's README
(`apps/client/apple-tv/README.md`), which is the app's design record: a
change to a screen changes its section there. The Mac app's README
(`apps/client/mac/README.md`) is its design record the same way, and says what
a Mac does differently and what is not built yet: a page that is made
leaves "Not built yet" there. The README of the app for iPhone and iPad
(`apps/client/ios/README.md`) is its design record the same way. What a build fetches
that others wrote is in `THIRD-PARTY-NOTICES.md`, at the root: a
dependency added or changed changes it, and where an app links it, the
list and the texts a built app carries too
(`packages/apple-player/Licences`). The server's docs change with
the server, in the same commit: how it is installed from a release's
one file (`docs/server/installing.md`: what an install shows or asks
that changes, changes there), how it is run at a terminal
(`docs/server/running.md`), every `ECRAN_…` variable in one table
(`docs/server/configuration.md`), what it keeps and for how long
(`docs/server/records.md`), and what it does and against what, a
subject a file (`docs/spec`; how the owner's pages are drawn, `docs/spec/pages.md`: a page that is drawn anew changes it); `SECURITY.md` says how the server is
meant to be run. A page for every outside service the server asks by
itself is written when it asks one: today it asks two, the project's
own update feed, whether a newer version is out
(`docs/server/the-update-feed.md`), and TMDB, what a film or a series
is, once its owner gave it a key (`docs/server/tmdb.md`). What the app that starts the
server on a Mac does, and why, is a page of the spec
(`docs/spec/on-a-mac.md`) and the app's own README
(`apps/server/macos/README.md`); what a Linux machine installs, the
service's unit line by line, and how a container of the server is run,
is another (`docs/spec/on-linux.md`); and what a Windows machine
installs, what the app there does and why, and what of it no person
ran, a third (`docs/spec/on-windows.md`) and that app's own README
(`apps/server/windows/README.md`). A service
plugin is no outside service: it is the operator's own program
(`docs/spec/plugins.md`); and the hosts a file plugin is fetched for
are its owner's choice, approved one by one
(`docs/spec/file-plugins.md`). A file plugin of the project's own has
its page beside it (`plugins/prize-winners/README.md`): who it asks,
and what they see of a home.
**A doc and a comment say what is so
and why**, never who, when or where: no date, no person, no machine of
anybody's own.

## The server

`apps/server/core` is new code, not carried: rule 3 does not bind it. Its
README (`apps/server/core/README.md`) has the layers and their rules;
`docs/spec` has what each safeguard is there against.

- **Go's standard library and `golang.org/x/crypto`, and nothing
  else.** Another dependency is asked for, never added in passing.
  (`golang.org/x/sys` comes with `x/crypto`; and
  `golang.org/x/crypto/x509roots/fallback`, a module of its own in
  `x/crypto`'s repository, was asked for and is the one more: the
  authorities a host's certificate is held to where a system has none.)
  One piece of Go's own,
  which Go keeps to itself, is a copy: `internal/cpace/field`, held
  equal to the building Go's by `TestTheCopyIsGosOwn`. When a newer Go
  changes it, copy it anew as its README says; never edit it. **And one
  piece of somebody else's is source a tool made**:
  `internal/adapters/box/qjs/qjs.go`, QuickJS-NG's own build for
  WebAssembly turned into Go, which imports the standard library alone.
  No module is added for it, and its tool is in no `go.mod`. The CI
  makes it again from the module beside it and fails when the two
  differ; it is made anew as its README says, never edited. That file
  is the whole of the exception.
- **Four layers, inwards only**: `web` → `acts` → `domain` ← `adapters`.
  `domain` is pure (the time is handed in); `web` decides nothing about
  an owner or a password; `cmd/ecran-server/main.go` is the one place
  that knows which adapter a port was given, and `config.go` beside it
  the one reader of the environment.
- **Every route is one line of `web.Server.Routes`**: a method, a
  path, a door. A `GET` changes nothing. A route behind an open door
  (`Nobody`, `AnyDevice`) fails `TestOnlyTheNamedRoutesAreOpen` until
  it is named there with why it may be open.
- **The owner's pages are drawn by the server, from one style sheet, and
  nothing runs in the browser** (`docs/spec/pages.md`): no script, no
  picture or font fetched, no style on an element, which the policy and
  `TestThePagesHoldNoScript` hold. What a page draws is in its own text
  (`templates/marks.html`): the brand's mark and word, held equal to
  `packages/brand` by a test, the word as outlines; and icons drawn here,
  never a set of somebody else's. **A page of the owner's has the ways
  beside it; a page anybody is shown stands alone**, by its name in
  `ways` (`page.go`), and a test holds that. A colour is said in
  `static/style.css` once for light and once for dark, and a test holds
  each pair that is read against another to WCAG's 4.5 and 3 to 1: the
  brand's violet is under that for small words, and is not used for them;
  a button's ground, a link and the three states' colours are
  `packages/brand`'s, held equal by a test.
  A front-end library, a font or a build step for the pages is a
  dependency, asked for like any other. **The first page is the server at
  a glance, and decides nothing**: each part of it is what an act answered
  the signed-in owner (`overview_page.go`). **It says which devices play
  now and from where, never what** (`acts.Devices.Playing`, read from the
  count of plays): nothing of it is kept, and the records still hold of a
  device's use the day and no more. **A list is rows in a card, the
  devices under whose they are** (`groupsOf`): a device whose guest is
  not there is listed apart, never among the owner's. **A time is said by
  the domain, as a person says it, where the server is**
  (`domain.SaidDay`, `SaidMoment`, the moment and the place handed in): no
  page writes an hour by itself, and a test holds that. **Every page of
  the owner's says which server it is and whether it is found**: `draw`
  is given the call, and asks the act again at each page.
- **A route is the page's or an app's, by its door.** The page's are
  held by the origin and the owner's cookie; an app's (`AnyDevice`,
  `ADevice`) by a device's credential or a pairing's own bounds, and
  are read only as JSON. No cookie is read on an app's route, and no
  credential on the page's.
- **The pairing's arithmetic is held to the vectors** in
  `packages/contract/vectors`, which an app's code is held to as
  well. Those files change only when the pairing itself is meant to
  change, which every paired app then has to follow.
- **A server with no owner is made somebody's from an app with nothing
  in the clear** (`docs/spec/first-start.md`, "From an app";
  `acts/first_device.go`): the pairing's proof over what the server kept
  of the word, on a channel of its own (`cpace.AskFirstStart`), held to
  `vectors/first-start.json` as an app's code is. **An answer is a try
  until its proof comes** (`FirstStart.Guessed`, `Proved`), counted with
  the page's; one answer a proof, one device a first start, at home
  alone (`Route.AtHomeAlone`), every refusal the same word. **It pairs a
  device and makes no owner**: the word and a password at the first
  start's own page do, as ever. `GET /v1/server` still tells nobody
  whether a server has an owner; `GET /v1/first-start` says it at home
  alone. **A password's field says what it is to a password manager, and
  the three pages where the owner's is chosen or signs in carry a user
  name the server reads nowhere** (`TestAPasswordManagerFindsThePasswordFields`).
- **What is under `/v1` is in `packages/contract/openapi.json`, and
  the other way round** (`TestTheDocumentAndTheRoutesAreEqual`); what
  the server asks a plugin is `plugin-openapi.json`
  (`TestThePluginsDocumentIsWhatTheServerAsks`). A new kind is a
  schema, good and bad examples, a path in the document, a Go type in
  `internal/contract` and a route, together.
- **A guest is a person with devices under them**
  (`docs/spec/guests.md`): what they see is looked up at every use, through
  `acts.Guests.held`, and a new thing a device may ask is held the same
  way. A device whose guest is not there is nobody's, never the owner's. A
  link is looked at and used up in one step of the records
  (`AddInvited`), and is taken over HTTPS alone.
- **A profile is kept under whose it is, and a device reaches those of
  whose it is alone** (`docs/spec/profiles.md`): the home's people for a
  device of the home's own, those under its guest for a guest's, read
  from the device's record at every use (`acts.Guests.held`) and never
  from what a request says. What a device says of one is held by
  `domain.ReadProfile` before it is kept or drawn; a guest's changes are
  counted; a guest who is taken back takes theirs in the same step of the
  records, and what is kept of a guest goes by itself 30 days after their
  last day ended (`acts.Profiles.Sweep`). **The owner's page names who is
  kept, and never what anybody watched.** **What the server keeps of a
  guest is said on the page their link opens**: a sentence that changes
  when what is kept does.
- **Where a person's films and episodes stand is kept beside the
  records, a file a profile, by `adapters/records.People` alone**
  (`docs/spec/places.md`): written the records' way, read strictly, never
  written larger than it is read, a guest's id and a profile's in hex,
  since no word of a device's is a file's name. **A device tells and is
  told those of a profile of whose it is** (`acts.Standings`: the guest
  through `acts.Guests.held` and the profile from the records, at every
  use), a guest's tells counted. **A device says how long ago, never a
  moment, and the later moment stands** (`domain.Standings.Told`); the
  server judges nothing of a play. **Only "forgotten" takes a place out
  of a device, and that line goes after 30 days**; a place that is absent
  says nothing, and a mark the server does not know is answered with
  everything. **The owner's pages say how many, and never which**: no
  page and no line of the log has a title's id. A profile or a guest
  that goes takes its places in the same hold of the acts
  (`Standings.without`), and a look by the server takes out what a stop
  left. A file that cannot be read is set aside as it is, never written
  over, and never by a `GET`. **In Go it is a `Standing`**: a `Place`
  there is a folder of the machine's; the contract's kind is `place`.
- **A profile's history is made by the server, of what the device that
  plays tells, and of nothing else** (`docs/spec/history.md`): a place
  that says `here` is a word of a play, and `domain.History.Heard` makes
  a line of it or moves one, on that device, while the play is heard of
  within `LineGoesOn`. What a device knew before, or was told, is a
  place and no line. **A line holds the device's id, and its name is
  looked up when the line is told** (`acts.Standings.History`), of a
  device of the same people alone: one that is gone leaves no name. **A
  play that goes on is not written for each word**: the file is written
  when a line begins and when a play comes to its credits, and what is
  held is written once it stands (`Rest`), and when the server ends
  (`Settle`). **A device keeps no copy**, so a line that is forgotten is
  gone at once and nothing is remembered as forgotten; a line and a
  place are forgotten each by itself. It is kept beside the places, by
  `records.People` and the same way, held at every use as a place is, a
  guest's forgetting counted with their tells, and it goes with its
  profile or its guest in the same hold (`Standings.without`). **The
  owner's pages say how many plays, and never which, when or on what.**
- **A profile's list and what it chose are kept as its places are, a
  file each** (`docs/spec/list.md`, `docs/spec/choices.md`): a line with
  its moment, the later stands, a mark for what changed, by the acts of
  `acts.Standings` in `acts/chosen.go`, held and counted as a tell of
  places is (`change`, `asking`). **A list is lines of films and series,
  on or off**; a title taken off is said so for 30 days and then named
  nowhere, as a place that was forgotten. **Four things follow a person
  and no fifth**: which subtitles are on by themselves, how they are
  drawn, whether intros are skipped, and the tracks chosen a title. Each
  of the first three has a moment of its own, so that one device's
  choice does not undo another's. **Clearing is one word that names no
  title** (`Choices.Cleared`): every track chosen up to it goes, and one
  told as chosen before it is not kept. **A track's own name is
  somebody else's text**: held to `TrackNameMaxCharacters` and to
  characters that are drawn (`domain.NewTrackChoice`, as it is told and
  as it is read back from the file), handed to the devices of the same
  people, and drawn nowhere by the server: no page, no line of the log,
  no failure's own text. **The owner's pages say how many titles are on
  a list, never which, and nothing of what was chosen.** In Go a list
  is `MyList` and its lines `ListLine`: a list alone is a release's.
- **A device speaks encrypted or is refused** (`docs/spec/encryption.md`):
  one port takes plain HTTP and TLS, told apart by the first byte
  (`web.BothWays`); the certificate is made from the pairing's key at each
  start (`serverkey.Certificates`), and every connection shows it. A route
  behind `ADevice` or `APlay` answers `not-encrypted` over plain HTTP,
  before anything it carries is looked at; only a name of `ECRAN_ORIGINS`
  with `https://`, from the proxy named in `ECRAN_PROXY`, is taken as
  encrypted.
- **The owner's pages are answered in plain HTTP to the server's own
  machine alone** (`docs/spec/encryption.md`, "Plain HTTP is refused to
  a browser on another machine"): the loopback and nothing else
  (`domain.From.Here`), and of what the proxy passed on only where the
  proxy is on the machine too (`domain.PassedOn`). A browser on another
  machine is shown one page in the pages' place (`drawNotInTheClear`,
  the page `plain`): the ways in that are encrypted, the same whatever
  was asked for, **before a cookie, a password or a word is read**, and
  nothing of the server but its port. `ECRAN_PLAIN_PAGES=home` lets the
  pages through wherever they are answered at all, and **every page
  that then crosses a network in plain HTTP says so** (`call.clear`, in
  the layout). A first start names no address of the home's network to
  a browser unless that word is set.
- **Where a request came from is found once, by `web.Callers`**
  (`docs/spec/outside.md`): the connection's address, or the last address
  the named proxy wrote, and no header from anybody else. A route is
  answered outside the home only when `TestOnlyTheNamedRoutesAreAnsweredOutside`
  names it with why; the owner's pages and the first start are not. What
  is counted a caller (a wrong password, a typed code's answers) is
  counted by `domain.From`, never by an address read anywhere else.
- **The server's version is told to nobody without a sign-in**: no
  answer of the contract's, no header, no page that is open.
- **A play is the one route of an app's with no credential**: the
  version's reference in its address, looked up at every request. It
  sends on a status, a length, a range and a type from short lists and
  nothing else of the plugin's, counts two plays a device, and cuts
  them when the device is taken back or the plugin taken out
  (`docs/spec/play.md`). Its budgets are measured, not tested: run the
  measurement after a change to a play's path.
- **A plugin is reached on this machine or the home's network alone**,
  held to the address dialled at every connection, with no proxy and no
  redirect followed; it is named by the operator's variables, never
  from the page. **Its answer is read by `adapters/plugins` alone** and
  copied member by member into the domain's types, each through the
  domain's bounds: nothing it sent reaches `acts` or `web` but those.
  A plugin is told what its side of the contract says, and no more.
- **The collection's folders are read by `adapters/folders` alone**,
  each through `os.Root`: no path, link or name leads out, only a
  regular file is taken, it is opened without waiting, and nothing is
  written there. A file is known by the IMDb id in its name or an NFO,
  or typed by the owner: nobody on the internet is asked what a file
  is. What
  a read finds is held in memory; the typed ids and the folders the
  owner named are kept (`docs/spec/collection.md`).
- **A folder is named at the page by `acts.Collection.AddFolder` alone,
  and the server by `acts.Server.Rename` alone, each on the owner's
  password given in that very form** (`docs/spec/collection.md`, "A
  folder named at the page"; `docs/spec/finding.md`, "The name its owner
  gives"): with a file plugin's approval, the three acts that widen the
  server behind the door `TheOwner`. **A variable that is set rules**
  (`ECRAN_COLLECTION`, `ECRAN_NAME`): the act refuses, the page has no
  form and says so in the variable's name, and what was kept waits. A
  folder is a whole path that is there, never the records' own or one
  inside it, never one that is, holds or stands in a folder named
  already, held by what the two are on the disk and not by how they are
  spelled. Removing one narrows, and takes a sign-in.
- **The machine's folders are listed by `adapters/folders.Places`
  alone**, a folder at a time: folders' names and never a file's,
  nothing hidden, no link, within bounds, a folder opened without
  waiting. **The list is shown only on the password given a moment
  ago** (`TheOwnerJustAsked`, and the act asks again); the folder walked
  into is a query of the address, never part of its path. Where the
  walk begins is the system's own variable for a home, which `config.go`
  reads.
- **A file plugin's text is run by `adapters/box` alone**, in a child
  of the server's own program (`ecran-server box`), one an ask
  (`docs/spec/file-plugins.md`). Everything the interpreter can ask of
  a system is one of 21 refusals written by hand; its memory, the
  child's Go stack and its time each have a most; a child is given no
  environment and no descriptor of the server's, and is killed after
  one ask. `main.go` makes the program the child at its first word,
  before anything else is read. **Nothing a child says is taken at its
  word**: a bound the child holds, the server holds again. Nothing that
  crosses the pipe is run but the file's own text, and what was fetched
  never is. What a file said as it failed is in no error's own text.
  A stand-in for a child that does what a child must not is a word of
  the tests' own program (`standins_test.go`).
- **The internet is asked by `adapters/fetch` alone**, for what a file
  plugin wants fetched and for what the server asks by itself:
  whether a newer version is out, that version's file where something
  installs it, and what a title is
  (`docs/spec/file-plugins.md`, "The fetch"). The address is held as it is written (`https://`, a host
  the file was approved for by its exact name, no user, port 443) by
  `domain.ReadFetchAddress`, and **every address a connection is about
  to be made to is held again** to `domain.OnTheInternet`, a list of the
  server's own and not Go's words for an address. No proxy, no redirect
  followed, a connection each fetch, nothing unpacked. **What a fetch
  says as it fails is one of the domain's `ErrFetch…` sentences, that
  very error**: an error of Go's carries addresses and the host's bytes,
  and none leaves the package. No test asks the internet: a test's host
  is on the loopback, behind a name server of the test's own.
- **A file plugin's head is read before the file is kept, and nothing
  of the file is run to read it**: its lines by `domain.ManifestText`
  (the first line of the file, `//` lines, plain ASCII, 4 KiB, once),
  its object by `adapters/plugins.ReadManifest`, strictly, against the
  contract's `file-plugin.json` and its examples. **The hosts it names
  are a request**: the owner is shown them and the fetch holds the file
  to them. Its schema is the one kind no path of a document carries.
- **A file plugin is kept by `acts.Files` alone, on the owner's password,
  given with the approval itself** (`docs/spec/file-plugins.md`, "A
  file's life"). Nothing of a file is run before it; what is kept is the
  text whose hosts were shown, by its hash; **a file is fetched for from
  the hosts that are kept, never from its head read again**. A device's
  question starts no file: it is answered from what the files last said,
  a guest's through what the guest sees. What a file said as it failed
  is its owner's alone, never the log's. A service plugin is not turned
  on under a kept file's name. **The records are never written larger
  than they are read.**
- **A file plugin's pages are the owner's, at home alone, and the
  approval's form carries the password**: an act that widens the
  server behind the door `TheOwner`, since the act itself asks for it.
  A file's text, and what it says, are drawn as text. The two routes
  that take a text read a larger form (`Route.formMost`), and no other
  route does; "Try it" is given longer than any other answer of the
  page's (`Limits.Trying`), and is ended before that.
  `ECRAN_FILE_PLUGINS=off` and no file is taken, asked or shown.
- **What an assistant is told of a file plugin is true, and what an
  owner is told of one can be carried back** (`docs/spec/file-plugins.md`,
  "At the page"). The brief (`internal/web/brief.md`) is shown at the
  page; `cmd/ecran-server`'s tests hold every number and name in it to
  the domain's own, run its files in a box, and hold its file that
  works equal to `plugins/prize-winners/prize-winners.js`: **a change
  to either is copied to the other, and a bound that changes changes
  the brief**. A pasted reply's one block of code is the file
  (`domain.FileOfReply`): its inside alone is shown, hashed and kept.
  What was left out of a file's answer is said in the server's own
  lines (`domain.LeftOut`), numbers and nothing of the file's. **What a
  file itself said is somebody else's text in a text an assistant will
  read**: held to lines that are drawn (`domain.SaidLines`), each behind a
  mark, with whose they are said before them; the brief names the mark,
  and a test holds the two together. A reply that could be drawn as
  another file than its one block is refused. **A file copied as a
  screen drew it (every line set in) is refused as that, and nothing is
  put together to make it a file**: its text to paste back asks for the
  file saved, and for no other file.
- **The network is told of the server by `adapters/announce` alone**:
  everything it sends goes to multicast DNS's group address, and its
  connection has no way to send to anybody alone; it hears its own
  subnet only, and says a name, an address and a port
  (`docs/spec/finding.md`). **What the owner's page says of being found
  is what is so when it is asked** (`domain.Finding`, which the
  announcer writes down each time it does anything): a network that
  takes nothing is begun on again every ten seconds, and the log has
  one line a network for a failure and one for its end, so that it does
  not fill. Which of a system's answers is its refusal is a file with a
  build tag (`refused_darwin.go`). Its tests run on a network and in a time
  (`testing/synctest`) of their own: no test sends on the network of the
  machine it runs on, so a server a test starts listens on
  `127.0.0.1`.
- **Every safeguard has a test that fails without it.** After changing
  one, take it out, see the test fail, and put it back.
- **The tests run with `-race`**, and Go's HTTP server is given every
  limit (`web.DefaultLimits`): both are Go's own traps. Under it the
  interpreter is some ninety times slower: a test of the box keeps its
  file small, and what cannot be small is in a file built without it
  (`attacks_slow_test.go`), which the CI runs once.
- **A system's own call is a file with a build tag**
  (`records/replace_windows.go`, `lock_unix.go`). The CI runs the
  tests on Linux and on Windows; before a push,
  `GOOS=windows go vet ./...` shows at least that the other side
  builds.
- **A release's list is the project's when its signature holds, and
  nothing else makes it so** (`docs/spec/releases.md`). It is held by
  `internal/signed` alone, as OpenSSH's own tool writes a signature:
  Ed25519, one of the keys of `internal/signed/keys`, the namespace
  `ecran-release`, and every way it is not held is one answer. That
  file is the one list of keys: the build carries it and
  `tools/release.sh held` hands it to OpenSSH. **An app that holds a
  list itself carries the file's lines in its own source**
  (`packages/apple-kit/Sources/Releases/ReleaseKeys.swift`), held equal
  by `TestTheAppsCarryTheSameKeys`: a key that changes changes in both,
  in the same commit. **And it reads a list as the server does**: a
  version, a list, a signature, what the feed gives and what is made of
  two lists are vectors (`packages/contract/vectors/release.json`) that
  the server's tests and the app's are both held to; a rule of either
  that changes changes the file, and then the other. **A key's secret half is
  in no repository and no session**: a key is made by a person's own
  hand, and the one in use is typed by that hand into the CI's
  environment `release`, where the release's run signs the list with
  it; the spare is in no CI.
- **A release is made by the CI whole, from a tag, and no person is
  asked** (`.github/workflows/release.yml`; `docs/spec/releases.md`,
  "How a release is made"): built once; Microsoft's signature on the
  four files for Windows, a setup built over the program as it is
  signed; Apple's on the two images for a Mac; then the list over the
  files as they are signed, and its signature. **Then it is made public
  by the run, in one order**: the image at the registry under its
  version, the page with every file, and last the list at the update
  feed, so that no server is told of a version that cannot be
  downloaded; one run at a time, and a list never over a newer one
  (`tools/release.sh over`). **A release's own words are a file a
  person writes before the tag** (`docs/releases/<version>.md`), and a
  tag without it is not begun. **What signs, and what writes the feed,
  is in the environment and in no file**: no account's name, no team's
  id, no certificate. A job is handed the secrets it names; what a job
  hands the next is held by its hash. **Run by hand it is the dry run**,
  whose list is signed for a use no server takes (`ecran-dry-run`),
  **and which makes nothing public**: nothing goes to the registry, no
  page is made, and its list is put at the feed under `dry-run/`, where
  no server asks. **What a registry is handed is the two files' own
  parts** (`linux.Together`): one list over them and nothing made anew,
  so that what is pulled has the digest the release's files give. **A
  signed program for Windows is held to the one that was built by
  `apps/server/windows/internal/signature` alone**: the three things a
  signature writes, and no fourth.
- **The server asks two hosts of the internet by itself, and the first
  is the update feed, whether a newer version is out** (`acts.Updates`;
  `docs/spec/releases.md`, "A newer version"): one
  host, through `adapters/fetch` and all it holds, saying nothing of
  the server, its version least of all. The signature is held first,
  and nothing of an answer that is not signed is read as a list. **It
  tells, and installs nothing itself.** A
  server that is no release (`0.0.0`), or was built with no key, does
  not ask it, so no test's server does; `ECRAN_UPDATES=off` does not
  either, and then rules: the page chooses nothing.
- **Where what started the server can install a release's file, the
  server has that file ready, and installs nothing itself**
  (`docs/spec/releases.md`, "A newer version, fetched";
  `domain/install.go`, `acts.Updates.Installs`). What installs is said
  by the starter in one variable (`ECRAN_INSTALLED_BY`), which
  `config.go` reads and nobody sets at a terminal. **The file is the
  project's by its line of the signed list alone**: the server writes
  the file's name itself (`domain.InstalledBy.File`), takes the list's
  line of that very name, fetches it from the feed's one host
  (`fetch.FetchInto`: never more bytes than the line says), and gives
  it its name only once its size and SHA-256 are the line's
  (`acts.Updates.have`); anything else is thrown away. It is kept by
  `adapters/records.Updates` alone, in the folder `updates` opened as a
  root, one file at the most, and goes when it is no longer the file to
  be had. **It fetches what its owner is told of, by itself unless the
  owner switched that off.** The owner's press to install takes a
  sign-in and no password, holds the file's bytes once more, and is
  **one line of the log that the starter reads**
  (`testdata/said/fetched.txt`, `install.txt`): the server starts no
  program. The acts that widen the server stay four.
- **The server says the word to install by itself only where its owner
  switched that on, and once a version** (`docs/spec/releases.md`, "A
  newer version, installed by itself"; `domain.Updates.ByItself`, pure,
  the moment handed in; `acts.Updates.itself`). The box is not ticked
  at first, is there only where something installs, and takes a sign-in
  and no password. **The word is the owner's own line, to the letter**:
  the starters read one sentence and no new one. It is said of the
  version whose file is kept and held, once **no device has played for
  30 minutes** (`acts.Playing.Quiet`: since when no play has flowed, in
  memory, of no device; a paused film is a play for `PlayStall` and no
  longer, and the docs say so). **The try is kept before the word is
  said, and a try that cannot be kept is not made**
  (`records` → `tried`): the server that starts after it says that it
  was installed by itself, or does not try that version by itself
  again. The records write neither member where it says nothing.
- **A release is stable or a beta by the shape of its version, and
  said so nowhere else** (`domain.ReadReleaseVersion`: three numbers,
  and of a beta `-beta.` and a number from 1; no other word). The
  script, both apps that start the server and the server read a version
  the same way, each held by a test; a package for Linux writes a
  beta's with a tilde (`linux.DebVersion`), and a Mac's bundle says the
  three numbers. **A list is taken only at the address of its own
  kind** (`ErrUpdatesOtherKind`): both kinds are signed by the same
  keys. A server asks for the newest stable release's list, and for the
  newest beta's too where it follows the betas or runs one; **a stable
  release overtakes a beta by what the server makes of the two lists**
  (`domain.Updates.Hearing`, pure), never by a list copied into the
  other's place.
- **Every list says the lowest safe version of its kind, and a server
  is held to that of the kind it runs** (`safe`; `Updates.Hearing`): a
  stable release to the stable list's, a beta to both. It is a person's
  to write, into `tools/release-safe.txt` in a commit before the tag,
  and is never worked out; the script refuses what `domain.ReadRelease`
  would. **A server below it says so whatever its owner chose but to
  hear nothing**, on its page, the first page, and in a line of the log
  the apps that start it read (`testdata/said/security.txt`).
- **What its owner chose of the updates takes a sign-in and no
  password** (`acts.Server.ChooseUpdates`): what to be told of, the
  channel, and where something installs, whether a newer version is
  fetched and whether it is installed by itself. None widens the server; the acts that do stay four. Until
  the owner chooses, a server follows the kind it is itself. **The feed
  is asked once a minute at the most, whoever wants the second ask**
  (`domain.UpdatesApart`; "Ask now", a channel that changed). **The
  newest list of each kind that was held is kept in the records**: a
  start tells what was told before, and takes no older list.
- **The second is what a title is: the catalogue**
  (`docs/spec/catalogue.md`). A device asks its server for a title's
  words and its pictures, and nobody else; the server asks TMDB, behind
  one seam (`domain.CatalogueSource`), with a key that is its owner's.
  **`adapters/tmdb` alone names TMDB's hosts, paths and shapes**, asks
  through `adapters/fetch`, and copies every answer member by member
  through the domain's bounds: no error of its own carries a byte of
  TMDB's. **The key is kept by `acts.Catalogue.KeepKey` alone, on the
  owner's password given in that very form**: the fourth act that widens
  the server behind the door `TheOwner`. It is said to one host, in a
  header (`fetch.FetchWithKey`), and is in no address, no page, no
  answer, no error and no line of the log; no variable carries one, and
  `ECRAN_CATALOGUE=off` asks TMDB nothing. **A device is answered from
  the copy** (`adapters/records.Catalogue`, a folder beside the
  records): the source is asked for what is not there, once for all who
  ask at once, a few at once, and not for a minute after it failed; a
  guest's asks that reach it are counted. **A picture is a JPEG, a PNG
  or a WebP by its own bytes** (`domain.PictureType`), and a word of the
  source's is never an address or a file's name. Words stand a day,
  nothing is kept past 90 days from its fetch, the whole takes 2 GB, and
  the key that goes takes the copy with it. **The owner's page says how
  many titles and pictures, never which; a device is told nothing of the
  source, and of a failure only that the catalogue cannot be asked.**
  A test's source is a double or the stand-in; **no test asks TMDB**,
  and the docs say that nobody asked it with a key. **A build for a stage
  (`-tags stage`) has the stand-in in the source's place and says so as
  it starts; a release is built without the tag**, and nothing tells it
  of another source.
- **The shelves an app browses are the server's to name, and a search
  is written nowhere** (`docs/spec/catalogue.md`, "The shelves", "A
  search"; `acts/shelves.go`). **The server says which shelves a page
  has and what each is, and an app words and draws them**
  (`domain.CataloguePage`): a shelf that is added is a change to the
  server alone. A device's word for a shelf is one of those ids or
  nothing (`domain.ReadCatalogueShelf`). **A shelf is not a row**: a row
  is the server's own, of its collection and its plugins. **The source
  lists a title by a word of its own, and a device is told of it by
  IMDb's id alone**: the id is asked for once a title and kept
  (`acts.Catalogue.imdb`), held as an id by the adapter and again by the
  act; a title that has none is left out, and a list one of whose ids
  could not be asked for is neither told nor kept. A genre's number is
  read from the source's own list by its name, and none is written in
  the code; every list and every search is asked for without what is for
  adults alone, in so many words. **What somebody typed is sent to the
  source, in a body to the server and never in an address, and is held
  with its answer in memory for an hour** (`CatalogueSearchHeld`): no
  file, no page, no error and no line of the log has it, and the owner's
  page and `docs/server/tmdb.md` say that it is sent. A guest's searches
  are counted with their other asks.
- **What a press does is the server's to say, and an app draws it and
  words it** (`docs/spec/next.md`; `domain/next.go`, `acts/next.go`):
  what a profile has to go on with, what a title's Play means for it,
  what follows an episode, and what it has finished. **It is read, when
  it is asked for, from the profile's places and from what the catalogue
  says of a series' episodes, and nothing is kept for it**: asking
  writes nothing. **Of a title its last play alone says where its viewer
  is** (`Standings.Latest`), and a title is to go on with or watched,
  never both. A device asks of a profile of whose it is, held as a place
  is; a title somebody watches is in a body or an answer, never in an
  address. **The server judges nothing of a play and picks no version**:
  "left" and "watched" are what the device that played said. **A server
  with no catalogue reads, in its place, what its own folders hold**
  (`domain.HeldTitle`, `acts.Catalogue.held`): a title's name and year
  from its files' names and of a series the episodes there are files of,
  said to a device that is answered from the collection and to no other;
  what follows an episode is the next there is a file of. Of a series its
  folders hold nothing of it guesses no order, and answers
  `no-catalogue`, as to every picture, shelf and search; a source that fails takes no line that was left
  away; a guest's asks are counted where one reaches the source. The
  rules are pure, the moment handed in, and a day is one where the
  server is. **The owner's pages say nothing of it.**
- **A release's bytes are the same whoever builds them**
  (`tools/release.sh build`): no cgo, `-trimpath`, the Go that `go.mod`
  names and no newer, a checkout without changes, and a CI that
  restores no cache. No release waits for a second build: anybody
  builds a tag again and holds its list (`same`). A list is written one way, and a test holds
  the script that writes it to `domain.ReadRelease`.
- **On a Mac the server is started by an app, as its child**
  (`apps/server/macos`, `docs/spec/on-a-mac.md`): the system's questions
  then carry the app's name, and the first start's word is read from a
  pipe. **The word goes from the pipe into the one address handed to the
  browser, and into nothing the app keeps**; the only address taken from
  the server's lines is held to `http://localhost:<port>/`; the app asks
  the server nothing and holds no password. The server is told its
  records' folder, a home and what installs a newer version there, and
  nothing the app was started with.
  **The lines the app reads are files beside the server's code**
  (`cmd/ecran-server/testdata/said`), held by the server's tests to what
  it writes and read by the app's tests: a sentence that changes changes
  the file, and then the reader. **A word that came with the first
  start's address fills a field and is tried by nothing**
  (`domain.WordToShow`). The app has no dependency, and no Xcode project:
  `tools/release.sh mac` builds, signs and notarizes it, with a
  Developer ID and a notary's credential that are in a keychain and in
  no file here: a release's run makes a keychain for itself and takes
  it away. The image's line is one no second machine can write.
  **The app installs a newer version that the server fetched, only
  where it can put one in its own place** (`Install.canReplaceItself`;
  elsewhere it tells the server `hand`, and asks nobody for a
  password). Of what the server says it takes a version alone, newer
  than its own, and opens the image it named itself. **The app in the
  image is copied beside it and held to Apple's signature of the team
  that signed the app that runs** (`Signed.holds`), before anything of
  it is started: the server held the image to the list, and the app
  holds what is in it to a second key. The copy's own program takes the
  place, with the app's one word, `install` (`Swap`), and moves an app
  of its own name beside it and nothing else. `tools/release.sh mac`
  holds a release's app to the same requirement, and a test holds the
  two equal. **Everything of it that decides is `Install`, in `Piece`,
  and is tested; nobody ran the whole, and the docs say so.**
- **On Linux the server is a service under an account of its own, or a
  container on the machine's own network** (`docs/spec/on-linux.md`).
  The unit (`internal/linux/files/ecran-server.service`) gives the
  service one folder to write and no way to more rights, and hides
  nobody's home; `TestTheUnitGivesTheServiceTheLeast` holds its lines
  one by one, and a line that goes changes the doc. **A release's
  package and image are written by `internal/linux` alone**, with the
  standard library and by no tool of a system's: every time the
  commit's, every owner a number, nothing packed but by Go, so that a
  second machine writes the same bytes and both are lines `same` holds
  by their hash.
  A written package is held to dpkg's own tool by a test, and
  `tools/installed.sh` installs both on the CI's own machine: **it
  changes the machine it runs on, and is run nowhere a server is
  kept.** The package's scripts are after the lines Debian's own helper
  writes; the install says a first start's words out of the service's
  journal, and knows them by sentences a test holds to
  `cmd/ecran-server/testdata/said`. **A container's image holds the
  program and nothing of a system**, runs it as a number that is no
  account, and is one file a processor, read both ways an engine reads
  one. **On a network of a container's engine the server cannot tell
  the home from outside**: the docs give the machine's own network as
  the one way, and nothing here says otherwise.
- **On Windows the server is started by an app that is its own setup,
  for one person and as no service** (`apps/server/windows`,
  `docs/spec/on-windows.md`): a Go module of its own **that requires no
  other** (`TestTheModuleAsksForNothing`), Windows' own calls written by
  hand in `internal/win` and nowhere else. The server is its child, in a
  job that ends with the app, told its records' folder and a home;
  **the word goes from the pipe into the one address handed to the
  browser, and into nothing the app keeps**; the only address taken from
  the server's lines is held to `http://localhost:<port>/`; the lines it
  reads are the same files the Mac's app reads (`testdata/said`).
  **Everything of it that is not a call of Windows' is `internal/piece`,
  tested on every system**: what an install writes and what takes it
  away are values there. **As an administrator the app does one thing
  and takes no word for it**: the firewall's rule for the server beside
  that very program, with Windows' own tool found by Windows' own word.
  **An uninstall removes its two programs and no folder with what is in
  it.** A release's setup holds the program as Microsoft signed it and
  is signed itself, and `same` holds it under that signature; its
  picture and words are a kept file that a program of the repository's
  own writes (`cmd/make-resource`) and a test holds equal.
  `tools/installed.ps1` installs a setup on the CI's machines: **it
  changes the machine it runs on, and is run nowhere a server is kept.**
  **The app installs a newer version that the server fetched, and the
  server's part is not the app's**: of what the server says the app
  takes a version alone, newer than its own (`piece.Setup`), runs the
  file it named itself with the word `install`, and starts it outside
  the job that ends what the app started (`win.CreateBreakawayFromJob`),
  since the setup ends the app. It reads no signature: the server held
  the file to the list.
  **Nobody ran any of it by hand, and the docs say so**: a line that
  says a thing was seen names a job that saw it.
- **Where a system has no certificate authorities, the server's own are
  used** (`adapters/fetch/authorities.go`): told to Go before the first
  fetcher is made, and not as the program starts, since a box's child is
  the same program. The fetch's tests run as on a system that has none.
- **The page a person installs by says what was run, and who followed
  it** (`docs/server/installing.md`): it begins at one file in hand and
  names no step that nobody ran without saying so. Its file of Docker
  Compose is `on-linux.md`'s and the words it shows of an install are
  the install's, each held by a test (`cmd/ecran-server/guide_test.go`):
  **a change to one is copied to the other.** A section that changes is
  followed again by a reader who did not write it.
- **The Go version** is the `go` and `toolchain` lines of
  `apps/server/core/go.mod`, which the CI reads; an older Go fetches it by
  itself.
- **What is added to a server is a "plugin"**, in code, docs and
  messages: a service plugin, a file plugin.

## The app, as it was carried

`apps/client/apple-tv` came in as it was but for its
names (rule 3), for what the layout asked, and for the face, which is
now drawn from `packages/brand`. Its README (`apps/client/apple-tv/README.md`) is
the app's design record: what each screen does, how it is built, and why
a number is what it is. Until each has a change of its own:

- **Two layers.** `packages/apple-kit` is a Swift package whose targets are the
  boundaries (`Domain` and its ports, the adapters, `Presentation`);
  `tvOS/` is views and wiring. A view holds no logic and a screen model
  sees no adapter; the README's "How it is built" has the rules.
- **The package is tested on a Mac**: `swift test` in `packages/apple-kit`.
  The package's `test` script does nothing anywhere else, so the CI's
  jobs on Linux do not run these tests. A job on a Mac does
  (`.github/workflows/apple.yml`): by the CI where the repository is
  public, and started by hand, alone, while it is private.
- **`Ecran.xcodeproj` is made by `xcodegen` from `project.yml`** and is
  kept in git: run it after adding or removing a file under `tvOS/`,
  `TopShelf/` or `UITests/`, or changing a key of `project.yml`.
- **`tvOS/Assets.xcassets` is written whole by
  `Config/make-icons.swift`** from the brand's files, never by hand.
- **One machine's settings are in `Config/Local.xcconfig`**, which is
  not kept in git: the signing team, the identifiers' prefix where the
  team is not the project's own, the Trakt client id, the App
  Group's entitlements for a build that goes onto a device, and, where
  the build replaces an app installed under another bundle id, that
  app's id and the entitlements that reach it (the README's "Replacing
  another app").
- **`packages/apple-kit/Tests/Tools/badlink.py`** imitates a bad link for the
  downloader's tests.
- **The app speaks to a server through one value, `ServerWays`**
  (`packages/apple-kit/Sources/Domain`), which the entry point (`tvOS/App/EcranApp.swift`)
  hands to the composition root inside a `ServerJoining` (`tvOS/App`):
  the ways, the pages that join that server, where what was joined is
  kept (a `ServerLink`, in a Keychain item), and a launch argument that
  joins one. This one hands on Ecran's own, the package's target
  `EcranServer`, which alone knows the contract's shapes and whose tests
  read the contract's example files. A build that speaks to another
  server replaces that one file and brings its own adapters and its own
  page: nothing else in the app names a server's routes, its words or
  how it is joined.
- **At a home's address everything a paired device asks is held to the
  server's key** (`HeldKey`; a version's row carries it, `heldTo`), over TLS
  alone; the player itself is never on the network. A new way to ask the
  server, or to fetch from it, is held the same way.
- **The device's credential is in the Keychain item and in one header**:
  in no log line, no address, no preference, no row of the app's.
  `not-paired` with its 401, and nothing else, forgets it.
- **The playback engine is a package of its own,
  `packages/apple-player`**, which alone names MPVKit: an app links it
  and never imports mpv. It was moved there as it was, with the words
  that open it to an app and a surface for a Mac beside the Apple TV's
  (`MPVSurface`, a file a system). **Both packages name iOS 18 too, and
  an iPhone's and an iPad's surface is the Mac's way**
  (`MPVSurfaceOnAnIPhone`: drawn once at the screen's size on its side,
  fitted by `PictureFit`, or made to fill by it), run in the simulator
  alone (the player's README, "On an iPhone and an iPad"). What is the
  Apple TV's own of a play stays in `tvOS/Engine`.
- **The kit's `Playback` and two files of the player**
  (`MPVBridge.swift` and `MPVLimits.swift` of `packages/apple-player`)
  are written to be built into a tool that measures a play as well:
  they depend on nothing else of the apps.

## The Mac app

`apps/client/mac` is new code, not carried: rule 3 does not bind it. Its README
(`apps/client/mac/README.md`) is its design record.

- **Two layers, as the Apple TV's app**: `packages/apple-kit` is
  everything that is not a view, and `macOS/` is views and wiring. A
  view holds no logic and a screen model sees no adapter.
- **What the two apps share is in the package, and is moved there
  before it is changed**: a rule, a model or a sentence that a second
  app needs is never written a second time in an app's folder. A view
  is each app's own.
- **Each app has a composition root of its own**
  (`macOS/App/Dependencies.swift`): the one place that names an adapter,
  the server's excepted, which the entry point hands it inside a
  `ServerJoining`, as on the Apple TV.
- **The catalogue a page is handed is the one that asks the server**
  (each root's `catalogue`, the kit's `CatalogueTogether`): where the
  server keeps a catalogue, a title's page, every picture, the rows of a
  page and a search are the server's, and nothing of them is asked of
  anybody else. **Which rows a page has is the server's to say**
  (`BrowseModel.lookForShelves`, once a page): a page lists none of the
  catalogue's rows before the server answered, and **words a row by
  what the server says it is, never by the server's word for it**; one
  the app has no words for is left out (`BrowseLayout.heading(of:on:)`,
  and the words the contract's reader knows, `ShelvesWire`). **What was
  typed into a search goes in a request's body** (`EcranTitles.search`),
  held to the contract's bounds before it is sent. **The app asks
  nobody else, and lists no row of its own**: on a server that says it
  has no catalogue (`NoCatalogue`) the Series, Films and Anime pages,
  the search and a series the server says nothing of each say one
  sentence (`FailurePhrases.noCatalogueYet`), and Home has the server's
  own rows.
- **The history a page or a play is handed is the one that tells the
  server** (each root's `history`, which is `StandingsTogether.told`
  where the server keeps where its people's films stand): what is
  recorded or taken out through it is so on the device at once and told
  behind it, and a play never waits. **The list and the choices are
  handed the same way** (each root's `myList`, `trackChoices`,
  `subtitleLook`, `subtitleLanguage` and `introSkipping`, which are
  `ListTogether.told` and `ChoicesTogether`'s four stores where the
  server keeps them): a page or a play is never handed `profiles.myList`
  or a store of `profiles` itself. A device keeps its copy of both, with
  a moment for each title and each choice, since every page reads them
  without asking; **only "off" takes a title off a device's list, and
  only "cleared" the tracks chosen**. The device's own
  (`profiles.history`) is handed only to what must not tell: what reads
  another service's plays into it, and a profile's own removal. **Only
  "forgotten" takes a title out of a device's history**, never its
  absence from an answer; the package's rule for a play elsewhere
  (`ElsewhereRule`) judges what a server says as it judges Trakt's.
- **What a press does is asked of the server, through the kit's
  `NextTogether`** (each root's `next`): where the server says it, the
  row to go on with, a title's button, what follows an episode and what
  was finished are its answers, worded by the app and never worked out
  beside them; until an answer comes a page shows what the server said
  last, and one that fails changes nothing. **The device tells its
  places first and asks right after** (`StandingsTogether.tellNow`).
  **The kit has no rule of its own for any of it**: where a server says
  none of it (`NoCatalogue`), or has no such ways, a page draws nothing
  of it. **A poster says "new episode" where the server's row does**
  (`BrowseModel.hasNewEpisode`), in all three apps.
- **The page of a profile's plays is the server's list, asked for
  whenever it shows, and no device keeps a copy** (`HistoryModel`, over
  `HistoryKeeping`; each root's `historyModel`): a line forgotten on one
  device is then gone from every one, and nothing is remembered as
  forgotten. **A play says that it is this device's own**
  (`Standing.here`): what the player records through the history that
  tells, and nothing else, so no device is named on a line of what it
  only knew of. A line is forgotten by a button of its own, and
  "Clear" in the settings takes the places and every line. The page is
  there where the server keeps a history (`ServerWays.history`), and
  nowhere else.
- **Every page is SwiftUI; AppKit is for what SwiftUI has no way to
  do**, and each use of it is named in the README when it is made.
- **The words name the device** (`Phrasebook.of(_:on:)`, `Device`): a
  page that says "this Apple TV" there says "this Mac" here, and "this
  iPhone" or "this iPad" in the app for those, in every language. A
  sentence about what one device alone has names it in so many words,
  and no other device's app shows it.
- **The brand is read from `packages/brand`, never written again**:
  the app carries `brand.json` and `wordmark.json`
  (`macOS/DesignSystem/BrandFiles.swift`) and draws the mark and the
  word from them. The word is never set in a font (rule 5).
- **TMDB's logo is TMDB's own file, never drawn here**
  (`packages/brand/others/tmdb.svg`, copied into each app's images by
  its `Config/make-icons.swift`): shown in the settings over the
  sentence TMDB's terms ask for, smaller than the app's own mark.
- **The app is sandboxed from its first build**
  (`Config/Ecran.entitlements`, written by `project.yml`): an
  entitlement is added with what it is for, in the README.
- **A build is signed to run on the Mac that built it**
  (`Config/App.xcconfig`); a team's own settings are in
  `Config/Local.xcconfig`, which is not kept in git, and so is the
  client id of the builder's own Trakt app, without which nothing of
  the watch history is shared.
- **`Ecran.xcodeproj` is made by `xcodegen` from `project.yml`** and is
  kept in git, with `Config/Info.plist` and the entitlements it writes:
  run it after adding or removing a file under `macOS/`, or changing a
  key of `project.yml`.
- **What is not made yet stands in its place, dimmed, and is listed
  under "Not built yet"**: nothing on a page moves when it comes.
- **The menu bar says what the app can do** (`EcranCommands`): the
  library's sections under View, everything a play can do under
  Playback, each with the key the page takes it by. **An item that
  cannot be used now is dimmed, never hidden**, and a key is never the
  only way to a thing. A menu acts on what the window shows, through a
  value the page that shows it hands on while it has a use
  (`FocusedValues`); **that value stays the same while nothing changed**
  (a binding, a model), never a closure, which is another at every
  drawing; its words are the phrasebook's `menus`, written
  as each language writes a menu's item. **Which item of a play's menu
  is dimmed, and what it says, is the kit's** (`PlayMenu`), which the
  iPad's menu reads too: a menu's view draws it and decides nothing.
- **A page opens in the library's place, over the section's own**
  (`Route`, by `openPage`), with the window's own way back, and goes
  when another section is chosen; what is chosen from a short list (a
  title's versions) is a sheet over the window. A page asks for either
  through the environment, and names no other page.
- **The settings are a window of their own** (`Settings`, ⌘,) and stay
  open beside a play: **what would take the play away is not changed
  under one** (`SessionModel.isPlaying`: the app's language, the
  server), and says so. Who is watching is a menu at the side bar's
  foot; whoever is chosen has the library made anew.
- **The server's own pages are shown and never drawn again, and
  everything the web view is asked is put to the kit's rule**
  (`PagesRule`, through `ServerPagesModel`; each README's "The server's
  own pages"): only `https://` at the address the device was paired at,
  the certificate taken only where its key is the pairing's (at a name
  with a certificate the system judges), plain HTTP opened nowhere, and
  somebody else's address handed to the system's browser on a press
  alone. **The owner's sign-in is in a store that is that server's
  alone** (`ServerPages.store`, made of its key: a cookie is kept by a
  host without its port), taken away with a server that is left
  (`PagesStores`); the app reads and keeps no password. The web view
  runs no script and asks nobody but the server anything
  (`ServerPagesWeb`, which decides nothing). **A guest's device has no
  way in, and an Apple TV says one sentence in the button's place.** A
  run apart takes no store away.
- **The page with a code says where the code is typed, by the kit's
  rule** (`CodePlace`, of the address the server was chosen at; each
  README's row of "Pair this …"): at a name with a certificate the
  server's page, with a way there for this device's browser and a
  phone's camera; at an address of the home's the two ways to the
  server's pages that are open (an Ecran of the home, "Manage this
  server…"; a browser on the server's own machine, at `localhost`).
  **Nothing on it leads a browser to an address of the home's**, where
  one on another machine is turned away, and a test of the kit holds
  that. **A device that is not paired shows none of the server's pages
  itself**: it holds no key yet. Only a Mac's page is handed the
  machine's own addresses (`OwnAddresses`, read from the system and
  asked of nobody), and has "Open the server's page" at `localhost`
  where that Mac is the server's own machine; a name is not looked up.
- **A server that says it has no owner has the page of its word in the
  code's place** (`FirstStartPage`, over the kit's `FirstStartModel`;
  each README's "A server with no owner"): asked once it is chosen and
  never before, the word proved and never sent (`EcranFirstStart`).
  **A proof that holds has paired the device, and the link is kept at
  once** (each root's `began`), before the server's page is shown: a
  server pairs one device by its word. **The owner is made at the
  server's own page, shown as its pages are, and the app reads no
  password**; the word goes from the field into the proof and into the
  one address that page is opened at, handed on once and kept nowhere,
  in no line of a log. **The app's own line about a password manager
  stands over that page alone, told by the page's address**
  (`PagesRule.makesTheOwner`, `ServerPagesModel.saysOverThePage`): the
  app reads no page. **"Paste" there is the system's own button**
  (`PasteButton`): the clipboard is read on that press and at no other
  moment. **An Apple TV shows no page and makes no owner**: it says one
  sentence (`NoOwnerPage`), asks again by itself, and shows the code
  once there is an owner.
- **The sound's level is the Mac's player's own** (`Sound`, kept by a
  `SoundStore` for the app): the player's model is handed where it is
  kept only on a device whose app has a say in the sound, and has no
  notion of it on one whose remote has it. The Apple TV's app hands it
  none, and shows nothing of it.
- **On a Mac the film's picture is drawn once, at the screen's size,
  and fitted to the window** (`MPVSurface`, by the kit's `PictureFit`):
  the output mpv draws a Metal layer by is never told of a size that
  changed. The layer keeps its bounds and is scaled by a transform; a
  layer sized with its view is drawn into at the wrong size. The
  player's README, "On a Mac", has why.
- **The Mac's own side of a play is `macOS/Engine`**: what keeps the
  screen awake and tells the Mac what plays (`SystemPlaybackHost`). That
  there is no TV set to ask is the kit's (`NoDisplay`), which an
  iPhone's and an iPad's app is handed too. The engine itself is the
  player's package.
- **A play that is left writes where it stopped before the window is
  the library's again** (`PlayerPage.end`): the library is kept under a
  play and looks again the moment it has the window, not when the
  player's page is gone.
- **The app is driven end to end, against a real server, by its spec**
  (`UITests`, run by `UITests/run.sh`: `pnpm --filter @ecran/mac e2e`).
  The script starts the server's stage and then the spec, since what
  Xcode runs a Mac's UI tests in is sandboxed and nothing started from
  inside it may listen. **A page that is made comes with its part of
  the spec. The spec is not run for each step, but whole when the apps
  are made, before they are handed on**: it takes the Mac's screen whole, and what needs no screen
  (the Swift package's tests, and its ways to a server against the
  stage) is what is run with every change. A view is found by a name of its own
  (`accessibilityIdentifier`), and says what it shows in its label:
  macOS hands on no value of an element that is neither words nor a
  control. **The spec runs the app apart** (`-apart spec`,
  `ThisApp.apart`): what a run keeps, and what the system keeps of its
  window, is under the spec's own name and begins with nothing, so
  that a run changes nothing of the app as it is used on that Mac, and
  opens as no earlier run left it. **A run needs the Mac to itself**:
  its keys go to whatever is in front. **It keeps a picture of the window at each
  step, and what a run found is looked at there** (the run's results,
  and of a failed test Xcode's recording beside them) before it is run
  again; a test that failed is run again alone (`-only-testing:`).
- **What needs no screen is held without one**: the package's
  `StageTests` run the ways to a server against the same stage
  (`UITests/kit.sh`: `pnpm --filter @ecran/mac e2e:kit`), in seconds.
  The package starts no server: its tests are told where one is, and
  are not run where they are told of none; the script that starts the
  stage is an app's, since a package names no app. **A way to the
  server that is added or changed comes with its test there.**
- **`macOS/Assets.xcassets` is written whole by
  `Config/make-icons.swift`** from the brand's file, never by hand.
- **A build for other Macs is made by `tools/release.sh mac-app`
  alone** (the README's "A build for other Macs"): Xcode's Release
  build for both processors, from a clean clone of the commit, so that
  no machine's `Config/Local.xcconfig` is in it; held before Apple's
  signature is put on it and again after (both processors, the one
  program, the identifier, the version, the licences; then the sandbox
  with the entitlements the repository keeps and no other, in the
  hardened runtime). The Developer ID and the notary's credential are
  in a keychain and named on the command line (a release's run makes
  the keychain for itself); the app it is to Trakt
  is named by whoever runs the word (`TRAKT_CLIENT_ID`), and the
  repository names none. **No second machine wrote any part of that
  image**, and the docs say so.
- **A build for other Macs is driven by the spec as it is signed**
  (`ECRAN_APP=<an Ecran.app> UITests/run.sh`): the hardened runtime
  ends what a build for the Mac it is made on lets pass. It ended the
  app at its first play, for mpv's own Lua scripts, which make machine
  code as they run: **the player starts none of mpv's scripts**
  (`MPVPreset.noScripts`), and no exception of the runtime is asked for
  what the app has no use for. A change to how mpv is set up, or to
  what is linked, is run that way before it is handed on.
- **A newer version is put in the app's place by the installer, and
  the installer trusts nothing the app says** (the README's "A newer
  version"; the kit's `Releases` and `Installer`; `Installer/main.swift`
  starts them and decides nothing). It is a service in the app's bundle,
  signed with no entitlement, which is what leaves it outside the
  sandbox; **the app is given no entitlement to reach it, and the
  installer is given none at all**. It is handed a list, its signature
  and the image as an open file, and holds each itself, in this order:
  the list's signature by the project's keys (`Install.line`: nothing of
  a list that is not signed is read), a version newer than the one
  installed, the image's bytes to the list's line as it copies them
  (`Bringing.take`: the copy is what is opened), and Apple's signature
  of the team that signed the installer that runs, on the app in the
  image and on the installer in it (`AppSignature.holds`). **Where the
  app is, who signed it, which version it is and which program must
  have ended are the installer's own to find**, never a word of the
  app's. The place is taken by the newer app's own installer, started
  with its word in a session of its own, since the system ends a
  service with its app; it waits for the app to end, **takes no app
  from under a program that still runs from it**, and moves an app of
  the app's own name beside it and nothing else. Where the app cannot
  be replaced it installs nothing, and nobody is asked for a password.
  No dependency. **Everything of it that decides is in the kit and is
  tested; nobody ran it in a signed, notarized app, or the whole, and
  the docs say so.**
- **A newer version is asked for by the app itself, of the update feed,
  and the feed is told nothing of it** (the kit's `UpdatesModel`, over
  the rules of `Releases` and the adapters of `Updating`): once a day,
  which is kept from one run to the next,
  and a minute apart at the least (`UpdateFeed.isDue`); the ask says
  that an Ecran for a Mac asks and never a version (`UpdateFeed.asker`),
  and follows nobody on (`HTTPDownload`). **Nothing of an answer is read
  before its signature holds, and nothing of one that is not held is
  kept**; a list is taken only at the address of its own kind, and
  never an older one in a held one's place, as the server has it
  (`UpdateFeed.read`, `taking`). What was held is held to its signature
  again when it is read back from the preferences. **The image is the
  project's by its line of the signed list alone**: fetched from the
  feed's one host, never more bytes than the line says, kept under its
  name only once its size and SHA-256 are the line's
  (`UpdatesModel.have`), one file at the most, gone once it is no
  longer the one to be had. **What was chosen is the Mac's own**
  (`UpdateChoice`): told to no server, and following no person.
  **A version is installed at a quit once, and the try is kept before
  anything is handed over** (`Updates.installsAtQuit`,
  `UpdatesModel.atQuit`); a press tries as often as it is pressed, and
  never under a play. **The installer's answers never need the main
  thread** (`InstallerReaching`): an app that is asked to quit waits for
  the last of them there. The server's rules of the same things are
  written a second time here, in Swift, and a rule of either that
  changes is looked for in the other.
- **The Mac's app draws what that model says of a newer version, and
  decides nothing of one** (the README's "In the app"): one model, made
  by the root (`Dependencies.updates`), looked at from the app's start
  under whichever window shows (`lookForANewerVersion`), and when the
  app is in front again. The settings' part (`UpdateSettings`) draws a
  line where the model has one and dims the button that installs where
  the model says so; "Check for Updates…" in the app's own menu and
  the one line at the side bar's foot lead there, and nothing of it is
  over a play. **The way to the installer hands over and reads
  nothing** (`TheInstaller`, `macOS/Engine`): a connection an ask, each
  **answered exactly once** (the kit's `AnsweredOnce`: by the installer,
  by the connection's failure, or by the end of its time). **A quit
  that installs is answered through the run loop, never the main
  actor** (`AppDelegate`): AppKit runs the run loop inside the call
  that asked to quit, and a main queue that made that call runs nothing
  more. **A run apart is no release, whatever its bundle says**: it
  asks nobody, so no version is ever ready in it, and nothing is
  installed over the app as it is used on that Mac. **Nobody ran any of it in the app, and the README says
  so.**
- **A test runs nothing from inside a bundle that looks like an app.**
  The system's gate judges a program started from one, and says on the
  screen of whoever uses the Mac that an app put together by a test is
  damaged. What a test must start is in a plain folder; what is asked
  of an app's folder (who runs from it) is handed in.
- **A built app carries the licences of what it links**
  (`Acknowledgements`, in its resources, shown by the app's own menu):
  the app's own words and list (`apps/client/mac/Acknowledgements`), Ecran's
  licence and notice, and the folder `packages/apple-player/Licences`
  whole. **Its texts are fetched by `packages/apple-player/licences.sh`
  from each library's own source at the version MPVKit builds, and
  never edited**: a pin that changes changes the script's versions,
  `libraries.json`, the texts and `THIRD-PARTY-NOTICES.md` together.
  What the page says is the files' own words, in English whatever the
  app speaks, as a licence is.

## The app for iPhone and iPad

`apps/client/ios` is new code, not carried: rule 3 does not bind it. Its README
(`apps/client/ios/README.md`) is its design record. What binds the Mac's app
binds it (two layers; what the apps share is in the package, moved
there before it is changed; a composition root of its own; the history
and the list a page is handed are the ones that tell the server; the
brand read from `packages/brand`; the project made by `xcodegen`; what
is not made yet stands in its place, dimmed, and is listed under "Not
built yet"), and of its own:

- **One app for the two devices, laid out by the room it has**
  (`MainView`, by `Layout.hasASideBar`): the Mac's side bar where the
  place is wide and not low, a bar of tabs elsewhere, so also on a
  large iPhone on its side, which is wide to iOS. **A view asks how
  much room its place has, never which device it is on**: the sizes
  come down the environment (`Layout`, `\.layout`), and what the
  library has open is kept over both ways about (`LibraryEntry`).
  **Beside the side bar a page is drawn by its own width**
  (`Layout.beside`), a phone's sizes where it has a phone's room, and
  in a low place the large pictures are lower (`fitted(toHeight:)`),
  so that the first row is in sight. The words alone are told the
  device (`ThisApp.kind`), since they name it.
- **Every action is a button**: nothing is reached by a gesture alone.
  **A play has two gestures and no more** (a double tap at a side, a
  pinch), each beside a button of the bar that does the same. **A hold
  on a poster offers only what its title's page has as a button**
  (`PosterTile`), and what a Mac has behind a right-click alone is a
  button here (an episode's own versions, at its row's end; "Forget"
  on a line of the history, which no swipe does).
- **A keyboard's keys are a menu's commands** (`EcranCommands`), the
  Mac's own keys: iPadOS lists them while ⌘ is held and has them as
  its menu bar's menus. An item that cannot be used now is dimmed,
  never hidden; a menu acts through a value a page hands on (a
  binding, a model), as on the Mac, **kept by the root** (`OnTheScreen`:
  the app has one window): a change there is counted, and the app's
  own body reads the count, since a menu's items are not drawn again
  by themselves. **The settings' command stands in
  the system's own place for one**: ⌘, reaches no other. **A held
  arrow and Esc are UIKit's** (`iOS/Engine/PlayKeys`, a view controller
  under the play's page): a command is told of no key that is let go,
  and a view's own keys (`onKeyPress`) are not relied on with a
  keyboard on an iPad. **No key is the sound's**: the model is handed
  no level here. A key is never the only way to a thing. **The keys
  are an iPad's**: iOS makes menus of an app's commands on an iPad
  alone, and nothing is built for an iPhone's keyboard.
- **A pointer shows nothing that a finger cannot reach**
  (`DesignSystem/UnderThePointer`): a poster rises under it and a row
  lightens, and each takes a tap as it did. Under a play the bar comes
  when the pointer moves and the pointer goes with the bar (UIKit's,
  in `PlayKeys`: SwiftUI has no word for it on these devices); **a
  click is a tap**, as everywhere on an iPad.
- **A page is pushed over the one it was opened from** (`Route`, by
  `openPage`), with iOS's own way back, and goes when another entry of
  the library is chosen; **one stack of pages for the library, kept in
  `MainView` over both ways about it**, which a tab reads only while it
  shows. A title's versions are a sheet from the foot (`openVersions`).
  A page asks for either through the environment, and names no other
  page. **Which film or episode a poster's Play means is the kit's**
  (`TitleModel.intentOnceKnown`, `versionsOnceKnown`), as on the Mac.
- **The device's own side of a play is `iOS/Engine`**: what keeps the
  screen awake, tells iOS what plays and passes on a call, a headset
  that is gone and the app's leaving (`SystemPlaybackHost`), and which
  way round the app is shown (`TheScreen`). **An iPhone's play is on
  its side, asked for by the app; an iPad is not turned.** A play that
  is left behind the app's front is paused by the kit's model, and the
  app asks iOS for no background mode: nothing sounds under a lock.
- **The player's model is handed no level of sound**, as on the Apple
  TV: the bar has none, and the sound is the device's own buttons'.
- **Every play somebody asks for begins in `MainView.begin`**, which
  puts it to the kit's rule for mobile data first (`MobileDataModel`):
  on what iOS calls an expensive way to the network (`iOS/Engine/ThePath`,
  asked of nothing else) the play waits for an answer. **"Play" is
  kept, "Not now" keeps nothing**; the episode that follows one by
  itself is no new play. The switch is the device's own, never told to
  a server: four things follow a person and no fifth. A simulator has
  no mobile data: the rule is held by the kit's tests, and the README
  says that nobody's play put the question.
- **The settings are a page where the library is narrow and a sheet
  where it is wide, and whether they are open is kept over the
  library** (`RootView`): a language or a server chosen in them makes
  the library anew, and the settings stay open. They are never reached
  under a play, so nothing in them waits for one. Who is watching is a
  menu behind a picture (`WhoIsWatching`), the way to the settings its
  last button.
- **The server's own pages are a cover of the settings' own**
  (`SettingsPage`, `ServerPagesCover`), over the whole screen, with
  "Done" for the settings; no menu has an item for them, since an
  iPad's menus are its keys'.
- **Sharing with Trakt has its part of the settings only in a build
  that names an app of its builder's there** (`TRAKT_CLIENT_ID` in
  `Config/Local.xcconfig`, as on the Mac); a build that names none asks
  Trakt nothing.
- **The play's page is handed the engine's surface as a view
  controller, and a word to fill the screen or fit the film**
  (`PlayerParts`): it imports no player. What the bar's tap takes away
  is the model's (`PlayerModel.hideControls`), and lets no credits play.
- **On these devices the server's page opens over the app**, so the
  pairing's page copies the code (`CodeCopy`) where the page opens here,
  which is at a name with a certificate alone (`CodePlace.opensHere`):
  on that device alone, never handed to the person's other devices,
  gone after five minutes. At an address of the home's the code is typed
  on another device, and the page has no copy. Nothing else is written
  to the clipboard, and it is read on one press alone: the system's own
  "Paste" at the page of a server's word.
- **The device's name is iOS's own word for it** ("iPhone", "iPad"):
  the app asks Apple for no grant, so it is handed no name of its
  owner's.
- **The app is driven end to end, in a simulator, by its spec**
  (`UITests`, run by `UITests/run.sh`: `pnpm --filter @ecran/ios e2e`),
  against the server's stage on the Mac, which a simulator reaches at
  the Mac's own `127.0.0.1`. **It takes nothing of the Mac's screen or
  keys.** A page that is made comes with its part of the spec, written
  with it. **The spec is not run for each step**: it is run whole when
  the apps are made, before they are handed on, a test that failed
  again alone. With each change the apps it reaches are built and the
  package's tests run; while a step is built a page is looked at in a
  simulator booted without its window, by its own pictures. The spec asks the
  stage over a plain socket, since the program a spec runs in may load
  no `http://` address. **A spec presses a keyboard's keys, turns the
  device and sizes an iPad's window** (a double tap on a window's top,
  its corner dragged in; where iPadOS has windows of any size). **It
  holds no key down, its Esc reaches the app by no way, and it moves
  no pointer that the app hears of**: what those do is written, and
  the README says that nobody ran it. A class that changes what the
  stage remembers for the others is named to run after them
  (`WhoWatchesTests`, then `WidthsTests` and `WithAKeyboardTests`).
- **`iOS/Assets.xcassets` is written whole by
  `Config/make-icons.swift`** from the brand's file, never by hand: an
  icon that fills its square, which iOS rounds itself.
- **The oldest system is iOS 18.0**: what a newer one alone has is
  asked for by `#available`, with what an older one does said beside it.

## The app in Flutter

`apps/client/flutter` is new code, not carried: rule 3 does not bind it.
Its README (`apps/client/flutter/README.md`) is its design record. So
far it is its kit, the pages of a first launch, Android's own side of
them and the library's pages, run in an emulator of a television and
on no television.

- **Two layers, as the apps for Apple's devices**: `kit/` is a Dart
  package of everything that is not a page, and names no Flutter, which
  a test holds (`test/layers_test.dart`); the app over it is views and
  wiring.
- **One package of others', Dart's own `crypto`.** Another is asked
  for, never added in passing; the analyzer's rules are named one by
  one in `analysis_options.yaml`, and no package of lints is fetched.
- **The pairing's arithmetic is held to the vectors** in
  `packages/contract/vectors`, as the server's and the Swift kit's, and
  **takes the same steps whatever it is given** (`lib/pairing/field.dart`):
  fixed-size numbers, a choice made by a mask, no branch on a value.
  The docs promise nothing of Dart's timing.
- **`lib/server/wire.dart` alone knows the contract's shapes**, held
  by its tests to the contract's example files: every good one is
  read, every bad one refused. **A paired device asks over an exchange
  held to the pairing's key** (`SocketExchange.heldTo`), which asks
  nothing in the clear and follows no redirect; a new way to ask the
  server is held the same way, and comes with its test against the
  stage (`test/stage`, by `tool/kit-against-a-stage.sh`).
- **Plain HTTP is for the home's addresses alone, by the kit's own
  rule** (`ServerAddress`): no system refuses the others to Dart.
- **A page's model sees the domain and the phrasebook, and no
  adapter** (`lib/models`; what it asks for is a port of
  `lib/domain/ports.dart`), and what waits on a clock is handed in. A
  test holds each folder of the kit to what it may import.
- **The words are the phrasebook** (`lib/phrasebook`): a page per
  screen, a file per page and language, copied by hand from the Swift
  kit's. **Nothing holds the two equal: a sentence changed in one is
  changed in the other by hand.** A test holds that nothing in the
  Romanian book was left in English.
- **Which rows a page has is the server's to say, and the app lists
  none of its own** (`BrowseModel`): a shelf is worded by what the
  server says it is, and one without words is left out. **A mistyped
  code is followed by one new code** (`lib/server/joining.dart`).
- **The sections are a side bar, and Back opens it, then goes Home,
  then out of the app** (`LibraryModel`), as Google's guidance for a
  television has it: Back never closes the side bar. What is not made
  yet stands dimmed and takes no focus.
- **In the library the remote's keys come to one place and are put to
  the models** (`lib/library/library_page.dart`): which card or entry
  has the focus is what `BrowseModel` and `LibraryModel` say, and a
  page draws it and takes no key by itself. **Only what is on the
  screen is built, asked for and asked about** (`BrowseModel.see`).
  **A picture is drawn from its bytes, asked through the port
  `TitlePictures`, and never from an address**; another title's never
  stands in a title's place. The library is made with what is kept of
  a server and ended with it (`Root.joined`).
- **A page is handed its model and the words, and sees no adapter**
  (`lib/setup`; `test/layers_test.dart`): `lib/app/on_android.dart` is
  the one file that names one, and the entry point alone asks for it.
  The pages are Flutter's plain widgets, none of Material's. **What is
  pressed takes the focus and shows it** (`Pressable`), and Back is put
  to the page that shows (`OnBack`). **A page comes with its tests
  under a remote** (`flutter test` in the app's folder: the arrows, the
  centre, Back, at a television's size, in both languages).
- **What Android says is read and held before a model sees it**
  (`lib/system`: `readFound`, `readLink`, `deviceName`), each door to
  the system one channel by a name of the table's.
- **Android's own side is `android/`, and a test in Dart holds what a
  text can hold of it** (`test/system/android_test.dart`): the network
  is the one thing the app asks Android for; nothing it keeps is backed
  up or handed to another device; no library of others' is built in;
  the Kotlin answers what it is asked and decides nothing. **Its
  pictures are written by `tool/make_icons.dart` from `packages/brand`,
  as drawings and never by hand**, and a test holds the kept files
  equal. **A field that is typed into stands at the screen's top**: a
  television's keyboard comes over the lower half, and the system says
  nothing of where it is. The README says what was run in an emulator
  and what nothing saw: a line that says a thing was seen says on what.
- **An address is typed on a phone where the television can serve a
  page** (the README's "Another server"; `FindServerModel.another`): the
  phone's door is open from the press on the first page's last entry
  until that page is left, and at no other time. **What a phone sent is
  shown whole and asked about, and nothing is sent to it before
  "Connect"**; while one is asked about, no second one takes its place.
  It is held by `ServerAddress`, the rule a typed address is held by.
  **`lib/system/door.dart` serves one path, made anew at each opening,
  by two methods, two kibibytes at the most**, on the one address the
  picture holds; its page has no script, fetches nothing and draws
  every word as text; it decides nothing. **The picture is worked out
  by the kit** (`lib/picture`), held to pictures that macOS's own
  encoder made once (`test/picture/known`, by
  `tool/known_pictures.swift`): no package. **Nobody's phone reached a
  television by it, and the README says so.**
- **Flutter's tools are installed by whoever builds it**: the
  package's `test` script does nothing where they are not, so the CI
  does not run these tests.

## Names

| Thing | Convention |
|---|---|
| The product, in text | Ecran |
| The wordmark | `ecran`, lowercase, Comfortaa Bold |
| The domain | ecran.live |
| npm | the scope `@ecran/<name>`; every package private |
| The root of identifiers | `live.ecran` (the domain, turned round) |
| Apple apps, every platform | `live.ecran.app`; `live.ecran.app.topshelf`; `live.ecran.app.uitests`; on a Mac `live.ecran.app.installer`; the group `group.live.ecran.app`. The root is a build setting, `BUNDLE_ID_PREFIX`: a build signed by another team sets its own in `Config/Local.xcconfig`, and nothing in the code names an identifier whole |
| An app's folder | `apps/client/<device>` for an app that plays; `apps/server/<piece>` for the server itself (`core`) and for what starts it on a system (`macos`, `windows`). The group says which side a folder is on, and a package keeps its own name whole (`@ecran/mac`, `@ecran/server`, `@ecran/server-macos`) |
| The Apple TV app, its folder and its package | `apps/client/apple-tv`, `@ecran/apple-tv`: the device by its name. The Mac's app has a folder of its own, and the iPhone and the iPad one between them |
| The Swift package, the Xcode project | `EcranKit`, `Ecran.xcodeproj`; targets named by platform, `Ecran-tvOS`, and its tests `Ecran-tvOSUITests`; the app itself is `Ecran.app` on every platform |
| The Mac app, its folder and its package | `apps/client/mac`, `@ecran/mac`: the device by its name, as the Apple TV's. Its target `Ecran-macOS`; the app `Ecran.app` and its identifier `live.ecran.app`, as on every platform; to a server it is `Ecran-macOS/<version>` |
| The app for iPhone and iPad, its folder and its package | `apps/client/ios`, `@ecran/ios`: one app for the two devices, named for the system they share, the one app's folder that is not a device's name. Its target `Ecran-iOS`, its tests `Ecran-iOSUITests`, its views in `iOS/`; the app `Ecran.app` and its identifier `live.ecran.app`, as on every platform; to a server it is `Ecran-iOS/<version>`. Its words say "this iPhone" or "this iPad" by what it runs on |
| The player's Swift package, its folder and its package | `EcranPlayer`; `packages/apple-player`, `@ecran/apple-player`: the playback engine over libmpv, which the apps for Apple's devices share. It alone names MPVKit |
| The Swift package's folder and its package | `packages/apple-kit`, `@ecran/apple-kit`: what the apps for Apple's devices share. The Swift package in it keeps its name, `EcranKit`; to Swift's own package manager it is known by its folder, `apple-kit` |
| The app that starts the server on a Mac | `Ecran Server.app`, its identifier `live.ecran.server` (the root from `BUNDLE_ID_PREFIX`, which `tools/release.sh mac` reads), the servers inside it `ecran-server-arm64` and `ecran-server-amd64`, signed as `live.ecran.server.program`; its folder and package `apps/server/macos`, `@ecran/server-macos`; the Swift package `EcranServerMac` |
| Where that app keeps the server's records, and its lines | `~/Library/Application Support/Ecran Server/records`; `~/Library/Logs/Ecran Server/server.log` |
| The app that starts the server on Windows | `Ecran Server` (`Ecran Server.exe`), to Windows' list of what is installed `live.ecran.server`, the server beside it `ecran-server.exe`; its folder and package `apps/server/windows`, `@ecran/server-windows`; the Go module `ecran.live/server-windows`, its program there `cmd/ecran-server-windows` |
| Where that app is, and keeps the server's records and its lines | `%LOCALAPPDATA%\Programs\Ecran Server`; `%LOCALAPPDATA%\Ecran Server\records`; `%LOCALAPPDATA%\Ecran Server\server.log` |
| That app's own words | `install`, `uninstall`, `rule`, `unrule`: the first word it is started with, each said by the callers its README names |
| The one word of the app that starts the server on a Mac | `install`, then the app whose place it takes and the number of the program that must have ended: said by an older app to the newer one it copied beside itself, and by nobody else. In Swift `Install.word`, `Install.Asked`, `Swap` |
| A newer app on a Mac, while it takes the old one's place | `.Ecran Server (coming).app` beside the installed app, and the old one as `.Ecran Server (going).app` until it is taken away |
| The version whole, in the bundle of the app that starts the server on a Mac | the key `EcranVersion` of its `Info.plist`, written by `tools/release.sh mac`: `0.1.0-beta.3`, where the system's own two keys say three numbers |
| The installer inside Ecran for a Mac | `EcranInstaller`: a service in the app's bundle, `Contents/XPCServices/EcranInstaller.xpc`, signed with no entitlement and so outside the sandbox; its identifier the app's and `.installer` (`live.ecran.app.installer`); its target `Ecran-macOSInstaller`, its one file `apps/client/mac/Installer/main.swift`. Never "the helper" in what a stranger reads. In Swift `InstallerProgram` (the program whole), `InstallerAsking` (what the app asks it), and the kit's target `Installer` (what it does to the machine: `AppSignature`, `Installed`, `Bringing`, `Swap`) |
| The installer's one word | `install`, then the app whose place it takes, the number of the program that must have ended, and `open` (after a press) or `leave` (after a quit): said by an older installer to the one in the newer app it copied beside its own, and by nobody else. In Swift `Install.word`, `Install.Asked`, `Install.Plan` |
| A newer Ecran on a Mac, while it takes the old one's place | `.Ecran (coming).app` beside the installed app, and the old one as `.Ecran (going).app` until it is taken away |
| The version whole, in the bundle of Ecran for a Mac | the key `EcranVersion` of the app's `Info.plist`, written by `tools/release.sh mac-app`, as the app that starts the server has it; a build that is no release has none |
| A release's list, in Swift | the kit's target `Releases`: `ReleaseVersion`, `Release` and `ReleaseFile` (a list and a line of it), `ReleaseSignature` and `ReleaseKeys` (the signature, and the project's keys), `HeldRelease` and `Updates` (what is made of the newest list of each kind), `UpdateChannel`, `UpdateCheck`, `Install` (the rules of an install) |
| An app's own updates, in Swift | the kit's target `Releases` has their rules and their ports: `UpdateFeed` (where the feed is asked, how much and how often, and what is made of an answer), `UpdateChoice` (what somebody chose, the device's own), `UpdateAsk`, `QuitInstall`, `InstallAnswer`, and the ports `UpdateFeedAsking`, `UpdateImages` with `ComingImage`, `UpdateKeeping` and `InstallerReaching`, with `AnsweredOnce` (an answer that several may give, given once); the target `Updating` has their adapters (`HTTPUpdateFeed`, `FolderImages`, `DefaultsUpdates`); the page's model is `UpdatesModel`, and its words the phrasebook's page `updates` (`UpdatePhrases`). In the Mac's app `TheInstaller` (the way to the installer), `AppDelegate` (the quit, and the app in front again), `UpdateSettings` (the settings' part "Updates"), `ThisApp.release` (the version that runs, from the bundle's `EcranVersion`: in Swift the key is `Install.versionKey`) |
| Where Ecran for a Mac keeps a newer version's image | the folder `updates` in the caches of the app's container (`~/Library/Containers/live.ecran.app/Data/Library/Caches/updates`): one file at the most, under the release's own name for it; `coming.new-file` while one comes. In Swift `ThisApp.updates`; a run apart has `updates-<its name>` |
| What an app's own ask of the update feed says it is | `Ecran-macOS (https://ecran.live)`: that an Ecran for a Mac asks, and never its version. In Swift `UpdateFeed.asker(on:)` |
| Why an app's ask of the update feed learnt nothing | one word each, which the app has the sentence for: `not-reached`, `nothing-to-give`, `too-large`, `not-signed`, `no-list`, `other-kind`, `older`. In Swift `NotHeard` |
| Why an app did not fetch a newer version's file | one word each: `not-reached`, `not-there`, `too-large`, `not-the-file`, `not-kept`. In Swift `NotFetched` |
| How an app's ask of its installer ended, as the app keeps it | `waits` (the newer app waits for this one to end), `silent` (the installer did not answer), or the installer's own word for why not. In Swift `InstallAnswer` |
| Why a newer Ecran was not installed on a Mac | one word each, which the installer answers and the app has the sentence for: `not-here`, `not-signed`, `no-release`, `not-the-projects`, `not-newer`, `no-image`, `not-the-image`, `not-opened`, `no-app-in-it`, `not-copied`, `not-signed-as-this-one`, `not-started`. In Swift `NotInstalled` |
| A release's vectors | `packages/contract/vectors/release.json`: what the server and an app each make of a version, a list, a signature, what the feed gives, and the newest list of each kind |
| The Swift package's product for the installer | `InstallerKit`: the targets `Releases` and `Installer`, and nothing else of the package |
| The firewall's rule on Windows | `Ecran Server`: the server's program, from the local subnet |
| The app in Flutter, its folder and its package | `apps/client/flutter`, `@ecran/flutter`: one app for a television with Google TV, Android phones, Windows and Linux, named for what the four share, as `ios` is. Its kit, the Dart package of everything that is not a page, `ecran_kit` in `kit/`. To a server it says what it runs on, by the platform words: `Ecran-androidtv/<version>` on a television |
| The Flutter app on Android | `live.ecran.app`, its id, its namespace and its Kotlin's package; to the system it is "Ecran". What it keeps of its server is the file `server` in the folder no backup reads, sealed by the key `live.ecran.app.server` of Android's keystore. Its banner `drawable/banner.xml`, its icon `mipmap-anydpi-v26/ic_launcher.xml` over `drawable/ic_launcher_background.xml` and `ic_launcher_foreground.xml` |
| A door between the Flutter app's Dart and its Kotlin | `live.ecran.app/<what>`, one a thing of Android's own: `live.ecran.app/finding`, `live.ecran.app/keeping`, `live.ecran.app/device`; said once in Dart, in `lib/system/channels.dart`, and once in Kotlin, in `Channels.kt`, a test holding the two equal |
| The phone's door | what a television with the Flutter app serves on the home's network while "Another server" shows, so that a server's address is typed on a phone: `http://<the television's address in numbers>:<a port the system gives>/<a word>`, the word eight letters and digits made anew at each opening; the form's one field is `address`. In Dart the port `PhoneDoor`, what is open `OpenDoor`, its page's words `DoorPage`, its adapter `SocketDoor` (`lib/system/door.dart`). It is no door of the app's Dart to its Kotlin, which is a channel |
| Where the Flutter app keeps a server's pictures | the folder `pictures` in the app's own folder of caches (on Android, what Dart calls the system's folder for what is not kept): a file a picture, under a hash that says nothing of its title, a week; thrown away at a pairing |
| The picture a phone's camera reads, in the Flutter app | `PhonePicture` (`kit/lib/picture`): a QR code worked out by the kit, drawn by `PhonePictureView`; the pictures it is held to are `kit/test/picture/known/<n>.txt`, written by `tool/known_pictures.swift` |
| Android, in that app | `live.ecran.app` |
| A desktop, in that app | `live.ecran.desktop` |
| The Go module | `ecran.live/server`, in `apps/server/core`: the domain as Go writes it, bound to no host of code or folder |
| The server's program | `ecran-server` |
| The server's program as a box's child | `ecran-server box`: the program started again by itself, to run a file plugin's text; nobody else says the word |
| The server's port | 32726 |
| The service announced | `_ecran._tcp`, in `local`: how a server is found on the home's network |
| The name a server announces | `Ecran`, unless its owner gave it another at the page ("This server"), or `ECRAN_NAME` says one, which then rules; `Ecran (2)` where the name is taken; `ECRAN_ANNOUNCE=off` announces nothing |
| The contract's paths | `/v1/…`: the contract's version first; a plugin's side of it too (a version's own path, which the plugin gives, aside) |
| A header of the contract's own | `Ecran-…`, each word capitalised, a dash between two: `Ecran-Device-Mark` |
| The contract's documents | `openapi.json`, what an app asks a server; `plugin-openapi.json`, what a server asks a service plugin; its kinds' schemas `plugin-…` |
| A plugin's name | what the operator calls it in `ECRAN_PLUGINS`: 2 to 32 small letters, digits and dashes; the file of its key in the folder `ECRAN_PLUGIN_KEYS` names; a row's id is told after it, `media/new` |
| The collection | the films and episodes in the folders the owner names at the page ("Collection", "Add a folder"), or the operator in `ECRAN_COLLECTION`, which then rules; the server plays them by itself; `collection` where a plugin's name would be, which no plugin may take; its row `collection/new` |
| A file plugin's name | what its head says it is called: the same letters as a service plugin's name, and never the collection's |
| A file plugin of the project's own | `plugins/<name>/<name>.js`, the name its head says, and `README.md` beside it; the first is `prize-winners`. A row's id is told after it, `prize-winners/best-picture` |
| The brief | the text an assistant is given to write a file plugin from, the same on every server: `apps/server/core/internal/web/brief.md` |
| A file plugin's head | the file's first lines, each a line comment: `// ==ecran-plugin==`, then one JSON object in lines that begin with `//` (`name`, `version`, `kinds`, `hosts`), then `// ==/ecran-plugin==`; its schema `file-plugin.json` |
| A plugin's key | one line of 32 visible characters or more, in its file; sent as `Authorization: Bearer …`, to the plugin alone |
| The stand-in plugin | `ecran-standin`, on `127.0.0.1:32727` unless told; its source `internal/standin` |
| The word that lets the owner's pages through in plain HTTP | `ECRAN_PLAIN_PAGES=home`: the one word the variable takes. Unset, a browser on another machine than the server's own is shown the ways in and no page; the page it is shown is `plain` (`templates/plain.html`) |
| The owner's cookie | `__Host-ecran` over HTTPS, `ecran` over plain HTTP |
| A device's credential | `<id>.<secret>`, in the header `Authorization: Bearer …`; never in an address |
| A pairing's code | eight digits, shown `1234 5678` |
| Where a pairing's code is typed | what the page that shows a code says, by the address the server was chosen at. In Swift `CodePlace` (its `opens`, the address at a name with a certificate; `onItsMachine`, `http://localhost:<port>` at an address of the home's; `opensHere`, what a browser on this device opens; `picture`, what a phone's camera reads), `OwnAddresses` (the machine's own addresses, as a port) and its adapter `SystemAddresses`; `ServerAddress.onItsOwnMachine` and `isOf(thisMachine:)` |
| A first start from an app | how a server with no owner is made somebody's from an app that can show a page: the word typed there, proved with the pairing's proof over what the server kept of it, the app paired as the server's first device, and the first start's own page opened in the app. In the contract `GET /v1/first-start` (the kind `first-start`: its one member `state` says `open`, `closed` or `owned`), `POST /v1/first-start` and `POST /v1/first-start/proof`, which carry the pairing's own kinds (`pairing-ask`, `pairing-answer`, `pairing-proof`, `pairing-done`); answered at home alone. Its vector `first-start.json`. In Swift `FirstStarting` (the way), `EcranFirstStart` (its adapter), `FirstStartModel` (the page's model); in the apps for a Mac and for iPhone and iPad `FirstStartPage` (the word's page), and on an Apple TV `NoOwnerPage` (the one sentence); where the page that shows is the one the owner is made at, `ServerPages.ownerIsMadeAt` and `PagesRule.makesTheOwner` |
| The user name a password manager saves the owner's sign-in under | `owner`: a field the pages carry beside a password that is chosen or asked at the sign-in, and the server reads nowhere |
| A guest | somebody the owner lets in, until a last day; their device is a guest's device |
| A guest's link | `https://<a name of the server's>/invite/<secret>`; a page, no part of the contract |
| A profile | somebody who watches: one of the home's people, or one under a guest. Its id is the making of the device that made it, `everyone` for the first profile of every device; in the contract `GET /v1/profiles`, and `PUT` and `DELETE /v1/profiles/<id>`; on the owner's pages "People", `/people` |
| A place | where a film or an episode stands for a profile: left at a second of its length, watched, or forgotten, and how long ago. In the contract `POST /v1/profiles/<id>/places` (a device tells) and `GET /v1/profiles/<id>/places?since=<mark>` (what changed); the kinds `place`, `places`, `places-told` |
| A mark | what a server hands a device with its places, and the device says back to be told what changed since: the server's own word, nothing in it for a device to read. A page of the history ends with one too (`more`), said back in `before` for the lines before it |
| The history | a profile's plays, a line a play, the one that began last first; the newest 2,000. In the contract `GET /v1/profiles/<id>/history?before=<mark>` (a page of 50), `DELETE /v1/profiles/<id>/history` (all of it) and `DELETE /v1/profiles/<id>/history/<line>` (one line); the kinds `history`, `history-line`; in the apps the page "History" |
| A list | the films and series a profile put aside to watch, which the apps call "My List": 100 titles, the one put on last first, the same on every device of the home or of the guest. In the contract `POST /v1/profiles/<id>/list` (a device tells what was put on and taken off) and `GET /v1/profiles/<id>/list?since=<mark>` (what changed); the kinds `list`, `list-line`, `list-told`. In Go `MyList` and `ListLine`, since a list alone is a release's; in Swift the device's own is `MyList`, the server's way `ListKeeping`, and what keeps the two together `ListTogether` |
| A line of a list | one film or series, `on` the list or taken `off` it, and how long ago: an id and no name. A line that says `off` goes after 30 days |
| The choices | what a profile chose once for every device of theirs: which subtitles are on by themselves, how they are drawn, whether intros are skipped, and the tracks chosen a title. In the contract `POST` and `GET /v1/profiles/<id>/choices`, as a list's; the kinds `choices`, `choices-told`. In Go `Choices`; in Swift `Choices`, `ChoiceKeeping`, `ChoicesTogether` |
| What a choice's members are called | `subtitles` (a `language`, or `off`), `look` (`size`, `background`), `intros` (`skip`), `cleared`, `tracks` (each `ids`, `audio`, `subtitles`); of a track `language`, `name`, `channels`, `forced`, `sounds` (with the sounds written out, for the hard of hearing), `off`: one word each, as every member of the contract |
| A track's own name | what a file calls one of its tracks ("Commentary"): somebody else's text, 64 characters at the most, kept with a choice and drawn nowhere by the server |
| A line | one play of a film or an episode by a profile: what, how far it went, when it began, and the device it was on. Its id is the server's own word, 16 small hex digits. In Go and in Swift a `HistoryLine` |
| What a device says of a place it plays itself | `here`, true, in a `place` it tells: the one word a line of the history is made of. Never said of what a device knew before or was told, and never by a server |
| Where the server keeps what a person watched | the folder `people` in the records' folder: a folder for the home (`home`) and one for each guest, up to four files a profile, `<profile>.places.json` (where its films stand), `<profile>.history.json` (its plays), `<profile>.list.json` (its list) and `<profile>.choices.json` (what it chose), a guest's id and a profile's written in hex |
| The catalogue | what an app shows of a film or a series: its name, what it is about, who is in it, a series' episodes, its pictures. The server asks its source for it with the owner's key and keeps a copy. On the owner's pages "Catalogue", `/catalogue`; never "the collection", which is the home's own files |
| A title, in the contract | `GET /v1/titles/<imdb id>?kind=<movie or series>&language=<two letters>`; the kind `title`. In Go `CatalogueTitle` (a `Title` there is an id and a kind); in Swift a `TitleDetail`, from a `TitleKeeping` |
| A picture, in the contract | `GET /v1/pictures/<imdb id>/poster`, `/wide` (the wide picture behind a title's page), `/logo` (its name as artwork), and `/<season>/<episode>` for an episode's: bytes, no kind of the contract's. Its words in a `title`: `pictures` (which there are), and `picture` on an episode |
| The catalogue's source | TMDB (The Movie Database), by the name it asks for: "TMDB", never another spelling. In Go `domain.CatalogueSource`, its one adapter `adapters/tmdb`; its hosts `api.themoviedb.org` and `image.tmdb.org` |
| The catalogue's key | what TMDB calls the "API Read Access Token", pasted at the page; "the key" in every sentence of the server's |
| The catalogue's copy | the folder `catalogue` in the records' folder: `found`, `titles`, `pictures`, `shelves`, `ids`; a file's name ends in the day it was fetched |
| A shelf | a row of the catalogue's to browse: what is popular, new, best rated or trending, of films or of series, of one genre or of anime. Never a "row", which is the server's own (its collection, its plugins). In the contract `GET /v1/shelves?page=<home, series, movies or anime>` (which shelves a page has: the kind `shelves`) and `GET /v1/shelves/<id>?language=<two letters>` (a shelf's titles: the kind `shelf`). In Go `CatalogueShelf`, its titles `ShelfTitle`, what the source lists `CatalogueListed`; in Swift a row that the server named: a `ShelfQuery` that carries the server's word for it (`named`), and under its heading a `Shelf`, as every row of a page; the page it is asked of a `ShelfPage` |
| A shelf's id | the server's own word, small letters, digits and dashes: `series-popular`, `movies-new`, `series-top-rated`, `movies-trending`, `movies-genre-comedy`, `anime-series-popular`. Nothing in it is for an app to read: a shelf says its `kind`, its `order` (`popular`, `top-rated`, `new`, `trending`), its `genre`, whether it is `anime`, and its `year` |
| A genre, in the contract | the server's own word for it, small letters and dashes: `comedy`, `science-fiction`, and of a series `action-adventure`, `scifi-fantasy`; an app has the words for it in each language |
| A search | what the catalogue finds for what somebody typed. In the contract `POST /v1/search`, asked with the kind `search-ask` (`words`, `language`) and answered with the kind `search` (`series`, `movies`); the words are in a body, never in an address. In Go `CatalogueSearch` |
| What a press does | what the server says and an app words: what a profile has to go on with, what plays next, what it has finished. In the contract `GET /v1/profiles/<id>/continuing` (the kind `continuing`: twelve lines at the most, in the order they are drawn in), `POST /v1/profiles/<id>/next` (asked with the kind `next-ask`: a title, and `after` an episode; answered with the kind `next`) and `GET /v1/profiles/<id>/watched` (the kind `watched`). In Go `domain.Continuing`, `ContinuingLine`, `NextPlay`, `WatchedTitle`, and the acts `acts.Next`; in Swift the server's way `NextKeeping`, its lines `ContinuingLine` and `NextPlay`, and what the pages are handed `NextTogether`; in the apps the pages keep their names ("Continue watching", "Watched") |
| Why a film or an episode is what plays | one word of the contract's: `left` (it goes on at its second), `next` (it follows the episode finished last, or the one asked after), `new` (the same, first shown after the day that one was finished: of what there is to go on with alone), `first` (nothing of the title was played), `again` (it was watched to its end) |
| The catalogue's stand-in | `internal/standin.Catalogue`, in a server built with the tag `stage`: no part of a release |
| What the server's ask of TMDB says it is | `Ecran-server (https://ecran.live)`, as its ask of the update feed |
| The mark of another that an app must show | `packages/brand/others/<whose>.svg`: its owner's own file, unchanged, and no drawing of Ecran's. The first is `tmdb.svg`, TMDB's logo ("Primary short (blue)" of its own page of logos); in an app's images it is `TMDB`, copied there by the app's `Config/make-icons.swift` |
| A server's own pages, in an app | what an app that can show a page shows of the pages a server's owner manages it by: the settings' button "Manage this server…" (the Mac's menu, "Manage This Server…"), in Romanian as that language writes it. In Swift `ServerPages` (what an app is handed, by `ServerWays.pages(on:)`), `PagesRule` (who may answer and which addresses are opened), `ServerPagesModel` (the page), and in each app `ServerPagesWeb` (the system's web view) and `PagesStores` (what takes a left server's store away); the Mac's window `server-pages`. An Apple TV, which can show no page, says where a server is managed from |
| The link scheme | `ecran://` |
| The User-Agent | `Ecran-<platform>/<version>`: `Ecran-tvOS/1.0`; the server's, to a plugin, is `Ecran-server/<version>`; a tool's says what it is, `EcranRig-dltest` |
| What the server's own ask of the update feed says it is | `Ecran-server (https://ecran.live)`: that a server asks, and never its version |
| A release, and an update | what is made is a "release": its tag, its script, its list, its signature. What a server asks, is told and chooses of a newer one is an "update": the update feed, the card "Updates", `ECRAN_UPDATES`, `acts.Updates` |
| A release's tag | `v0.1.0`: `v` and the version, three numbers; of a beta `v0.1.0-beta.1`; `0.0.0` is the version of no release |
| A beta's version | `0.1.0-beta.1`: the three numbers, `-beta.` and a number from 1. The one word a version has: no `rc`, no `alpha`. A beta is before the stable release of its three numbers. In a file's name and a list whole; inside a package for Linux `0.1.0~beta.1`; in a Mac's bundle the three numbers |
| A channel | which releases a server follows: `stable`, or `beta`, which is the betas too. It is also the kind a release is, by its version's shape. On the page "Stable" and "Beta"; in Go `domain.UpdateChannel` |
| What a server's owner is told of | `all` (every newer release), `security` (those alone that mend the version that runs), `off` (nothing, and nobody is asked). On the page "Check for updates": "All releases", "Security fixes only", "Off"; in Go `domain.UpdateCheck` |
| The update feed | `updates.ecran.live`: the one host a server asks whether a newer version is out. `https://updates.ecran.live/stable.txt` is the newest stable release's list, `https://updates.ecran.live/beta.txt` the newest beta's, each with its signature's lines after it |
| A release's file at the update feed | `https://updates.ecran.live/releases/<version>/<the file's name>`: a file that a server fetches, or that an app fetches for itself, and no other file of a release. Today the two setups for Windows and the image for a Mac, which a server fetches, and the image of Ecran for a Mac, which that app fetches; in Go `domain.UpdateFileAddress`, in Swift `UpdateFeed.address(of:in:)`, and which they are `tools/release.sh fetched` |
| Where the update feed's files are kept | a bucket at Cloudflare's R2, `ecran-updates`, which the name `updates.ecran.live` is connected to: `stable.txt`, `beta.txt`, a release's files that a server or an app fetches under `releases/<version>/`, and a dry run's under `dry-run/`, where no server asks. Written by the release's run alone (its job `publish`) |
| What installs a newer version where a server runs | what the server's starter says in `ECRAN_INSTALLED_BY`: `setup`, a release's setup for Windows; `image`, the app in a release's image for a Mac; and `hand`, that app where it cannot put a newer one in its own place, for which nothing is fetched. In Go `domain.Installer`, `domain.InstalledBy` (with the processor); a server told of none fetches no file |
| When a newer version's file is fetched | `itself` (once its owner is told of the version) or `press` (on the page's button alone). On the page "Fetch a newer version by itself", a box; in Go `domain.UpdateFetch` |
| When a newer version that was fetched is installed | on its owner's press alone, which is what records that say nothing say, or `itself`: by the server's own word too, once no device has played from it for 30 minutes, one try a version. On the page "Install a newer version by itself", a box that is not ticked at first; in Go `domain.UpdateInstall` (`InstallPress`, `InstallItself`), the one try `domain.InstallTry`, the time `domain.InstallQuiet`, and how the server stands with its plays `domain.Quiet` |
| Where a server keeps the newer version's file | the folder `updates` in the records' folder: one file at the most, under the release's own name for it; `coming.new-file` while one comes |
| The stand-in for the server, on Windows | `server-standin` (`apps/server/windows/cmd/server-standin`): says the lines a file tells it to, as the server's log says a line, and waits; put in the server's place by `tools/installed.ps1` on the CI's machine, and no part of the app or of a release |
| A release's own words | `docs/releases/<version>.md`: what is in the release, written by a person in a commit before the tag; the run puts it on the release's page under what it writes itself |
| The container's image at the registry | `ghcr.io/ecran-live/ecran-server:<version>`, one name for both processors, handed there by the release's run. The names that move: `beta` (the newest beta, and a newer stable release in its place), `stable` (the newest stable release), `latest` (beside `stable`, and not there before a first stable release) |
| The lowest safe version | `safe <version>`, the fourth line of a release's list: every version of the list's kind below it has a fault of security that a newer one mends. Written by a person into `tools/release-safe.txt`, two lines, `stable <version>` and `beta <version>` |
| A release's programs | `ecran-server-<version>-<system>-<arch>`: `macos`, `linux`, `windows`; `arm64`, `amd64`; `.exe` after it for Windows |
| A release's setup for Windows | `ecran-server-<version>-windows-<arch>-setup.exe`, a processor each |
| A release's package for Linux | `ecran-server-<version>-linux-<arch>.deb`, a processor each; to the system's own list of what is installed it is `ecran-server` |
| A release's image of a container | `ecran-server-<version>-linux-<arch>-image.tar`, a processor each; loaded, it is `ecran-server:<version>` |
| The service on Linux, and its account | `ecran-server.service`; the account and its group `ecran-server`, with no home |
| Where the server keeps its records on Linux | `/var/lib/ecran-server` as the package's service; `/records` in a container, a volume |
| What the server runs as in a container | the number `65532`, for the person and the group: no account of any system, and not root |
| The stage | `ecran-stage` (`apps/server/core/cmd/ecran-stage`): the server and the stand-in plugin started on this machine alone, the owner made, a code typed for whoever asks; run by an app's end-to-end spec, and no part of the server |
| The program that writes a release's files for Linux | `ecran-linux` (`apps/server/core/cmd/ecran-linux`): `deb` and `image`, and `together`, the two images as the one a registry is handed; run by `tools/release.sh`, and no part of the server |
| A release's image for a Mac | `ecran-server-<version>-macos.dmg`, one for both processors, the volume "Ecran Server"; `not-notarized-….dmg` for one that was not sent to Apple, which is in no list |
| A release's file of an app | `ecran-<version>-<system>…`: the product by its bare name, where the server's files say `server` |
| A release's image of the app for a Mac | `ecran-<version>-macos.dmg`, one for both processors, the volume "Ecran", made by `tools/release.sh mac-app`; `not-notarized-….dmg` for one that was not sent to Apple, which is in no list |
| What a built app carries of what others wrote | the folder `Acknowledgements` in its resources, and beside the app in its image; the libraries' own part of it `Licences` (`libraries.json`, `texts/`), kept in `packages/apple-player` |
| A release's list | `ecran-<version>.txt`, its signature `ecran-<version>.txt.sig`; the newest of each kind at the update feed, the signature's lines after it |
| What a release's signature is made for | the namespace `ecran-release`; its signer is `releases@ecran.live` in the file of keys |
| What a dry run's signature is made for | the namespace `ecran-dry-run`: the release's key tried by a run started by hand, over a list that is a release's to no server |
| The CI's environment for a release | `release`: what a release's tag and the main branch alone may use, and where what signs is kept. Its secrets: `RELEASE_KEY` (the key in use, as OpenSSH writes one, with no passphrase); `AZURE_TENANT_ID`, `AZURE_CLIENT_ID`, `AZURE_CLIENT_SECRET`, `AZURE_SIGNING_ENDPOINT`, `AZURE_SIGNING_ACCOUNT`, `AZURE_SIGNING_PROFILE` (Microsoft's signature; the last three are names and no secrets, kept as secrets so that no run's lines say them); `MACOS_CERTIFICATE` (the Developer ID's `.p12`, in base64), `MACOS_CERTIFICATE_PASSWORD`; `NOTARY_APPLE_ID`, `NOTARY_PASSWORD` (an app-specific one), `NOTARY_TEAM_ID`; `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` (what writes the update feed's bucket and nothing else; the first is a name and no secret, kept as one so that no run's lines say it). Its one variable: `TRAKT_CLIENT_ID` |
| The program that holds a signed program for Windows to the one built | `same-but-signed` (`apps/server/windows/cmd/same-but-signed`), over `internal/signature`; run by the release's run and by `tools/release.sh same`, and no part of the app |
| What a fetch for a file plugin says it is | `Ecran-plugin/1 (https://ecran.live)`: the contract's version of what a file is, never the server's own version |
| Kinds of content (in the API and in a plugin's manifest) | `movie`, `series`, and room for `channel` |
| Platform words (folders, CI, logs) | `tvos` `ios` `macos` `android` `androidtv` `web` `desktop` `tizen` `webos` |
| Environment variables | `ECRAN_…`, flat, one underscore between words: `ECRAN_DATA_DIR`, `ECRAN_PRIVATE_LIST`; a unit ends the name (`_GB`, `_S`); a feature's switch is the feature's name, `off` to turn it off. A variable that other software reads or sets keeps that software's name (`TZ`, `NODE_ENV`; `HOME`, on Windows `USERPROFILE`, where the owner's list of the machine's folders begins). What `tools/release.sh` is told of an app's build is the build setting's own name (`BUNDLE_ID_PREFIX`, `TRAKT_CLIENT_ID`) |
| Launch agents, log subsystems | `live.ecran.<service>` |

## Rules

1. **Nothing private enters this repository, in any commit.** Its
   history is public, so a leak in one commit is a leak for good: no
   key or token, and no address, user name, device name or person of
   anybody's own setup, in a file, a file's name, a commit message or a
   commit's author. `tools/scan.sh` checks for it (gitleaks, the
   maintainers' private list where it is present beside this
   repository, and the former name), and the hooks in `tools/hooks` run
   it on what is staged and on the message before every commit. Do not
   commit past it (`--no-verify`); where it is wrong, mend the scan
   (what gitleaks misreads as a key is allowed, narrowly, in
   `.gitleaks.toml`). Examples and fixtures use made-up values:
   `server.example.com`, `192.0.2.10`, `user@example.com`.
2. **Names come from the table above.** A new kind of name is added to
   the table first, then used.
3. **Carry first, improve after.** A change that carries code in from
   the old repository changes its names and nothing else. Reformatting,
   another test runner, a shared package cut out of an app: each is a
   change of its own, after the carried code is shown to behave as it
   did.
4. **The former name does not cross.**
   `git grep -i -E 'open[-_ ]?indexing'` finds nothing here, and the
   scan fails on it.
5. **The wordmark is never a fallback font**: Comfortaa Bold from the
   file in the repository, or outlines made from it.
