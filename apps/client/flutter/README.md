# Ecran in Flutter

Ecran's app for what is not Apple's: a television with Google TV first,
then Android phones, Windows and Linux, one app for the four. This page
is its design record: what each part does, how it is built, and why.

**So far it is the kit alone**, and no app is built from this folder
yet: nothing here shows a page.

## How it is built

Two layers, as the apps for Apple's devices.

**`kit/`, a Dart package: everything that is not a page.** Nothing in
it names Flutter (`test/layers_test.dart` holds that), so it runs
wherever Dart does and its tests need no device.

| folder | what it is | may import |
|---|---|---|
| `lib/domain/` | the app's own words: a title, a row of the server's own, a shelf and a title's page (`titles.dart`); where a server answers and where a pairing's code is typed by that address (`address.dart`: `ServerAddress`, `CodePlace`); a pairing's code (`code.dart`); what a server says of itself and of a device (`server.dart`) | nothing |
| `lib/pairing/` | the device's side of a pairing's proof ([pairing.md](../../../docs/spec/pairing.md)): `PairingAsk` (from a code, the message that is sent; from the server's message and its proof, a session, and none without the proof) and `PairingSession` (the device's proof; what the device says sealed, what the server hands over opened). It knows no address and keeps nothing | `crypto` |
| `lib/server/` | the ways to an Ecran server over the contract (`ways.dart`: `EcranWays`, and `PairedWays` for a device that is paired), the one file that knows the contract's shapes (`wire.dart`), and one request whose status is part of the answer, plain or held to a key (`exchange.dart`) | `domain`, `pairing` |

- A server's JSON never leaves `wire.dart`: it is copied member by
  member into the app's own words, each member held to the bounds its
  schema gives, and an answer that is off anywhere is refused whole.
  **Its tests read the contract's own example files**
  (`packages/contract/examples`): every good one is read, every bad one
  refused. A member the contract does not name is passed over.
- What fails says which member or which way, and never holds a byte of
  an answer, an address's path or a credential. What the app holds of a
  server prints as its host alone.

**The app over it** is views and wiring, and is not made yet.

## The pairing's arithmetic

Nobody offers CPace in Dart to build on, so it is written here: the
draft's strings (`strings.dart`), the curve (`field.dart`,
`curve.dart`), ChaCha20-Poly1305 and HKDF (`seal.dart`). SHA-512 and
HMAC are the Dart team's own package, `crypto`, the one package of
others' the kit names.

- **It is held to the contract's vectors**
  (`packages/contract/vectors`), the same files the server's arithmetic
  and the Swift kit's are held to: a code that gives their values pairs
  with a server.
- **It takes the same steps whatever it is given.** What the map onto
  the curve is given is made from the code on the screen. A number of
  the field is sixteen limbs in sixteen 64-bit integers, never a number
  that grows; a choice between two numbers is a swap that is always
  made, by a mask; the only branches are on a loop's own counter. The
  tag of what is sealed is worked out the same way, and two tags are
  compared to their end.
- **Dart promises nothing about time**, and the docs do not either:
  the steps are the same, and whether a machine takes the same time
  for them is its compiler's, which is told of no secret. What stands
  behind it is one guess at a code that lives a minute.
- **Beside the vectors**, a test works every sum out again over Dart's
  own big numbers, at the field's edges and at random, and holds that
  whatever the map is given, it gives a point of the curve.
- **The integers are 64 bits wide and wrap**, as Dart's are on every
  system but a browser. The app is built for no browser, and the
  vectors' test fails in one.

## The server the app is joined to

- **Plain HTTP is for the home's addresses alone** (`ServerAddress`):
  the private ones, this machine, a name without a dot, a name of
  `.local`. Nothing of Android refuses the others to Dart's own
  sockets, so the rule is the kit's: any other address has to begin
  with `https://`, and nothing is sent to it before that.
- A server is asked what it is (`GET /v1/server`) before it is taken,
  and a server that was chosen is asked whether it has an owner
  (`GET /v1/first-start`), at home; no server is asked before it is
  chosen.
- **The code is proved, never sent** (`ways.dart`, `ask` and `prove`):
  the device's message with the session's id, again every few seconds
  while the code stands; then its proof and what it says of itself,
  sealed; and what the server hands over, opened: its key and the
  device's credential.
- **Every connection of a paired device is held to the server's key**
  (`SocketExchange.heldTo`; [encryption.md](../../../docs/spec/encryption.md)).
  At an address of the home's it asks over TLS 1.3, on the port it was
  paired at, with no authority trusted at all: Dart then asks the kit
  about every certificate, at every connection, before a byte of a
  request is written, and the kit compares the key the certificate
  carries (read out of it by a small reader of DER's pieces) with the
  pairing's, to its end. Such an exchange asks nothing in the clear,
  and no redirect is followed. At a name with a certificate the
  system's own authorities judge it.
- **The credential is in one header**, in no address and no line.
  `not-paired` with its 401, and nothing else, says that the device
  was taken back; a server with no catalogue is `NoCatalogue`, which a
  page words in one sentence.
- **Where a code is typed is the kit's to say** (`CodePlace`, as the
  Swift kit's): at a name with a certificate the address; at an
  address of the home's the two ways to the server's pages, and
  nothing that leads a browser to that address.

## Build and test

Flutter's tools are installed by whoever builds it; the tests find the
contract's files where they are in this repository.

```bash
(cd apps/client/flutter/kit && flutter pub get && flutter test)   # seconds, no device
(cd apps/client/flutter/kit && flutter analyze)
pnpm --filter @ecran/flutter test      # the same, and nothing where Flutter is not installed
apps/client/flutter/tool/kit-against-a-stage.sh   # the kit's ways against a real server: seconds, no device; it needs Go
```

**Three layers of tests.** The kit's own (`flutter test` in `kit/`):
the pairing against the vectors, the reader against every example, the
ways against an exchange of the test's own, the held exchange against a
server of the test's own on the loopback, whose certificate OpenSSL
makes for the run (those are not run where OpenSSL is not). **The
kit's ways against a real server** (`test/stage`, by
`tool/kit-against-a-stage.sh`, which starts the repository's stage three
times: with a catalogue, with no key for one, and left at its first
start): a device paired by a code, the server's rows, its shelves, a
title and a picture over a connection held to the server's key, and who
is refused. `flutter test` by itself starts no server, and does not run
them. The third, a page under a remote, comes with the pages.

## Not built yet

Everything a person sees: finding a server, the page with a code, the
library, a play.
