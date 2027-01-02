# Ecran in Flutter

Ecran's app for what is not Apple's: a television with Google TV first,
then Android phones, Windows and Linux, one app for the four. This page
is its design record: what each part does, how it is built, and why.

**So far it finds a server, is paired with it and shows its library.**
The app is built for Android, and in an emulator of a television it
takes a typed address, shows a server's code and is paired by it. Where
its server is not among those it finds, the television shows a picture
for a phone's camera and serves one small page, so that the address is
typed on a phone. Paired, it shows Home, Series, Films and Anime: the
server's own rows and its catalogue's, the title under the focus shown
large, the sections in a side bar at the screen's left. **Nothing plays
yet, and a press on a poster opens nothing. It was run on no
television**, and what the emulator could not show is said under
"Android's own side".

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
  `ServerLinkStore`, `Library`, `TitlePictures`, `PhoneDoor`, `EventLog`), and the app's root hands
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
| `lib/design/` | the colours and sizes, said once (`look.dart`); what a remote presses, and a page of words (`pressable.dart`); the picture for a phone's camera, drawn (`picture.dart`); a title's picture, drawn from its bytes (`title_picture.dart`); the side bar's icons, drawn here (`icons.dart`) |
| `lib/setup/` | the pages that join a server, and which of them shows (`join_flow.dart`) |
| `lib/library/` | the library of the server the app is joined to: where the remote's keys are put to the models (`library_page.dart`), the side bar (`side_bar.dart`), a page to browse (`browse_page.dart`) |
| `lib/system/` | what is the device's own, each behind one interface of the kit's: Android's finder, the place a server is kept in, the television's name; and the page the television serves for a phone, over Dart's own sockets (`door.dart`) |

- **A page is handed its model and the words, and decides nothing**: it
  sees no adapter, no server's way, no file and no socket, which a test
  holds (`test/layers_test.dart`). A page names no other page.
- **Everything that can be pressed takes the focus and shows that it
  has it** (`Pressable`): the ink as its ground, whichever way the
  focus came. The centre presses it; nothing is reached by a key alone.
  In the library the focus is the models' to say, and is drawn the same
  way: "The library", below.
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
address of its own.

**The library, in the same emulator**, against the stage with its
stand-in catalogue, and then against one with no catalogue. Home with
the server's two rows and the catalogue's two, the first card under the
focus and shown large with what the server says of it; the posters and
the wide picture, which are the server's own bytes; right along a row
and down a page, the row under the focus first under the preview; left
to the side bar, its names beside its icons; Series and Anime opened
from it, each with the rows the server names; Back, which opened the
side bar, then Home, then left the app for the television's own home
screen; the app started again, which shows Home at once. With another
stage in the first one's place, the first thing the library asked
brought the page of another server at the address, and "Pair again" its
code. On the server with no catalogue, Home has the server's own rows
with each title's name on a plain ground, and Series says its one
sentence over "Try again". The keys were the emulator's own, sent from
the machine it runs on. **Seen by nothing**:

- **a server that took the television back**: the stage has no word that
  takes a device back, so that page was brought by the
  tests alone;
- **a real catalogue's pictures**: the stand-in's are plain colours. A
  photograph under the preview's words, a poster with its title in it,
  and how long a television takes to read one, were seen by nothing;
- **a row long enough to run off the screen at speed, and a held
  arrow**: the stage's longest row is eight titles, and the keys were
  sent one press at a time;
- **a screen reader**;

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
- **Home has the server's own rows**, asked for at every return to it
  and when somebody comes back to the app: its collection first, under
  the app's words for it ("My collection"), then those its plugins
  bring, by the names they give them. The row under the focus is not
  changed by a newer answer; a server that cannot be asked takes
  nothing away, and neither does a plugin that did not answer. A title
  the server says it has nothing of yet is dimmed, and the preview says
  so.
- **A title of the server's rows is asked of the server when its card
  comes onto the screen** (`describe`), and for no other card: a row
  names titles and little more. One the server does not know keeps what
  its row said.
- **The sections are a side bar, always there** (`LibraryModel`,
  `AppSection`; `side_bar.dart`): closed it is their icons, the page's
  own in the brand's violet; left from a row's first poster, or Back,
  opens it to their names, with the focus on the page's own entry. Up
  and down go over what is not made; a press on the page's own entry
  goes back to the page's top, on another opens that section, and a
  page left this way is left at its top; right closes it, and the focus
  is back on the card it came from. **What is not made yet stands in
  its place, dimmed, and takes no focus.** A name that is too long for
  the bar is cut, never wrapped. The icons are drawn here
  (`icons.dart`), a few lines each, and are no set of somebody else's.
- **Back opens the side bar, then goes Home, then out of the app**
  (`LibraryModel.back`), as Google's guidance for a television's app
  with its menu at the left has it: from a poster the side bar opens on
  the page's own entry; from the side bar of another page Home opens,
  the side bar still open; from Home's, the app is left. **Back never
  closes the side bar**, so nothing opens and closes in turn, and no
  screen asks whether to leave.

**How the pages are drawn.**

- **The remote's keys come to one place, and are put to the models**
  (`library_page.dart`): which card and which entry of the side bar has
  the focus is what `BrowseModel` and `LibraryModel` say (`focused`,
  `move`, `entry`, `moveEntry`), and a page draws it: a line in the ink
  around the card, the ink as an entry's ground. Nothing on a page
  takes a key by itself. **One thing has the focus**: while the side
  bar is open no card is drawn with it. A held arrow goes on along a
  row and up a page, and opens no side bar at a row's end; a held
  centre is one press.
- **The row under the focus stands first under the preview, and a row
  is drawn from the card that had the focus there last**
  (`BrowseModel.leads`): coming back to a row finds it where it was
  left. Up and down go to the row beside the one under the focus; one
  whose titles have not come yet takes no focus.
- **Only what is on the screen is built, asked for and asked about**
  (`BrowseModel.see`, told the three rows and nine posters a screen
  holds): a row of any length costs a screen of it, and a shelf further
  down is asked for when the focus comes near it.
- **A page with nothing to show says why, and has one button**, "Try
  again", which has the focus; left and Back still open the side bar.
- **A picture is asked of the server with the device's credential, over
  the connection held to its key** (`ServerPictures`, behind the port
  `TitlePictures`), and is never an address a system's picture view is
  handed: it is drawn from its bytes (`TitlePicture`), read no larger
  than the screen shows it. A poster is asked for where the server says
  the title has one; until it comes, and where there is none, the card
  is the title's name on a plain ground. The preview has the title's
  wide picture at its right, coming out of the ground. **Another
  title's picture never stands in a title's place**: it is gone the
  moment the focus moves, and one that comes late is drawn nowhere.
- **The pictures are kept a week in the app's own folder of caches**, a
  file a picture under a name that says nothing of its title: on
  Android that is what Dart calls the system's folder for what is not
  kept, which the system may empty and does when the app is put in
  anew. A server that cannot be asked now leaves the older copy. **A
  pairing throws away what was kept of another server's.**
- **The library is made with what is kept of a server and ended with
  it** (`Root.joined`): its pages are left, no picture is asked of it
  and its connections are closed when the app is no longer joined to
  it. **A server that took the television back, or at whose address
  another answers, is told to the session by whichever ask met it**, so
  its page shows as soon as the library asks anything, which it does as
  it opens.
- **A screen reader is told what has the focus** by what each card and
  entry says of itself; nobody ran one.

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
them. **The CI runs the three layers on Linux** (the job `flutter` of
`.github/workflows/ci.yml`), with Flutter at the version that job
names, held to its hash, and with OpenSSL: the analysis, the kit's
tests, the pages under a remote, and the kit's ways against the stage.
It installs nothing of Android, and builds nothing for a device.
**A mistyped code was run against no real server**: what the
owner typed stands there for a minute, so that is held against the
tests' own server's side alone. **The pages under a remote**
(`flutter test` in the app's folder): each page drawn in memory at a
television's size, a remote's arrows, centre and Back pressed, and read
where the focus went and what the page says; the app whole over the
kit's own fakes, from a first launch to a television that is paired;
and what crosses from the system, read and held; and the library over
a library of the tests' own: where the focus is drawn after each arrow,
where a row and a page stand, what Back does, what is asked of the
server and when, and which bytes a picture is drawn from. What does not
fit the screen fails the test that drew it. **The phone's door is asked over
this machine's own sockets** (`test/system/door_test.dart`), as a
phone's browser asks it and as somebody who is no phone might.

## Not built yet

Everything a press on a poster does: a title's page, its versions, a
play. "Continue watching". The search, the settings and "Who is
watching", which stand dimmed in the side bar. A title's name as its
own artwork in the preview. The picture a phone's camera reads on the
page with a code.
