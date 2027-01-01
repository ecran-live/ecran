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

| folder | what it is |
|---|---|
| `lib/pairing/` | the device's side of a pairing's proof ([pairing.md](../../../docs/spec/pairing.md)): `PairingAsk` (from a code, the message that is sent; from the server's message and its proof, a session, and none without the proof) and `PairingSession` (the device's proof; what the device says sealed, what the server hands over opened). It knows no address and keeps nothing |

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

## Build and test

Flutter's tools are installed by whoever builds it; the tests find the
contract's files where they are in this repository.

```bash
(cd apps/client/flutter/kit && flutter pub get && flutter test)   # seconds, no device
(cd apps/client/flutter/kit && flutter analyze)
pnpm --filter @ecran/flutter test      # the same, and nothing where Flutter is not installed
```

## Not built yet

Everything a person sees: finding a server, the page with a code, the
library, a play.
