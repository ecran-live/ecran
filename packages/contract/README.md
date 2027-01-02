# The contract

What an app asks an Ecran server, and what the server asks a service
plugin, written down once, for the server, for every app, for anybody
who writes a client of their own and for anybody who writes a plugin.

```
openapi.json              what an app asks a server: every path, by hand, OpenAPI 3.1
plugin-openapi.json       what a server asks a service plugin, the same way
schemas/<kind>.json       one JSON Schema (2020-12) for each kind of answer
examples/<kind>/good/     answers of that kind as they should be
examples/<kind>/bad/      answers that must be refused, each named after its fault
vectors/                  what a pairing's arithmetic must give, value by value;
                          and what is made of a release's list, text by text
tests/contract.test.ts    holds them to each other
```

**It is small today**: what answers here and which contract it speaks
(`GET /v1/server`); the two steps by which a device is paired
(`POST /v1/pairing`, `POST /v1/pairing/proof`); who a paired device is
to the server (`GET /v1/device`); what there is to play of a title
(`POST /v1/versions`), where a version's parts are (`POST /v1/skip`),
that one began to play (`POST /v1/started`), the rows of a device's
first screen (`GET /v1/rows`), a version's bytes
(`GET /v1/play/{play}`); who watches on the devices of a home or of a
guest (`GET /v1/profiles`, and `PUT` and `DELETE /v1/profiles/{profile}`
for one of them); where a profile's films and episodes stand, so that
what was left on one device goes on at its minute on another
(`POST /v1/profiles/{profile}/places` to say it, `GET` with a mark for
what changed); the history of a profile's plays, a line a play with the
device it was on, which the server makes of the places a device says it
plays itself (`GET /v1/profiles/{profile}/history`, a page at a time;
`DELETE` for all of it, and `DELETE …/history/{line}` for one line); the
titles on a profile's list (`POST /v1/profiles/{profile}/list` to say
what was put on and taken off, `GET` with a mark for what changed); what
a profile chose once for every device of theirs, the subtitles' language
and look, whether intros are skipped, and the tracks chosen a title
(`POST /v1/profiles/{profile}/choices`, and `GET` with a mark); what the
server's catalogue says of a film or a series, in the app's language
(`GET /v1/titles/{title}`), and a title's pictures, which are bytes the
server hands over and no address of anybody else's
(`GET /v1/pictures/{title}/{picture}`, and `…/{season}/{episode}` for an
episode's); which shelves of the catalogue a page of an app has, and a
shelf's titles (`GET /v1/shelves`, `GET /v1/shelves/{shelf}`), which are
not the server's own rows; what the catalogue finds for what somebody
typed, which is sent in a body (`POST /v1/search`); what a press does,
which the server says and an app words: what a profile has to go on
with (`GET /v1/profiles/{profile}/continuing`), what a title's Play
means for it or what follows an episode, the title in a body
(`POST /v1/profiles/{profile}/next`), and what it has finished
(`GET /v1/profiles/{profile}/watched`); and the shape of a
failure.

## A service plugin's side

`plugin-openapi.json` is all somebody who writes a service plugin
needs: what the server asks (`GET /v1/plugin`, then `versions`,
`skip`, `started`, `rows`, each a `POST` with the question in its
body, and a version's bytes at the path the plugin gave it, under
`components/pathItems/version`), what it is told of the device that
asks, and what it may answer.
Its kinds' schemas are `plugin*.json`; `skip` is the same on both sides.

**What a device is answered is not what a plugin answered.** The server
reads a plugin's answer within a time and a size, and copies it member
by member into the device's kinds: a version's `path` becomes the
reference `play`, which the server sealed; a row's id is told after the
plugin's name; a member the server did not ask for goes nowhere; an
item that is not as the schema says is left out. The server's
safeguards are in [docs/spec/plugins.md](../../docs/spec/plugins.md).

A kind is what is sent as well as what is answered (`pairing-ask`,
`pairing-proof`), and what travels sealed inside a pairing
(`introduction`, `handover`).

## Finding a server

A server on the home's network announces itself by multicast DNS and
DNS-SD (Bonjour) as a service of the type `_ecran._tcp` in `local`: a
name for a person to read, an address (IPv4) and a port, and an empty
`TXT` record. An app lists what its system's finder gives it, connects
to the address, and asks `GET /v1/server` there whether it is an Ecran
server that speaks its contract. Where nothing is found, an address is
typed; the port is 32726 unless one is given. A name in the list proves
nothing about the server: the pairing does. What the server says and to
whom is in [docs/spec/finding.md](../../docs/spec/finding.md).

## A file plugin's head

A file plugin is one file of JavaScript that an owner pastes into the
server's page. It asks nothing over HTTP and is asked nothing over it, so
no document has a path for it. What the contract has of it is its head:
what the file says it is, in its first lines.

```js
// ==ecran-plugin==
// {
//   "name": "winners",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["lists.example.org"]
// }
// ==/ecran-plugin==
export async function rows(ask, host) { /* ... */ }
```

`schemas/file-plugin.json` is the object between the two lines, with good
and bad examples as every kind has. The lines around it are not JSON and
are in no schema: the first line of the file is `// ==ecran-plugin==`
exactly, every line after it begins with `//`, the line
`// ==/ecran-plugin==` ends it, and all of it is plain ASCII. How strictly
a server reads it, and why, is in
[docs/spec/file-plugins.md](../../docs/spec/file-plugins.md).

What a file's `rows` answers is a plugin's rows, `schemas/plugin-rows.json`.

## Pairing, and the vectors

A device is paired by a code it shows and the server's owner types.
The two prove to each other that they hold the code with CPace
(draft-irtf-cfrg-cpace, CPACE-X25519-SHA512), the device asking and
the server answering; what each then tells the other is sealed in the
session they share. The server's side is specified in
[docs/spec/pairing.md](../../docs/spec/pairing.md).

An app writes the device's side itself, and holds it to two files:

- `vectors/cpace-x25519-sha512.json`: the draft's own test vectors
  (its string functions, the generator, an exchange, the points that
  must be refused).
- `vectors/pairing.json`: one whole pairing of Ecran's with nothing
  left to chance: the code, both sides' random, every message, both
  proofs, the two keys and what each seals. A device's code that gives
  these values pairs with a server.

**A server with no owner yet pairs its first device by its word.** An
app that can show the server's own pages asks where the first start
stands (`GET /v1/first-start`, the kind `first-start`), is typed the
word the server said as it started, and proves it with the same two
steps at `/v1/first-start` and `/v1/first-start/proof`, which carry the
pairing's own kinds. Two things differ: the channel, and what stands in
the code's place, which is the SHA-256 of the word as it was made (its
32 letters and digits in capitals, with no dash). The three are
answered on the home's network alone. The server's side is specified in
[docs/spec/first-start.md](../../docs/spec/first-start.md).

- `vectors/first-start.json`: one whole first start from an app with
  nothing left to chance, as `pairing.json` is one whole pairing: the
  word, what is held of it, the channel, and every value after.

## A release's list, and its vectors

A release's list is no part of what an app asks a server: it is what the
project's update feed gives, a text signed by a key of the project's,
and a server reads one to tell its owner of a newer version. **An app
that installs a newer version of itself reads one too**, Ecran for a Mac
the first, and holds the signature itself. So that the two read the same
bytes the same way, both are held to one file:

- `vectors/release.json`: a text signed by OpenSSH's own tool, with the
  ways it is held and the ways it is refused; versions in their order,
  and what is no version; lists that are read, with what is read of each,
  and what is no list; what the feed gives, taken apart; and what is made
  of the newest list of each kind that is held. Every text is as it
  stands, byte for byte.

How a list is written and signed, and what a server makes of one, is in
[docs/spec/releases.md](../../docs/spec/releases.md).

## Encrypted, and to whom

A paired device speaks TLS 1.3 to the address it was paired at, on the same
port. The certificate is the server's own making: the device compares its
public key, byte for byte, with the one the handover gave it (`server.key`,
a SubjectPublicKeyInfo), reads nothing else in it, and sends nothing to
whoever shows another. Over plain HTTP its questions are refused with
`not-encrypted`. A server given as `https://` and a name has a certificate
of the operator's, and is held to that instead. What each side does, and
against what, is in
[docs/spec/encryption.md](../../docs/spec/encryption.md).

## The rules

- **Every path begins with the contract's version**: `/v1/…`.
- **Within a version the contract only grows.** An answer may gain a
  member and a failure may be a word that is new. So an app passes
  over a member it does not know, and shows a word it does not know as
  a failure.
- **A server says which versions it speaks** at `/v1/server`. An app
  uses the newest one that it speaks too.
- **A failure is a word**, for the app to show words of its own for:
  `{"error": {"word": "not-found"}}`.
- **Bytes are written in base64, with the alphabet that is safe in an
  address and no padding.**
- **A device's credential goes in a header**
  (`Authorization: Bearer …`), never in an address. **A play is the one
  path with no credential**: its address carries a version's reference,
  which the server sealed for one device and looks up at every request,
  so that a player that can send no header can play it.
- **A play's bytes are no kind**: they are the file's own, in ranges,
  with a type from a fixed set. The documents say what the server sends
  on and takes of them.

## Who reads it

- **`pnpm --filter @ecran/contract test`** checks, with
  [Ajv](https://ajv.js.org), that every schema is one, that every good
  example passes its schema and every bad one fails it, and that the
  documents name only files that are there and use every schema
  between them but a file plugin's head, which no path carries. Ajv is a tool of this
  package's tests alone: it is in no server and no app.
- **The server** (`apps/server/core`) has the Go types of each kind,
  written by hand. Its tests read every good example into them with no
  member passed over, write it out again the same, hold what the
  server really answers, and what it really asks a plugin, to an
  example's shape, hold each document's paths equal to the server's
  routes under `/v1` and to what it asks a plugin, and hold the
  pairing's arithmetic to the vectors.
- **An app's tests** read the same example files into the app's own
  types: the good ones must be read, the bad ones refused.

Nothing is generated from the document. It is OpenAPI so that anybody's
tools read it: a client generator, an API browser, a check for
breaking changes.

## Adding a kind

1. Its schema in `schemas/`, its good and bad examples in `examples/`.
   A bad example shows one fault, and its file's name says which.
2. Its path in `openapi.json` (or `plugin-openapi.json`, for what a
   server asks a plugin), pointing at the schema and at a good example.
3. Its Go type in `apps/server/core/internal/contract`, its route in the
   server's table, and the tests that hold them to the examples.
