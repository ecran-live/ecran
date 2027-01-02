# Ecran in Flutter

Ecran's app for what is not Apple's: a television with Google TV first,
then Android phones, Windows and Linux, one app for the four. This page
is its design record: what each part does, how it is built, and why.

**So far it is the kit, the pages of a first launch and Android's own
side of them.** The app is built for Android, and in an emulator of a
television it takes a typed address, shows a server's code and is
paired by it. Where its server is not among those it finds, the
television shows a picture for a phone's camera and serves one small
page, so that the address is typed on a phone. **It was run on no television**, and what the emulator
could not show is said under "Android's own side". The kit has what the
first pages do and say: finding a server, the page with a code, a
server with no owner, Home, Series, Films and Anime under a remote.
Over it the app has the pages that join a server; the library's pages
are not made.

## How it is built

Two layers, as the apps for Apple's devices.

**`kit/`, a Dart package: everything that is not a page.** Nothing in
it names Flutter (`test/layers_test.dart` holds that), so it runs
wherever Dart does and its tests need no device.

| folder | what it is | may import |
|---|---|---|
| `lib/domain/` | the app's own words: a title, a row of the server's own, a shelf and a title's page (`titles.dart`); where a server answers and where a pairing's code is typed by that address (`address.dart`: `ServerAddress`, `CodePlace`); a pairing's code (`code.dart`); what a server says of itself and of a device (`server.dart`) | nothing |
| `lib/pairing/` | the device's side of a pairing's proof ([pairing.md](../../../docs/spec/pairing.md)): `PairingAsk` (from a code, the message that is sent; from the server's message and its proof, a session, and none without the proof) and `PairingSession` (the device's proof; what the device says sealed, what the server hands over opened). It knows no address and keeps nothing | `crypto` |
| `lib/server/` | the ways to an Ecran server over the contract (`ways.dart`: `EcranWays`, and `PairedWays` for a device that is paired), the one file that knows the contract's shapes (`wire.dart`), one request whose status is part of the answer, plain or held to a key (`exchange.dart`), and the two ports the pages are handed over them: joining a server (`joining.dart`) and what a paired device asks to show its library (`library.dart`) | `domain`, `pairing` |
| `lib/phrasebook/` | everything the app says, in one language: a page per screen (`pages/`), a file per page and language (`english/`, `romanian/`) | `domain` |
| `lib/models/` | what each page does: finding a server, the page with a code, a server with no owner, which server the app is joined to, a page to browse, the library under a remote | `domain`, `phrasebook`, `picture` |
| `lib/picture/` | the picture a phone's camera reads, worked out of a text (`picture.dart`: `PhonePicture`) | nothing |
| `lib/storage/` | what is kept on the device: the pictures of the server's catalogue, a week in the app's caches (`pictures.dart`) | `domain`, `crypto` |

- **A page's model sees no adapter**: what it asks for is an interface
  of `lib/domain/ports.dart` (`ServerFinding`, `ServerJoining`,
  `ServerLinkStore`, `Library`, `PhoneDoor`, `EventLog`), and the app's root hands
  it one. A test holds each folder to what it may import.
- **A model says when what it shows has changed** (`Model`, the kit's
  own, since it names no Flutter), and is told when its page is gone
  (`leave`): what is still on its way then changes nothing. What waits
  on a clock (a pairing's three seconds, a server with no owner asked
  every five, the two seconds a network is looked through) is handed
  in, so that no test waits.

- A server's JSON never leaves `wire.dart`: it is copied member by
  member into the app's own words, each member held to the bounds its
  schema gives, and an answer that is off anywhere is refused whole.
  **Its tests read the contract's own example files**
  (`packages/contract/examples`): every good one is read, every bad one
  refused. A member the contract does not name is passed over.
- What fails says which member or which way, and never holds a byte of
  an answer, an address's path or a credential. What the app holds of a
  server prints as its host alone.
- **Every way an ask of the library fails is one the pages have a
  sentence for** (`domain/failure.dart`, made by `server/library.dart`):
  a kind, and with it only a status, the seconds that were waited or
  the name of a host whose certificate is not in order.

**The app over it is views and wiring** (`lib/`, the package `ecran`),
drawn with Flutter's plain widgets: none of Material's, and no package
of others'.

| folder | what it is |
|---|---|
| `lib/app/` | which page shows, by where the session stands (`app.dart`); what the pages are handed, made of ports (`root.dart`); **the one file that names an adapter** (`on_android.dart`), which the entry point alone asks for; how a page listens to its model (`listening.dart`); what the remote's Back does (`back.dart`) |
| `lib/design/` | the colours and sizes, said once (`look.dart`); what a remote presses, and a page of words (`pressable.dart`); the picture for a phone's camera, drawn (`picture.dart`) |
| `lib/setup/` | the pages that join a server, and which of them shows (`join_flow.dart`) |
| `lib/system/` | what is the device's own, each behind one interface of the kit's: Android's finder, the place a server is kept in, the television's name; and the page the television serves for a phone, over Dart's own sockets (`door.dart`) |

- **A page is handed its model and the words, and decides nothing**: it
  sees no adapter, no server's way, no file and no socket, which a test
  holds (`test/layers_test.dart`). A page names no other page.
- **Everything that can be pressed takes the focus and shows that it
  has it** (`Pressable`): the ink as its ground, whichever way the
  focus came. The centre presses it; nothing is reached by a key alone.
- **Back is put to the page that shows** (`OnBack`), and where no page
  has a use for it the app is left, as a television's rules ask.
- **What the system says is read and held before a model sees it**
  (`readFound`, `readLink`, `deviceName`): a name and an address of the
  network's are what anybody there may say.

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

## The words

The phrasebook is written in Dart in the shape of the one the apps for
Apple's devices have (`packages/apple-kit/Sources/Phrasebook`), and its
sentences are copied from there by hand, a page at a time as a page
needs them. **Nothing holds the two equal**: a sentence that changes in
one is changed in the other by hand.

- **A language that lacks a sentence does not compile**: a page is a
  class that lists what its screen says, and each language extends it.
  A sentence with a name or a number in it is a function.
- **The pages are told the device** (`Device`): a television under a
  remote is "this TV", and what goes back is the remote's "Back".
- A test holds that every page's list of its fixed sentences leaves
  none out (it reads the page's own source), that none is empty, and
  that nothing in the Romanian book was left in English but the words
  the two share, which are named.
- **A row is worded by what the server says it is** (`ShelfHeading`,
  from `BrowseLayout.heading`): films or series, how they are ranked, a
  genre, whether it is anime; never by the server's own word for it. A
  genre is the server's word (`Genre`), worded in each language.
- The app speaks the device's own language where it has it, and English
  where it has not (`AppLanguage.of`).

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
- **The page that finds a server** (`FindServerModel`) lists those of
  the home's network as the finder says them, and takes an address
  typed. What was typed and is no address, or is outside the home
  without `https://`, is said and sent to nobody. A server that refuses
  the name it was asked by is said as that, and not as nothing
  answering. While one is asked, a second press is nothing.
- **The code is proved, never sent** (`ways.dart`, `ask` and `prove`):
  the device's message with the session's id, again every few seconds
  while the code stands; then its proof and what it says of itself,
  sealed; and what the server hands over, opened: its key and the
  device's credential.
- **A code that was mistyped is followed by one new code, not by one
  for each ask** (`joining.dart`): what the owner typed stands at the
  server for a minute and would spend each new code in turn. So the new
  code is shown at once and asked with only when the server tells the
  spent ask something else. A proof the server does not take, or a
  handover that cannot be read, spends the code too. No line of the log
  has a code or a credential.
- **The page with a code** (`PairModel`) says under it that it waits,
  that the server is not answering (the code stands), or that the code
  is a new one; where the code is typed is `CodePlace`'s to say.
- **A server with no owner** (`NoOwnerModel`): a television shows no
  page to make it somebody's at, so it says one sentence in the code's
  place and asks the server where it stands every five seconds; its
  code shows once it has an owner. No word is typed there, and none is
  proved from there.
- **Which server the app is joined to** (`SessionModel`) is kept by a
  port (`ServerLinkStore`). **A server that took the device back has
  what opened it forgotten at once**, and the page says which server it
  was, with "Pair again". **Another server at its address forgets
  nothing**: it may be the network somebody is on, and pass; the server
  is asked again when somebody asks.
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

## The pages of a first launch

- **The first page lists the home's servers, picked with the remote**
  (`FindServerPage`), and its last entry is a server that is not among
  them ("Another server"). The first
  server that is found takes the focus while the network is still
  looked through; one found later leaves the focus where it is. A found
  server is an address in numbers of the home's network: a name the
  network says is not looked up. What is asked, or why a server was not
  taken, is said in a place of its own under the list, which does not
  move.
- **"Another server" is told its address by a phone, or by the
  remote**: the section below. Where the television cannot serve its
  page, the entry opens the remote's field at once.
- **While an address is typed the field stands alone, at the screen's
  top**: a television's keyboard comes over the lower half of the
  screen, and the system says nothing of where it is, so a field in the
  page's middle is under it. What is said of the address (that it is
  asked, or why it was not taken) is under the field, above the
  keyboard. **The field keeps its focus, and the keyboard stays, once an
  address was sent**: one that is not taken is mended where it stands.
  The system's own keyboard comes with the field's focus, and again at
  a press of the centre where Back sent it away. **Back sends the
  keyboard away, as Android has it; Back again closes the field**: the
  picture is there again where the television serves its page, and
  else the list, with its last entry under the focus.
- **The page with a code draws what `CodePlace` says** (`PairPage`): at
  a name with a certificate the address, then the code; at an address
  of the home's the code and the two ways to the server's pages. Its
  one button, and Back, choose another server. **Everything it says
  fits a television's screen in both languages**, which its tests hold
  at the longest name and address.
- **A server with no owner is one sentence** (`NoOwnerPage`), and its
  code's page comes by itself once it has one. **A server that took the
  television back, or at whose address another answers, is one page
  with one button** (`PartedPage`); "Pair again" shows that server's
  code at once.
- **Until what was kept of a server is read, nothing is drawn**: a
  television that is paired shows no page of a first launch, not for a
  moment.
- **What is kept of a server is sealed by a key that stays in the
  system's keystore**, and read back strictly: anything off gives
  nothing, never half of a server. The television is called by its
  maker's name for the model, never by the name its owner gave it.

## Another server: an address from a phone

A server that the television does not find (a network that carries no
announcement, a server at a name) is told to it by its address. A
remote picks an address letter by letter; a phone types or pastes one.
So the television shows a picture, a phone's camera opens the page the
picture names, and that page is the television's own.

- **The television serves one page, for as long as the page that shows
  its address is on the screen** (`FindServerModel.another`, `shut`,
  `leave`): from the press on "Another server" until Back, "Type it
  with the remote", a server that was connected to, or the app leaving
  the screen. Nothing listens while the list shows, so a television
  that finds its server never listens at all.
- **Its address is the television's own on the home's network, a port
  the system gives, and a word of eight letters and digits made anew
  at every opening** (`lib/system/door.dart`). It is in the picture and
  in words beside it. Anything but that address is answered as nothing,
  with no page: whoever has not seen the screen, or listened to the
  network while a phone opened the page, cannot send the television
  anything.
- **It listens on the one address that is in the picture**: one in
  numbers of the older kind, of a home's network by the kit's own rule
  (`pickOwn`), a wired network's before a wireless one's. A television
  with no such address, or one that may not listen, has no door, and
  its last entry is the remote's way alone.
- **The page is one field and one button** (`doorHtml`): no script,
  nothing fetched, its style in its own text, every word drawn as
  text, in the television's language, and a browser is told to keep
  none of it. It takes two methods at its one address and two
  kibibytes of what is sent, within seconds; a phone that sends more,
  or does not finish, is cut off. It decides nothing: what was typed is
  handed on as it was typed, and the phone is shown what came back.
- **What a phone sent is held by the rule a typed address is held by**
  (`ServerAddress`): what is no address, or is outside the home
  without `https://`, is said on the phone, over the field, and the
  television shows nothing of it. What follows the host and the port
  is let go.
- **The television shows the address whole and asks once**
  ("Connect", which has the focus, and "Not this one"). **Nothing is
  sent to an address before "Connect"**: anybody on the home's network
  who learned the door's address could send one, so the person at the
  screen is the one who chooses. **While one is asked about, or is
  being asked, a second one takes no place**: the phone that sent it is
  told so, and the address under the question is the one that is then
  asked.
- **"Connect" is an address typed**: the server is asked what it is
  and whether it has an owner, and its code's page shows. One that
  does not answer is said under the picture, and a phone may send
  another.
- **What crosses the home's network in the clear**: the television's
  address and the door's word, as a phone opens the page, and once
  what was typed there, which is meant to be the server's address. No
  code and no password exists yet. Nobody outside the home is asked,
  and the picture is worked out on the television.
- **No line of the log has what a phone sent.**

**The picture** (`kit/lib/picture`) is a QR code worked out by the kit:
the text as bytes, the standard's level M of correction, the six
smallest sizes, which hold 106 characters. **It is held to pictures
that another encoder made**: macOS's own, once, of made-up names
(`kit/test/picture/known`, written by `tool/known_pictures.swift`),
module for module, with the pattern laid over it chosen as that
encoder chooses it. That encoder writes a run of digits in the
standard's shorter way for them, which this one has not, so the known
pictures are of names; the picture of an address in numbers was read
back once by macOS's own reader. Nothing secret is in a picture, and a
wrong one is seen at once: a phone then opens nothing.

## Android's own side

`android/` is what Flutter's own template writes for an Android app,
and in it what is the app's: the manifest, three files of Kotlin, and
the pictures. **No library of others' is built into it**, and a test in
Dart holds that, with everything below that a text can hold
(`test/system/android_test.dart`).

- **The app asks Android for the network and for nothing else**: one
  permission, and no question about what else is installed. It installs
  from Android 10, and targets the Android whose apps reach the home's
  network without a grant (`app/build.gradle.kts`, each as a number).
- **Nothing the app keeps is copied off the device**: the manifest says
  no backup, and for a move to another device names every place the app
  writes in as left out (`res/xml/nothing_leaves.xml`).
- **A television's home screen lists the app by its banner**; a touch
  screen is not needed, and neither is a television.
- **The three doors answer what they are asked and decide nothing**
  (`MainActivity.kt`): their names are said once in Kotlin
  (`Channels.kt`) and once in Dart, held equal by a test.
- **The finder** (`Finding.kt`) looks through the network for
  `_ecran._tcp` while a page listens, and no longer. A server is said
  by its name as soon as it is found, and with its address once the
  finder was asked for it: one ask at a time, on every Android, since
  an older one refuses a second while one stands, and one way for all
  is one way that is run. An address is said in numbers, one of the
  older kind before one of the newer; no name is handed on.
- **What is kept of a server** (`Keeping.kt`) is one file in the folder
  no backup reads, sealed with AES-GCM by a key that is made in
  Android's keystore and never leaves it. The newer file takes the
  older one's place in one step. What cannot be opened is nothing;
  forgetting takes the file and the key. The keystore is asked off the
  thread that draws.
- **The pictures are drawings in Android's own words for one, written
  by `tool/make_icons.dart` from `packages/brand`**, never by hand: the
  banner (the tile and the word on the brand's dark ground, the word as
  its outlines) and the icon's two layers. Nothing is rendered and no
  package draws, so a file is the same text on every machine, and a
  test holds the kept files equal to what the tool writes.
- **The window is the pages' own ground from the process's first
  moment** (`res/values/styles.xml`), so that nothing flashes before
  the first page.

**What was run, and on what.** In an emulator of a television with
Google TV, on Android 14, against the repository's stage: the first
page; the system's keyboard over a typed address; an address at which
nothing answers; the page with a code, and the television paired once
the stage's owner typed it; what is kept of the server, which is there
as bytes that read as nothing, and is read back after the app was
stopped; a server with no owner; Back from each of them, and out of the
app.

**The phone's way, in the same emulator.** "Another server" shows the
picture and the address in words; macOS's own reader reads the picture
off a picture of the screen, and it is the door's address. Asked from
the machine the emulator runs on, at the television's address on its
network: the page, drawn by a browser at a phone's width; anything but
the door's address, answered as nothing; what is no address, and what
is outside the home without `https://`, said over the field while the
television showed nothing of either; the stage's address, taken, and
the television's question with "Connect" under the focus; a second
address meanwhile, refused; "Connect", and the code's page. Nothing
listened once the first page was gone, once "Type it with the remote"
was pressed, and once the app had left the screen; each opening had an
address of its own. **Seen by nothing**:

- **a phone at a television's page**: what asked the door was the
  machine the emulator runs on. No phone's camera read the picture off
  a television, and neither a television's own firewall nor a network
  that keeps its devices apart was met. Where the page does not open,
  the remote's way is one press away on the same screen;
- **a television with a wired and a wireless network, or with none**:
  which address is told is held by a test, and was run on neither;

- **the finder finding a server**: an emulator's network carries none
  of the home's multicast, so the finder was seen to start, and to find
  nothing;
- **the home screen with the banner**: the emulator's home screen lists
  no app before somebody signs in to Google. Android's own build takes
  the drawing as a banner; whether a television's home screen draws a
  banner that is a vector is not known, and Google's pages on a
  television's banner say nothing of it;
- **the page of a server that took the television back**: a television
  that is paired asks its server nothing until the library's pages are
  made;
- **anything on a television**, and anything on an Android older
  than 14.

## The library

Home, Series, Films and Anime are each a page to browse (`BrowseModel`):
rows of titles under a large preview of the one under the focus.

- **Which rows a page has is the server's to say**
  ([catalogue.md](../../../docs/spec/catalogue.md), "The shelves"): the
  page asks once, lists none of the catalogue's before it was answered,
  and words each by what the server says it is. **One the app has no
  words for is left out.** A shelf's titles are asked for when it first
  comes into view, and once; one that fails or comes back empty is left
  out, and the page says that something is wrong only when it has
  nothing at all to show.
- **The app lists no row of its own, and asks nobody else.** On a
  server with no catalogue the Series, Films and Anime pages say one
  sentence (`FailurePhrases.noCatalogueYet`), and are asked again when
  they next show: its owner may have given it a key since.
- **Home has the server's own rows**, asked for at every return to it:
  its collection first, under the app's words for it ("My collection"),
  then those its plugins bring, by the names they give them. The row
  under the focus is not changed by a newer answer; a server that
  cannot be asked takes nothing away, and neither does a plugin that
  did not answer. A title the server says it has nothing of yet is
  dimmed.
- **A title of the server's rows is asked of the server when its card
  comes onto the screen** (`describe`), and for no other card: a row
  names titles and little more. One the server does not know keeps what
  its row said.
- **A picture is asked of the server with the device's credential, over
  the connection held to its key** (`ServerPictures`), and is never an
  address a system's picture view is handed. It is kept a week in the
  app's caches, a file a picture under a name that says nothing of its
  title; a server that cannot be asked now leaves the older copy.
- **The sections are a side bar, always there** (`LibraryModel`,
  `AppSection`): left from a row's first poster opens it, with the
  focus on the page's own entry; a press on that entry goes back to the
  page's top, on another opens that section, and a page left this way
  is left at its top. **What is not made yet stands in its place,
  dimmed, and takes no press.**
- **Back goes to a page's top, then Home, then out of the app**
  (`LibraryModel.back`), after it closed the side bar where that was
  open; nothing depends on another button.

## Build and test

Flutter's tools are installed by whoever builds it; the tests find the
contract's files where they are in this repository.

```bash
(cd apps/client/flutter/kit && flutter pub get && flutter test)   # seconds, no device
(cd apps/client/flutter/kit && flutter analyze)
(cd apps/client/flutter && flutter pub get && flutter test)       # the pages under a remote: seconds, no device
(cd apps/client/flutter && flutter analyze)
(cd apps/client/flutter && dart tool/make_icons.dart)            # the banner and the icon, written anew from packages/brand
(cd apps/client/flutter && swift tool/known_pictures.swift)      # on a Mac: the pictures the encoder is held to, made anew
(cd apps/client/flutter && flutter build apk --debug)             # the app for Android: minutes; it needs Android's SDK and a Java
pnpm --filter @ecran/flutter test      # both, and nothing where Flutter is not installed
apps/client/flutter/tool/kit-against-a-stage.sh   # the kit's ways against a real server: seconds, no device; it needs Go
```

**Three layers of tests.** The kit's own (`flutter test` in `kit/`):
the pairing against the vectors, the reader against every example, the
ways against an exchange of the test's own, the held exchange against a
server of the test's own on the loopback, whose certificate OpenSSL
makes for the run (those are not run where OpenSSL is not), a pairing
from its first code to the device paired against the server's side in
the tests' own code, both languages, and each page's model against the
ports in the tests' own code. **The kit's ways against a real server**
(`test/stage`, by `tool/kit-against-a-stage.sh`, which starts the
repository's stage three times: with a catalogue, with no key for one,
and left at its first start): a device paired by a code, the server's
rows, its shelves, a title and a picture over a connection held to the
server's key, and who is refused; and the pages' models from an address
typed to the home page, the code typed by the stage as the server's
owner. `flutter test` by itself starts no server, and does not run
them. **A mistyped code was run against no real server**: what the
owner typed stands there for a minute, so that is held against the
tests' own server's side alone. **The pages under a remote**
(`flutter test` in the app's folder): each page drawn in memory at a
television's size, a remote's arrows, centre and Back pressed, and read
where the focus went and what the page says; the app whole over the
kit's own fakes, from a first launch to a television that is paired;
and what crosses from the system, read and held. What does not fit the
screen fails the test that drew it. **The phone's door is asked over
this machine's own sockets** (`test/system/door_test.dart`), as a
phone's browser asks it and as somebody who is no phone might.

## Not built yet

The library's pages: a television that is paired shows the app's ground
and nothing on it, and asks its server nothing. The
picture a phone's camera reads on the page with a code; a play; and
everything a press on a poster does.
