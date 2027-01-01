# The server on a Mac

`Ecran Server.app`: a mark in the menu bar and no window. It starts the
server that is inside it, hands a first start's word to the browser,
says how the server stands, and opens when its person signs in. What it
does and against what is a page of the spec,
[`docs/spec/on-a-mac.md`](../../../docs/spec/on-a-mac.md); this page is
how it is built.

## The menu

| Line | When | What it does |
|---|---|---|
| The server is starting / running / stopped | always, first | nothing: it says |
| The server is not running, and under it why | the server did not start, or ended by itself | nothing: the second line is the server's own last words, cut at 80 characters |
| Version 0.2.0 is out | the server said so since its last start | opens the server's page "This server", while the server runs |
| Version 0.2.1 is out, a security fix | the server said that the version it runs has a fault of security, which that one mends | the same |
| Open the server's page | the server runs | opens `http://localhost:32726/` |
| Stop the server / Start the server | always | |
| Open at sign-in, ticked while it is so | always | switches it; where the system wants a word first, its own Login Items are opened |
| Show what the server wrote | always | opens `~/Library/Logs/Ecran Server/server.log` |
| Quit Ecran Server | always | stops the server, then ends |

The menu is built anew each time it is opened, from how the server
stands then.

## How it is built

A Swift package with no dependency, two targets, and the compiler
between them:

- **`Piece`** is everything that is not the menu, on Foundation alone:
  - `Said`: a line of the server's, as the app understands it. The
    sentences are the server's own files
    (`apps/server/core/cmd/ecran-server/testdata/said`). `Reading` reads the
    bytes as they come, and gives each line with what of it may be kept:
    **a first start's word is in one case of `Said` and in nothing
    else**.
  - `Opening`: the addresses the app opens. An address from the
    server's lines is taken only as `http://localhost:<port>/`.
  - `Server`: the server as the app's child. It is told its records'
    folder and a home, and nothing else.
  - `Left`: a server the app left behind, ended before another starts.
  - `Places`: where the records and the kept lines are.
  - `Written`: the lines kept for the owner to read, without the word,
    to 1 MiB.
  - `Standing` and `Face`: how the server stands, and what the menu
    then says.
- **`ServerApp`** is the menu and the wiring, on AppKit: it decides
  nothing. It is the one place that registers the app to open at
  sign-in (`AtSignIn`).

**A view holds no logic**: what a line means, what the menu says and
what is opened are `Piece`'s, and are tested there.

```bash
swift test          # in this folder, on a Mac
swift build         # the app's program alone: it finds no server beside it, and says so in its menu
```

## The app, put together

There is no Xcode project. `tools/release.sh mac` is the one way the
app is made:

```bash
tools/release.sh build 0.1.0 <a new folder>     # the six programs and their list
tools/release.sh mac 0.1.0 <that folder> "Developer ID Application: …" <a profile>
```

It builds the package for both processors, lays the bundle out, puts in
the two macOS programs of the release (each held to its line of the
list first), draws the icon and the menu bar's mark from
`packages/brand` (`Config/make-icons.swift`; nothing it draws is kept
here), writes the identifier and the version into `Config/Info.plist`'s
copy, signs from the inside out, has Apple notarize the app and then
the image, and writes the image's line into the list.

- **The Developer ID and the notary's credential are in a keychain**,
  and are named on the command line: neither is in a file here. The
  profile is what `xcrun notarytool store-credentials <a profile>` kept.
  A keychain other than the login's is named after the profile: a
  release's run makes one for itself and takes it away
  ([on-a-mac.md](../../../docs/spec/on-a-mac.md)).
- **`-` for the identity** signs for nobody, and then takes `none` for
  the profile: the app is built and laid out, for a run that has no
  certificate.
- **`none` for the profile** sends nothing to Apple. The image is then
  `not-notarized-….dmg`, opens on the Mac it was made on and on no
  other, and is written into no list: for trying the app.
- **The identifier's root** is `live.ecran` unless `BUNDLE_ID_PREFIX`
  says another: a build signed by another team says its own. Nothing in
  the code names an identifier.

## What stays open

Said in the spec's page, under "What this does not answer": nothing
runs before a sign-in; a server that ends by itself stays ended; a
newer version is dragged over the old one by hand; the image is built
by one machine.
