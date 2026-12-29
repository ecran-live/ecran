# Contributing to Ecran

Ecran is open source under the [Apache License 2.0](../LICENSE): the
code is here to be read, run and forked. What the project takes from
others, for now, is **issues: bug reports and feature requests.**

Everybody who takes part follows the
[code of conduct](../CODE_OF_CONDUCT.md).

## Report a bug

[Open a bug report](https://github.com/ecran-live/ecran/issues/new?template=bug_report.md)
with:

- the steps to reproduce it, what happened and what you expected;
- the commit you run, and how you run it (the Apple TV app in the
  simulator, or on which Apple TV and tvOS; the server on which
  system, and every variable you set but its values);
- the lines of the app's log from that moment
  ([the app's README](../apps/client/apple-tv/README.md), "Launch arguments",
  says where the app keeps it and how it is copied off a device), or
  what the server wrote.

**Take out of anything you post:** a device's credential, the
server's first-start word, its `records.json`, a key,
and an address of your own network.

A vulnerability is not reported in an issue: see
[SECURITY.md](../SECURITY.md).

## Propose a feature

[Open a feature request](https://github.com/ecran-live/ecran/issues/new?template=feature_request.md)
that describes:

- the problem you are solving: what you were trying to do and what
  stood in the way, not only the mechanism;
- the behavior you would like to see;
- any idea of how it could be built (optional).

An issue is not the place to ask where to find something to watch.

## Pull requests are not taken, for now

Ecran has one maintainer, and a change costs its reviewer as much as
its author. Until that changes, a pull request is closed with a pointer
to this page, however small it is: say what is wrong or what is missing
in an issue instead. A fix described well in an issue is as welcome as
a patch.

A fork is free to go its own way: the licence asks for nothing but its
own terms.

## How the repository is worked on

For those who run a fork, or read the history.

Needs Node 22 or newer, pnpm 10, Go and
[gitleaks](https://github.com/gitleaks/gitleaks). The server names the
Go it is built with in `apps/server/core/go.mod`, and a Go from 1.21 on
fetches that version by itself. The Apple TV app needs a Mac with
Xcode ([apps/client/apple-tv/README.md](../apps/client/apple-tv/README.md)).

```bash
pnpm install               # also points git at the hooks in tools/hooks
pnpm turbo test            # the tests of every package
pnpm turbo typecheck
pnpm turbo lint            # each package's own lint: the server's gofmt and go vet
pnpm biome check .         # lint and format; `pnpm lint:fix` mends what it can
tools/scan.sh              # the scan, over the files and the whole history
```

- One package alone: `pnpm --filter @ecran/brand test`.
- The server's tests are Go's (`go test -race ./...` in `apps/server/core`,
  which is what `pnpm --filter @ecran/server test` runs). The CI runs
  them on Linux and on Windows.
- The Swift package's tests run on a Mac
  (`pnpm --filter @ecran/apple-kit test`); elsewhere that command does
  nothing. The CI runs them in a job of its own on a Mac where the
  repository is public.
- The Mac app has an end-to-end spec
  (`pnpm --filter @ecran/mac e2e`, on a Mac): the app itself, driven
  as a person drives it, against a real server that the run starts and
  ends. It takes the pointer and the keyboard for a minute, and macOS
  may ask once whether UI testing is allowed
  ([its README](../apps/client/mac/README.md), "The end-to-end spec"). What
  needs no screen is held without one, in seconds: the Swift package's
  ways to a server against the same real server
  (`pnpm --filter @ecran/mac e2e:kit`).
- The app for iPhone and iPad has an end-to-end spec too
  (`pnpm --filter @ecran/ios e2e`, on a Mac): it runs in a simulator
  that needs no window, and takes nothing of the Mac's screen
  ([its README](../apps/client/ios/README.md), "The end-to-end spec").

### The scan before every commit

This repository's history is public, so what enters one commit is out
for good. That is why a scan runs before the commit exists and not
after. `pnpm install` sets git's `core.hooksPath` to `tools/hooks`;
from then on `pre-commit` runs `tools/scan.sh --staged` over what is
staged (the changes, the files' names, and the name and address the
commit will carry), and `commit-msg` runs it over the message.

The scan makes three checks:

1. **Keys and tokens**, with gitleaks.
2. **The maintainers' private list**: names and addresses that belong
   to the people who run the project and not to the project. It is
   kept outside this repository; where it is absent, as in a fork, the
   scan says so and goes on without it. `ECRAN_PRIVATE_LIST` can point
   at a list of your own, one entry a line.
3. **The product's former name**, which does not cross into this
   repository.

It ends with `scan: clean`, or it says what it found and the commit is
refused. Without gitleaks installed it cannot run, and the commit is
refused too. Examples and fixtures use made-up values:
`server.example.com`, `192.0.2.10`, `user@example.com`.

### Commit messages

```
area: what is now so

A short body: what was so before and why it changed.
```

The first line says what is true once the commit is in, not what was
done to get there: `apple-tv: the app says it has no server`. A message
names no person, no machine and no date.

### The docs change with the code

- A screen of the Apple TV app that changes, changes its section of
  [the app's README](../apps/client/apple-tv/README.md) in the same commit:
  that file is the app's design record.
- A rule of the server that changes, changes its page of
  [docs/spec](spec) in the same commit; a variable, the table in
  [docs/server/configuration.md](server/configuration.md); something
  it keeps, [docs/server/records.md](server/records.md).
- A path of the contract that changes, changes
  [packages/contract](../packages/contract/README.md): the document,
  the schema and the examples.
- **The server depends on Go's standard library and
  `golang.org/x/crypto`, and on nothing else.** (With it the Go team's
  list of certificate authorities, a module of its own in the same
  repository.) Another dependency is a decision of its own, not a line
  in a change.
- A dependency added or changed changes
  [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md).
- A doc and a comment say what is so and why: never who, when or where.
