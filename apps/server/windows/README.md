# The server on Windows

`Ecran Server.exe`: a mark in the tray and no window. It starts the
server that is beside it, hands a first start's word to the browser,
says how the server stands, and opens when its person signs in. **It is
its own setup**: opened from anywhere but the folder it is installed
into, it asks whether to install itself. What it does and against what
is a page of the spec,
[`docs/spec/on-windows.md`](../../../docs/spec/on-windows.md); this page is
how it is built.

**It was run on the CI's Windows machines, and by no person at their
own.**

## The menu

| Line | When | What it does |
|---|---|---|
| The server is starting / running / stopped | always, first | nothing: it says |
| The server is not running, and under it why | the server did not start, or ended by itself | nothing: the second line is the server's own last words, cut at 80 characters |
| Version 0.2.0 is out | the server said so since its last start | opens the server's page "This server", while the server runs |
| Version 0.2.1 is out, a security fix | the server said that the version it runs has a fault of security, which that one mends | the same |
| Install version 0.2.0 and restart | the server said since its last start that it fetched that version's setup | asks, then starts that setup with the word `install`: it ends the app and the server, installs over them and starts the app |
| Open the server's page | the server runs | opens `http://localhost:32726/` |
| Stop the server / Start the server | always | |
| Open at sign-in, ticked while it is so | always | switches it |
| Let devices reach this server | always | asks an administrator for the firewall's rule |
| Show what the server wrote | always | opens `%LOCALAPPDATA%\Ecran Server\server.log` |
| Quit Ecran Server | always | stops the server, then ends |

The menu is built anew each time it is opened, from how the server
stands then.

## Its words

The app is started with one word at the most, and each is said by the
callers named here and by nobody else:

| Word | Said by | What it does |
|---|---|---|
| none | its person; Windows at sign-in | from the folder it is installed into: the app. From anywhere else: the setup, which asks first |
| `install` | what installs it with nobody to ask: the app itself, of the setup of a newer version that the server fetched; and the CI's script | the setup, without its question and without a window |
| `uninstall` | Windows' list of what is installed | takes the app away, where it is the installed one |
| `rule`, `unrule` | the app itself, as an administrator | tells the firewall of the server beside the program, or takes that out |

## How it is built

A Go module that requires no other, `ecran.live/server-windows`, its
packages the boundaries:

- **`internal/piece`** is everything that is not a call of Windows',
  and is tested on every system:
  - `Said`, `Reading`: a line of the server's, as the app understands
    it. The sentences are the server's own files
    (`apps/server/core/cmd/ecran-server/testdata/said`). **A first start's
    word is in one kind of `Said` and in nothing else.**
  - `Local`, `PageWithWord`: the addresses the app opens. An address
    from the server's lines is taken only as `http://localhost:<port>/`.
  - `Standing`, `Face`: how the server stands, and what the menu then
    says.
  - `Setup`, `After`: the setup of a newer version that the server
    fetched, as a file the app may run. **Of what the server said only
    a version is in its name, and only a version newer than the app's
    own has one.**
  - `Written`: the lines kept for the owner to read, without the word,
    to 1 MiB.
  - `Places`: where everything is, under the person's own folders.
  - `Listed`, `AtSignIn`, `Rule`, `Removal`: what an install writes and
    what takes it away, each as a value.
- **`internal/child`** is the server as the app's child: started, heard
  to its last line, asked to end, ended. Its tests start a stand-in for
  the server on every system.
- **`internal/win`** is Windows' own calls, written by hand on the
  standard library, and nothing else: the tray's mark and its menu, the
  registry's half that is the person's, the question for an
  administrator, a line of the Start menu, the job that ends the server
  with the app and lets a setup out of it, the console borrowed to ask
  the server to end. Its tests run where Windows is.
- **`internal/inside`** is the server a release's setup carries: with
  the build tag `release`, the release's own program for the processor;
  without it, none.
- **`internal/resource`** writes the file the linker takes the app's
  picture, its own words and what it asks of Windows from. The picture
  is drawn from `packages/brand/brand.json`, in whole numbers, so that
  every machine writes the same bytes.
- **`cmd/ecran-server-windows`** is the wiring: it decides nothing.
- **`cmd/make-resource`** writes the two kept files,
  `cmd/ecran-server-windows/resource_windows_<processor>.syso`.
- **`cmd/server-standin`** is a stand-in for the server, for a machine
  that is thrown away: it says the lines a file tells it to and waits.
  `tools/installed.ps1` puts it in the server's place to see the app
  install on the server's word. It is no part of the app.

```bash
go test -race ./...                 # in this folder, on any system: everything but Windows' own calls
GOOS=windows go vet ./...           # that the rest builds
go run ./cmd/make-resource          # the two kept files anew, when the brand's numbers or the app's words change
```

On Windows, `go test ./...` runs the tests of Windows' own calls too.

## The setup, put together

`tools/release.sh build` makes it, a processor each, on any system: it
puts the release's own Windows program where `internal/inside` takes it
in from (a place git does not look at), builds this module with the tag
`release`, without a console, the version put in by the linker, and
takes the program away again. `tools/release.sh setups <version> <a
folder>` builds the two setups alone, over the two programs for Windows
that are in the folder: **a release's setup holds the program as
Microsoft signed it**, so the release's run builds it between the two
signatures ([on-windows.md](../../../docs/spec/on-windows.md), "The
setup and the release's list").

**`cmd/same-but-signed`** holds a signed program to the one that was
built (`internal/signature`): the same bytes, but for the three things
a signature writes. It is how a release's files for Windows, whose
hashes are nobody's who builds the commit, are held to the source all
the same, by the release's run and by `tools/release.sh same`. It is
run on any system, and is no part of the app.

A build without the tag has no server inside it: it installs nothing,
and says so.

`tools/installed.ps1 <a folder>` installs a setup out of a release
built into the folder, and takes it away again, holding each step. **It
changes the machine it runs on**, and is the CI's.
