# The Apple TV app

Ecran's Apple TV app: the client of an Ecran server.
It opens on things to watch: a home page with what was being watched
and rows from the catalogue; a title's page with one button that plays
it; a player that says in plain words what it waits for. Nobody picks a
release to watch something.

**It speaks to an Ecran server over the contract**
([packages/contract](../../../packages/contract/README.md)): it finds one
on the home's network or takes a typed address, is paired with it by a
code ("The server the app is joined to"), asks it what there is to play
of a title, and plays it. What the contract has and the app does not ask
for yet is under "Not built yet". What it has nothing for (the services'
charts, what is released, the titles like another, trailers) is not on
the screens: the home page shows the catalogue's rows in the charts'
place (what is trending this week, as the server names them). What this
record says of those is what the screens do where the ways to a server
know them (`ServerWays`).
Titles, artwork, episodes, the rows to browse and the search are asked
of the server, and of nobody else ("The catalogue, through the
server"); where it keeps no catalogue, a page says so in one sentence.

## What it is like

| screen | what it does |
|---|---|
| **Home** | The app's first screen, for whoever watched last. "Continue watching" first (one press resumes; a finished episode puts the next one there; with more than one profile it says whose it is, with their picture), then **"My collection"**, the films and series in the server's own folders, where it has any, then **the streaming services as one row of tiles** (Netflix, HBO Max, Disney+, Prime Video, Apple TV+, Paramount+, SkyShowtime: a press opens the service's own page, its trending series and its trending films; after them the tile "Watched" once something was finished, and the tile **"History"** where the server keeps the plays of its people), then **"My List"**, then the rows the server's plugins bring, then up to three rows **"Because you watched …"**, the titles like what was finished last (the catalogue's "Popular series" and "Popular films" where nothing was finished yet). Holding a poster offers to put it on the list, or to take it off, and a poster that is on it has a tick. The page opens previewing what was being watched; after that the title under the focus is previewed across the top. **Once the focus has rested on a title for a moment, its trailer plays in that large picture, without sound**, and the artwork is back when it ends or the focus moves on (Series and Films too). The tabs stay while the focus is in the first row and leave further down; Menu goes back to the first row. **Where the tabs are gone, the same sections stand down the left edge as a column of symbols** (Series and Films too): left from a row's first poster reaches it, it opens to their names, a press opens that section, or goes back to the top of the page on the page's own; right or Menu goes back to the poster. |
| **Series**, **Films** | The same page for one kind: the list's titles of that kind first, then a row per streaming service with that kind alone, then what the catalogue ranks itself: popular, new this year, top rated, and a row per genre. |
| **Anime** | The same page for anime, series and films: popular and top rated of each, then a row per genre of anime series (action, adventure, fantasy, comedy, drama, sci-fi, mystery). Anime is what the catalogue files as animation made in Japan. No row of the list there. |
| **Search** | Type a name, get series and films while the letters are typed, with nothing pressed to send them, and names to pick: before anything is typed the viewer's own (the list, then what was watched), then the ones that finish what was typed ("fr" offers Friends, Fringe, From). A long name is shown short ("JoJo's Bizarre…") and a press types the whole of it. **The keys are the app's own, in a typewriter's order** (the digits, then q w e r t y; delete, a space bar and "clear"), at the left of the screen with what is typed over them; the names and the posters are beside them. Right from the keys lands on the first poster, whichever key had the focus, and left from the posters goes back to the keys. The settings change it to the Apple TV's own keyboard (from A to Z; down from it lands on the first poster). What is on the list has a tick, and holding a poster puts it on or takes it off. |
| **My List, all of it** | Behind "See all", the last card of a list's row that is longer than the screen is wide: every title as a wall of posters, the one added last first. Over them, one press shows the list from A to Z instead, or the series or the films alone, and the page opens that way the next time. A press opens a poster, holding it takes it off. |
| **A title** | Its artwork, what it is, **Play** (or **Resume S10 · E2**, with what is left), **My List** (a plus; a tick once it is on the list, and a press takes it off) and **Trailer** where the catalogue names one: the trailer over the whole screen, with its sound, Menu to come back. A press of the centre brings up the system's own bar, which says whose trailer it is and how sharp ("Trailer · 1080p", the file's own picture); where the trailer came with English subtitles they are on from its start, and that bar's subtitles button turns them off. **Under a film's buttons the page leads to other titles: the other films of its collection** (the Avengers' films on Endgame's page, in the order they came out, this film marked among them and what was watched ticked), **then one row "More like this"**; a film still to come out, or one with nothing to play, is dimmed there with "Not here yet", and its own page offers "Tell me when it is here". Down from the buttons goes into those rows and up comes back. Under them the film's page says who directed and wrote it, who is in it, when it was released, where it was made and what it won; a series' page says who is in it, who wrote it and where it is from in one line. A series lists its seasons and episodes, opened on the one being watched, with a tick on what was watched, and **"More like this" stands under its episodes** (its heading shows at the foot of the screen). Choosing an episode plays it. |
| **Versions** | Behind a quiet button and behind a long press on an episode: every version the server has, as "1080p · 1.7 GB · From the server · 113 sources", the release's name in small print. A release dubbed in Romanian says so in that line ("1080p · 11.2 GB · Dubbed in Romanian · From the server · 102 sources"), by the server's word and never by its name; the server lists it after the originals of its sharpness, so Play takes an original where there is one. |
| **The player** | While it loads, the title's page as it were: the artwork, the name at the bottom left, one sentence ("Starting in about 20 seconds") and a thin line along the bottom that fills as the start gets ready; a version that does not start is left for another by itself. Nothing over the picture while it plays. A press of the centre (or of up or down) brings up the bar: the episode's name, the line of the file with what is left, and a row of buttons for everything the remote can do there: Pause, Next episode, Subtitles, Audio. Left and right go 10 s back and forward, with nothing coming up over the picture; **held down, either brings the bar up and runs its knob along the line**, faster the longer it is held, and the picture goes there when it is let go. "Next episode" counts the episode it leaves as watched. "Subtitles" and "Audio" open the file's own tracks to choose from, and how large the subtitles are; English and Romanian subtitles come first, and English ones are on where nothing was chosen; the choice of a track holds for the rest of the series, the size for everything. While a file's intro plays, "Skip intro" is offered in the corner and the centre of the remote goes past it (where the file itself says where its intro is, or, for an episode, where the server found it by comparing the season's episodes; "Skip recap" the same way for a recap); for a profile that turned that on in the settings, the intro is gone past by itself and the corner says "Intro skipped". While an episode's credits play (where the file says where they begin), or after a jump to the end of an episode, "Next episode in 5 s" counts down in the same corner and the next one starts by itself; the centre starts it at once, Menu lets the rest play. **On an episode whose file does not say where its credits begin, "Next episode" comes up where the server found them by the picture of the file's last minutes** (the picture black to the end, or the last cut to black before a closing scene) **and waits for a press**: no seconds count there and nothing starts by itself, since a scene may still follow; the episode counts as watched from there. That offer is the button under the focus: up leaves the focus on it, and with the bar up, up from the bar's line reaches it. At the end of an episode the next one is offered and starts after 5 s; it was fetched onto the Apple TV while this one played, so it starts at once, whatever the link does by then. **Leaving the app while something plays** (the Apple TV's home screen, another app, sleep) pauses it there: whoever opens the app again finds the picture where it was left, the bar up and Play under the focus, and nothing has played unseen. |
| **Settings** | Under the app's name and version, **TMDB's logo and the sentence TMDB's terms ask for** ("This application uses TMDB and the TMDB APIs but is not endorsed, certified, or otherwise approved by TMDB": what a title is, and what there is to browse and to find, on a server that keeps a catalogue, is TMDB's data). The server; how the subtitles look for whoever is watching (a page with the three sizes, the dark box and a sample line where the player draws them); **whether intros are skipped by themselves** for whoever is watching (one button; they wait for a press of "Skip intro" until somebody turns it on); **which language the app speaks** (English or Romanian, each under its own name; the Apple TV's own until one is chosen); **which keyboard the search is typed on** (the app's QWERTY keys until somebody chooses the Apple TV's own); whether the connection's numbers are shown on this Apple TV (they are, until somebody hides them); and what this Apple TV remembers for whoever is watching. |
| **Profiles** (the last tab; with more than one profile it carries the name and the picture of who is watching) | "Who's watching?": choose, add a profile, hold one to change its picture or name or to remove it. A new profile comes with a picture and a name already given ("Clever Fox"), so one press makes it; both are chosen from what the app offers (the pictures to the left of Save, the names to its right), and a name can be typed instead. The app never starts here: it goes on as whoever watched last. |

## How it is built

Two layers, and a rule for each.

**`packages/apple-kit`, a local Swift package: everything that is not a view.** Its
targets are the boundaries and the compiler holds them (a target can
only import what `Package.swift` lets it). Swift 6 language mode, so
data races are compile errors.

| target | what it is | may import |
|---|---|---|
| `Domain` | the app's own words (`Title`, `Episode`, `Season`, `Playable`, `StreamRow`, `ShelfQuery`, `WatchEntry`, `PlayIntent`, `ServerLink`, `Failure`, `Profile`; for a play `PlaybackRequest`, `FileKey`, `EngineEvent`, `EngineSample`, `MediaTrack`, `TrackChoice`, `SubtitleLanguage`, `SubtitleLook`, `Chapter`, `SkipTimes`; `ListArrangement`; `Trailer`; `SearchKeyboard`; `RelatedTitles`) and the **ports**: `Catalogue`, `ChartSource`, `ReleaseSource`, `RelatedSource`, `StreamSource`, `SkipSource`, `TrailerSource`, `ServerLinkStore`, `WatchHistory`, `MyList`, `WaitList`, `ListArrangementStore`, `TrackChoices`, `SubtitleLanguageStore`, `SubtitleLookStore`, `IntroSkippingStore`, `SearchKeyboardStore`, `ProfileStore`, `ProfileMemory`, `ProfileKeeping` (the profiles a server keeps), `ProfileTellingStore`, `PlaybackEngine`, `PlaybackHost`, `PlaybackTap`, `ServerFinding`, `ServerPairing`, `EventLog`, `HandoverSource`, `HandoverKeep`; `ServerAddress` (where a server answers, as it is typed and which may be asked over plain HTTP); `TopShelf` and `AppLink` (the home screen's row and the address a card of it opens); **`ServerWays`**, every port of the server as one thing the composition root is handed, with `ServerPhrases` (the words a server brings), `ServerRefusal` (what it sends in place of a file) and `NoServer` (the ways to none) | nothing |
| `Networking` | one HTTP GET with a deadline (`HTTPClient`), the same with answers kept on disk (`CachingHTTPClient`), one request whose status is part of the answer (`HTTPExchange`, for Trakt and a server; `held(to:)`, the same to the one server that shows a key, `HeldKey`), and lenient JSON helpers | nothing |
| `Trakt` | adapter: `HistorySharing` over Trakt (`TraktSharing`: the sign-in by a code, a play told, what was played elsewhere read back). The one target that knows Trakt ("History on other devices", below) | `Domain`, `Networking` |
| `Storage` | adapters: `KeychainItem`, one item of the Keychain, which the ways to a server keep what opens it in; `WatchHistory`, `MyList`, `WaitList`, `ListArrangementStore`, `TrackChoices`, `SubtitleLanguageStore`, `SubtitleLookStore` and `IntroSkippingStore` in the preferences, each with a scope (`KeptTitles` is how a list of titles is written, for the two that are one); `ConnectionDetailsStore` and `SearchKeyboardStore` and `LanguageStore` (`DefaultsLanguage`) there too, one answer each for the device; `ProfileStore`, and `ProfileMemory`, which hands out those eight per profile; `ProfileTellingStore` (`DefaultsProfileTelling`: to which server this device's profiles went up, and what it was not told yet); `TopShelfStore` in the preferences shared with the Top Shelf extension (`GroupTopShelf`); `HandoverSource` over another app's App Group and Keychain items (`GroupHandover`) and `HandoverKeep` over this app's own (`DefaultsHandoverKeep`), "Replacing another app" | `Domain` |
| `Pairing` | the device's side of a pairing's proof: `PairingAsk` (from a code, the message that is sent; from the server's message and its proof, a session, and none without the proof) and `PairingSession` (the device's proof; what the device says sealed, what the server hands over opened). CryptoKit, and under the one function it lacks, Go's arithmetic in Swift (`Field/`, with Go's licence). It knows no address and keeps nothing | nothing |
| `EcranServer` | adapter: the ways to an Ecran server over the contract (`EcranWays`; `EcranStreamSource`), finding one (`BonjourFinder`), pairing with it (`EcranPairing`, `PairingCode`) and what is kept of it (`EcranLink`, `KeychainServerStore`). The one target that knows the contract's shapes (`Wire.swift`, `WireVersions.swift`), held by its tests to the contract's own example files: every good one is read, every bad one refused ("The server the app is joined to", below) | `Domain`, `Networking`, `Pairing`, `Storage` |
| `Playback` | the bytes of a play: `ByteStore` (the file on disk that is the buffer), `Downloader` (one connection, the watchdog, the three-way test; what a server sends in place of a file it is told, `Tuning.refusal`, and knows none itself; a server that says when to ask again, `Retry-After` on a 429 or a 503, is asked then, at most half a minute later), who may answer is its maker's to say, `Trust`; a file too large is kept a part at a time), `Ahead`, `DiskBudget`; and of the play after it: `FileShelf` (one file kept between plays) with `KeptFile`. Foundation only, no player. **It depends on nothing else of the app, so a tool that measures a play can link this same target** | nothing |
| `Phrasebook` | **everything the app says, once per language** ("The languages", below): `Phrasebook` (one value per language), a page per screen under `Pages/` (a protocol: `BrowsePhrases`, `PlayerPhrases`, …), and a file per page and language under `English/` and `Romanian/`; one page is not the app's own, `server`, which the ways to a server bring (`ServerPhrases`). No logic of a screen | `Domain` |
| `Presentation` | `LanguageModel` (which language, and the phrasebook the rest is given), and one model per screen (`SessionModel`, `FindServerModel`, `PairModel`, `ProfilesModel`, `ProfileEditModel`, `BrowseModel`, `TrailerModel`, `TrailerPageModel`, `SearchModel`, `MyListModel`, `TitleModel`, `StreamsModel`, `LaunchModel`, `PlayerModel`, `SubtitleStyleModel`, `IntroSkippingModel`, `ConnectionDetailsModel`, `SearchKeyboardModel`): what the screen knows and does, against the ports only. Rules are pieces of their own: `ContinueWatching`, `VersionChoice`, `NextEpisode`, `VersionWords`, `BrowseCard` with where the focus goes when a card leaves its row, `MissingTitles` (what the charts said has nothing to play, for the pages of the titles) and `Arrivals` (what came of the titles waited for), `TitleRows` with `TitleRow` (which rows a title's page has under its buttons, and what a poster of them says across its foot), `AppSection` (the app's sections in the tabs' order, for the tabs and a browse page's side bar alike), `LogoInk` (when a title's logo is too dark to read), `TrailerQuality` (the name a picture's size goes by), `ProfileAvatars` (the pictures and names a profile is offered), `SearchKeys` (the keys of the app's own keyboard, their rows, and what a press of one types); for the player `StallCounter`, `StartGate`, `ResumePoint`, `PlainWords`, `IntroSkip` and `RecapSkip` (which of a file's chapters is its intro, its recap), `SkipPlan` (whose word on them counts: the file's, then the server's by sound, then the crowd's) with `Skippable`, `SkipsByItself` (when an intro is gone past with no press), `EndCredits` (where its credits begin by the file's own chapters) and `CreditsPlan` with `CreditsMark` (whose word on the credits counts: the file's, then what the server read off the picture, which offers the next episode and starts nothing by itself), and for its tracks `TrackSelection`, `TrackMatch`, `TrackWords`, `PreferredSubtitles` (the languages the household reads, and which of them whoever is watching does); `TopShelfRow` (what the home page leaves for the Apple TV's home screen) and `OpenedLink` (what an address from outside the app opens); `TakingOver`, what an app that replaces another does at its start | `Domain`, `Phrasebook` |

- A service's JSON never leaves its adapter (`EcranServer`'s
  `Wire.swift`, `TraktWire.swift`), nor does the shape of what is kept
  in the preferences (`HistoryWire.swift`, `TitleWire.swift`). Another
  kind of server is one new target.
- A screen model never sees a URL to fetch or an adapter. That is why
  all of them are tested with fakes, on the Mac, in under a second.
- A failure is a `Failure`: a sentence with no URL in it, in
  English for the log, and its kind (`Failure.Reason`) for the screen
  to say in the language it speaks.
- **A view and a screen model write no sentence of their own.** A model
  is given the phrasebook when it is made and takes its words from the
  page of its screen; a view reads `@Environment(\.phrases)`. The log
  is English whatever the app speaks.
- **The pairing's arithmetic is held to the contract's vectors**
  (`packages/contract/vectors`), the same files the server's is held
  to: a code that gives their values pairs with a server
  ([docs/spec/pairing.md](../../../docs/spec/pairing.md)). Nobody offers
  CPace in Swift to build on, and CryptoKit has all it is made of but
  one function, the map onto the curve. What that map is given is made
  from the code on the screen, so it has to take the same time whatever
  it is given. It therefore stands on the arithmetic Go signs with,
  which the server's stands on too, ported to Swift
  (`packages/apple-kit/Sources/Pairing/Field/README.md`); beside the vectors, a test
  holds that whatever the map is given, it gives a point of the curve.
- `Playback` is in Swift 5 language mode, the other targets in Swift 6:
  it came from the tool it was measured in, with its state on serial
  queues and behind locks. It was moved, not rewritten.

**`tvOS/`, the app target: views and wiring.**

| folder | what is in it |
|---|---|
| `App/` | `EcranApp` (the entry point: the one place that says which server the app speaks to, by the `ServerJoining` it hands on: the `ServerWays`, the pages that join a server, where what was joined is kept, and a launch argument that joins one; it hands on Ecran's own, `EcranServer`), `ServerJoining`, `Dependencies` (the composition root: the one place that names an adapter, the server's excepted, which it is handed; and the one place that knows who is watching: every screen model is given that profile's history, list and choices, and knows of no profile; a view that draws whose page it is asks here), the tabs and the pages pushed over them (`MainView`, `Route`, `OpenRoute`; `OpenSection`, by which a page asks the tabs for another section), launch arguments, the stderr log; `WhenTheAppIsLeft` (what is done in the short while tvOS gives an app that was left) |
| `Features/<screen>/` | the views of one screen each: `Browse` (home, series, films), `Search`, `MyList`, `Title`, `Versions`, `Player`, `Profiles`, `Settings` (with the page of the subtitles' look), `Setup` (finding a server, the code that pairs, and the page of a server that took this Apple TV back). A view renders its model and sends it what the remote did; it holds no logic |
| `Engine/` | the Apple TV's own side of a play, which needs UIKit and tvOS: `SystemPlaybackHost` (`PlaybackHost`: keep-awake, Now Playing, the system's commands) and `SystemDisplay` (`DisplayMatching`: the TV set asked to follow the file), with `ChosenDisplay` and `PretendedDisplay` before it. **The engine itself is a package of its own, [packages/apple-player](../../../packages/apple-player)**, which the Mac's app is built over too: `MPVEngine` (`PlaybackEngine` over libmpv and the package's downloader; with `MPVCore`, `MPVTracks`, `MPVChapters`, `MPVSubtitles`, `MPVPreset`, `MPVLimits`, `MPVSurface`, `MPVBridge`, and the scene under the knob) |
| `DesignSystem/` | what the screens share: `Brand` (the violet of the mark on near-black), `Backdrop`, `TitleLogo` (a logo too dark for the ground is drawn in white; `LogoTones` measures each once), `RemoteImage` over `ImageStore`, `ProfilePicture` (how each of the app's avatars is drawn), the card, pill and chip button styles, `ChoiceRow` (a line with a tick, for the player's panel and the subtitles' page), `StatusNote`, sizes, wording |
| `../TopShelf/` (a target of its own) | the Top Shelf extension, which tvOS runs apart from the app: `ContentProvider` and `ShelfContent`. It links the package's `TopShelfKit` (`Domain` and `Storage`) and nothing else ("The Apple TV's home screen", below) |
| `Assets.xcassets` | the app icon (three layers), the Top Shelf image, the logo and the accent colour, all drawn by `Config/make-icons.swift` from the brand's numbers in `packages/brand` (`brand.json`, `wordmark.json`; `swift Config/make-icons.swift` regenerates them) |

MPVKit (libmpv, pinned to the build the player was measured with) is
named by `packages/apple-player` alone, and nothing of the app imports
it; the player's views get a surface to show and never learn whose it is.

**Where what is still to come goes:** pacing and the pre-roll offer
are the downloader's and the player model's: `Playback` and
`Presentation`, tested on the Mac.

## One press to play

Choosing Play, an episode or a "Continue watching" card pushes the
player at once. What happens behind it:

1. `LaunchModel` asks the server for the film's or episode's rows and
   takes one (`VersionChoice`): the release the series was last played
   from if the server still lists it, else the server's first offered
   row. The server ranks them; the app does not second-guess it.
2. `PlayerModel` plays that row (below).
3. A version chosen by hand on the Versions page skips step 1.
4. **A version that does not start is left for another** (an episode
   once sat on its loading screen for 23 minutes: the server's list
   for it had been made while one of its sources did not answer, and
   the release taken from it never came). A version is given
   **one minute** to deliver its
   first byte (`PlayerModel.startsWithin`, `didNotStart`). After it
   `LaunchModel.tryAnother` asks the server again and takes a version
   as step 1 does, leaving out the ones that did not start (told
   apart by `FileKey`: an address is new in every list; the same
   release delivered another way is another version). The
   screen says "That version did not start. Trying another one."
   After **three** versions it stops and says so, with "Try again",
   "Other versions" and "Go back": by then it is the server or the
   link. **A version somebody chose by hand is theirs**: its play
   goes on waiting and says "This version is not starting. Press Menu
   to go back and choose another." A start that is only slow (one
   byte is enough) is never this.

The same minute holds for **the file kept ready for the next
episode** ("The next file"): at the hand-over, a version that has had
it and has nothing on this Apple TV is dropped, and the next episode
asks the server as a press of Play does.

The app asks the server for **no stream list** while a title's page
is only being looked at (it asks for the titles the page leads to,
which starts no search and no download): see "What browsing costs the
server".

## The loading screen

One screen from the press of Play to the first frame (`StartCurtain`),
whether the server is still being asked for a version (`PlayPage`) or
the file is on its way (`PlayerOverlay`): nothing jumps between the
two. It is laid out as a title's page is, so that Play feels like
that page becoming the film.

- **For the household:** the artwork, the title's logo and the
  episode's line at the bottom left; under them **one sentence**; and
  **a thin line along the bottom** that fills as the 20 s of the
  start gate fill, with a piece of it running along while there is
  nothing to measure. No number of the connection is among these
  words.
- **The sentence** (`PlayerModel.status`, `PlainWords`): "Finding the
  best version…", "Getting it from the server…", "Loading…"; what it
  waits on as soon as it waits on something ("The server is still
  fetching this from its sources."); and, once there is a rate to go
  by, **"Starting in about 20 seconds"** (`StartEstimate`: the
  seconds of video still missing, at the rate the last eight seconds
  of them arrived; said only after five seconds of samples, roundly
  ("about a minute"), never under three seconds or past ten minutes,
  and it does not creep up). Nothing here moves by the clock alone.
- **After 12 s** (`PlayerModel.longStart`; a start takes 3 to 8 s on
  a home link) a second, quieter line: "This is taking
  longer than usual."
- **What could not be played stands in the same place**: the
  sentence as a headline, what to do under it, and for a play that
  failed the engine's exact reason in small print; where the server
  had nothing or could not be asked, three buttons.
- **For whoever runs the server, apart from it:** the connection's
  numbers in a small panel of their own (`ConnectionPanel`, fed by
  `ConnectionFacts`), at the bottom right of the loading screen and
  at the top right of the player's bar: the version, the speed, how
  long the server took to answer the last request, the seconds ahead
  (of the gate's 20 while it is closed), how much of the file is on
  this Apple TV, the connections and how many hung, what the download
  waits on in its exact words, the stalls. Each line only once it is
  known. **Shown until somebody hides it**: Settings, "Connection
  details", one answer for the Apple TV
  (`ConnectionDetailsModel`, `DefaultsConnectionDetails`).
- **"Server answered in 118 ms" is not a ping.** It is the time from
  a download request to the server's first byte, which the
  downloader measures for every request it makes anyway
  (`Downloader.Snapshot.answeredInMs`); it includes the server's own
  work. The app sends no request to measure anything: the answer
  time is enough.

## What the server says in place of a file

A server that sends nothing of a file says why
([play.md](../../../docs/spec/play.md), "A failure"), and the app does
something about each (`PlayWord`). The word is in the body of the refusal,
and only with its own status is it the server's: at most 1 KiB of such a
body is read, for two seconds at most, and no byte of it is the file's.

| The word | What the app does | What the screen says |
|---|---|---|
| `not-yet` | waits as long as it is told (`Retry-After`, at most 30 s), asks again, and takes another version once this one has had its minute | "The server is still fetching this version." |
| `busy` | the same | "This Apple TV already has two plays open. Waiting for one to end." |
| `unavailable`, `refused`, with nothing of the file here | that version did not start: another is taken at once, not after a minute | "That version did not start. Trying another one." |
| `unavailable` in the middle | waits and asks again, while what is here plays | nothing, until that runs out |
| `refused` in the middle | the play is over | "The server does not give this version to this Apple TV. Try another one." |
| `ended` | asks once what there is to play and goes on with the same file from its new address, with all of it that is here | nothing, unless the file is in the list no longer |

- **A version chosen by hand is not changed for another**: it goes on
  asking where that may help, and says that it is not starting.
- **An address is over while its file is not**: it is good for a day,
  and a film paused overnight outlives it. The download stands still
  where it was and is handed the new address (`Downloader.goOn`); the
  picture never stops while there is something to show. A new address
  that brings nothing and is over as well is not followed by a third.
- The server goes on counting the old address as a play for five seconds,
  so the new one may be told `busy` first. That is waited out like any.
- A download nobody listens to (a file left on the shelf) is over with
  its address.
- What a server's words are is the ways' to say (`ServerWays.playWords`);
  a server that says nothing in a body has none of it read.

## The player

- **The engine reports facts** (`EngineEvent`: the position, a pause, a
  read waiting for bytes, a sample of the download once a second, the
  file's audio and subtitle tracks and which are on, the file's own
  chapters, how much of a file kept ready is there) and takes nine
  orders (pause, seek by so much, seek to a place, play this track,
  draw the subtitles like this, lift them, keep this file ready, make
  the picture's decoder anew, stop).
- **`PlayerModel` decides what they mean:** the start gate (20 s ahead,
  or the whole file, or 5 s ahead on a link that brings the film
  several times faster than it plays: see "A quicker start on a fast
  link"; the first frame is held meanwhile, under the artwork), the stall count (with its six exclusions: a wait
  right after a switch of a track is a track wait, like a seek's), the
  sentence the screen owes, what is kept of the play, what
  follows, when the bar is up (on a pause, and for 5 s after a
  press that brought it up or was made in it), which buttons it has,
  and where the focus is in it.
- **Plain words, the exact ones apart.** The screen says "Loading…", "The
  connection dropped. Waiting for it to come back.", "The server is
  still fetching this from its sources." (`PlainWords`). The app's own
  words and numbers ("6 of 20 s", "waiting on the sources") are in the
  connection's panel, not under the sentence ("The loading screen");
  a failure's exact reason stays in small print under what to do. The
  log has only the exact ones. While a file simply plays the screen
  says nothing.

- **Everything the remote does is on the screen**: the centre always
  does something, and nothing is a hidden gesture of up or down. The
  centre brings up **the bar**: what is playing at the top, with the
  subtitles and the sound that are on (and under them the connection's
  panel, unless the settings hide it); at the bottom the line of the
  file and a row of buttons, one for each thing
  there is to do: **Pause** (or Play), **Skip intro** while the file's
  intro plays (**Skip recap** while its recap does), **Next episode** where one follows, **Subtitles** in a
  file that has some, **Audio**. Where the play is and how much of
  it is left are the bar's largest words after the name (38 points;
  at 25 they were too small). It
  stays for 5 s after the last press, and for as long as a pause
  does. **A jump over the bare picture brings no bar up**: the
  picture is the answer, the subtitles stay where
  they are, and the centre after it is still the bar's first press.
  **A small mark at the picture's side says how far** (`JumpMark`,
  `JumpMarkView`):
  "+10 s" at the right, "−10 s" at the left, for 1.5 s. Presses the
  same way while it is up are one jump and it says their sum
  ("+30 s", from a minute on "+1 min 30 s"); a press the other way
  begins a new one. It says how far the picture really goes ("−4 s"
  four seconds in), and nothing at the very beginning, where a jump
  back is none. It is not a button and does not look like one. A
  jump made in the bar has no mark: the bar's line and clock say it.
  Up and down bring the bar up, on Pause. (At first down
  opened the panel, up went a minute forward and the centre did
  nothing: none of it could be seen.)

| remote | over the bare picture | in the bar |
|---|---|---|
| the centre | what the corner offers ("Skip intro", "Skip recap", "Next episode"); with nothing offered, the bar, on Pause | the button under the focus; on the line, pause and play |
| left, right | 10 s back, forward; no bar comes up, only "−10 s" or "+10 s" at that side for a moment | on the line, 10 s back, forward; among the buttons, along them |
| left, right, held down | what the press did, and nothing more | on the line, the knob and the clock run that way, faster the longer it is held; the picture goes there at the release |
| up, down | the bar, on Pause | from the line down to the buttons, from the buttons up to the line |
| play/pause | pauses and plays; the bar is up while paused. At the end of an episode: starts the next one now | the same |
| Menu | leaves, and the position is kept | takes the bar away; from a pause it leaves |

  Menu first closes the panel (back to the bar, on the button the
  panel was opened from), and while the next episode counts down it
  first lets the rest play (below).

- **An arrow held down on the line runs along it** (at first a hold
  was one press). The knob and the bar's
  clock run that way while it is held, 20 s of the file a second at
  first and twice as fast after every 1.5 s held, growing all the
  while and not in steps (in steps it feels like one constant speed
  with the remote in hand), up to 10 minutes a second (`LineHold`:
  an episode from end to end in under 8 s, a film in about 17); the
  end of the line on that side shows a
  fast-forward sign meanwhile. **The picture goes there once, at the
  release**: one jump, so one request to the server however far the
  hold went. The knob stops at the file's beginning and 10 s before
  its end (a press from there reaches the end); the bar stays while
  it is held and for its 5 s after. **Over the bare picture a hold
  brings the bar up, the focus on its line, and runs there the same
  way**: whoever looks for a place sees where the hold has got to. On
  a button of the bar a hold is what its press was. The press's own 10 s still
  happens first: an arrow is held once it has been down for 0.5 s
  (`PlayerModel.holdBegins`).
  **How the app hears it:** SwiftUI says an arrow was pressed, once
  (`onMoveCommand`); `ArrowHolds` listens at the window for the press
  itself with two long-press recognisers (left, right; the remote's
  touch surface not counted), beside the focus and without taking
  the press from it, and tells the model `hold` and `release`. A
  hold whose release never comes (the app left, the focus moved off
  the line) jumps nowhere.

- **A picture over the knob while it is held.** While an arrow is
  held the real picture stays where it was, so the scene the knob has
  run to stands over the knob, small (400 points wide, clear of the
  line's ends), and the place is found by eye and not by the clock.
  **It is the file's own keyframe at or just before that place**: 1
  to 4 s before it in most files (Netflix's files have one every
  1.3 s, HBO Max's every 4 s), up to 10 s in a film ripped from a disc.
  **Made on this Apple TV, from its own copy of the file**: a second,
  small reader beside the player (`FileScenes` over `SceneReader`;
  FFmpeg's own libraries, which the player already brings) finds the
  keyframe by the file's index, decodes that one frame by software on
  one thread and scales it to 640 pixels (on an Apple TV:
  23 to 25 ms from the asking to the answer in the middle, on a
  16 Mb/s film beside its own download; each hold's line in the log
  says its own). No server is asked and nothing is kept: this is how Infuse,
  IINA and KSPlayer do it, where Plex and Jellyfin make strips on the
  server ahead of time. **The reader takes only what is here**
  (`SceneInput` over `ByteStore.peek`): it never waits for a byte and
  never tells the downloader, so looking at a place does not pull the
  download away from where the play is; a file with holes read as it
  lies on the disk gave keyframes minutes away from the place. Before
  it reads, the reader asks the file's index where the keyframe lies
  and whether those bytes are here (`SceneReader.keyframe(before:)`):
  a read that fails is a line of FFmpeg's in the player's log, ten a
  second in a hold (FFmpeg has one log for the whole app, and mpv
  listens to it). **A
  place that is not on this Apple TV yet has no picture, and the
  bar's clock alone says where the knob is**, as before; so has a place
  let go of, in a file kept a part at a time, and a file with no index (the
  reader gives up after five tries, and the log says why). A picture
  is shown only while it is the knob's place (`ScenePicture.shows`:
  its keyframe no more than 30 s before the place), never one from a
  place the knob has left.
  **Who asks:** `PlayerModel` (`picture()`), at the hold's beginning
  and with every pulse of it (ten a second), one asking at a time, so
  a knob that outruns the reading gets the newest place; `HeldScenes`
  keeps the hold's picture and its count. **A press of 10 s asks for
  none**: it moves the real picture. The small picture lies over the
  subtitles for as long as the arrow is held.
  **Lines:** `scenes: the first picture over the knob read in 14 ms,
  a keyframe of this Apple TV's copy of the file (h264, 1920 × 804),
  made 640 × 268`; the hold's own line ends `, 30 picture(s) over the
  knob (each 15 ms after its asking in the middle, 25 ms at the
  slowest), none at 2 place(s) asked`; the summary's `pictures over
  the knob at 30 place(s)`; `scenes: no more pictures over the knob
  for this file: …`.
  **Not there:** a picture for a press; a strip kept from one play to
  the next; the hardware decoder (it is the player's); an HDR file's
  colours made right for the small picture (none was at hand to try).

- **A stream the player ends short of its file's end is opened
  again where it stopped** (`PlayerModel.endedEarly`: a read once
  failed under the player, it took a sound file for broken, and
  the screen said "This version could not be played"). By itself,
  with the pause somebody had asked for and no other; the screen
  shows a jump's wait. Twice within a minute; a file that stops
  there a third time, or shows nothing for 30 s, is a failure, and
  the screen says "This version stops before its end. Try another
  one." The file's real end (its last 5 s) is the end, as before.

- **The bar's focus is the model's, not the system's**
  (`PlayerModel.move`, `select`; `PlayerScreen.barFocus`): the picture
  keeps the remote, and `PlayerControls` only draws where the focus
  is. With real buttons the system's focus went from the last button
  up onto the line, where right then jumped 10 s (seen in the
  simulator). The panel is the system's focus, as before.

- **The player is never on the network.** The downloader fetches the file
  into `Caches/bridge/`, and mpv reads it through stream callbacks. The
  file is removed when the play closes, and whatever a killed play left
  behind is removed at the next launch.
- **A file larger than the storage budget (free space less 10 GB) is kept
  a part at a time** (`ByteStore.keep(within:)`, `DiskBudget.window`): the
  budget's worth of it, or, where little is free, half of that up to a
  gigabyte; under 256 MB the play says that there is no room.
  - What lies further behind the player than a quarter of that is let go
    of, its blocks given back to the disk (`F_PUNCHHOLE`), and so is what
    a jump left behind further ahead. The file's first 16 MB and last
    32 MB stay: an opening reads its head and its index there.
  - While the part is full the download rests, with no connection open: the
    server cuts one that takes nothing for a minute. It goes on once half
    of what lay ahead was played, long before the player wants for
    anything. The connection's panel says no speed meanwhile, since
    nothing is wrong.
  - The bar shows no share of the file as being here, the next episode is
    not kept ready beside it, and a jump to what was let go of fetches it
    again.
  - Until this, mpv read such a file from the network by itself: it asked
    for no certificate, heard none of the server's words, and had a start
    gate of its own.
  - Seen in the simulator with a film of 2.5 GB and room for 1: 976 MB on
    the disk at the most, jumps of 40 minutes forward and 33 back, no
    stall. Not yet seen with a real file too large, nor on an Apple TV:
    the largest played so far was 17 GB against a budget of 94.
- **The player opens the file it is handed, and nothing a file names**
  (`MPVLimits`). A file's name says nothing of its
  bytes: a playlist saved under a film's name had libmpv fetch the
  addresses it lists, which can be another machine of the home's
  network, and a stream's description had it open the port the file
  names and wait there. Two settings stop both: `access-references=no`
  (mpv's readers of playlists, edit lists and cue sheets refuse the
  file, and ffmpeg's readers open nothing a file names), and a list of
  protocols for ffmpeg's readers that holds none which reaches
  anything (the reader of a stream's description opens its sockets by
  itself, and only that list stops it). A film is read as before, by
  the same reader; a file that is no film is one the player does not
  recognise, and the play fails as any unreadable file's does. Forcing
  ffmpeg's readers for every file stopped the playlists and the edit
  list too, and was not taken: it changes the reader of every Matroska
  film. Measured in the
  simulator with seven such files through
  both paths; the library's slice for the Apple TV holds the same
  readers and protocols as its slice for the simulator. Not yet played
  on an Apple TV.
- **What is remembered** (`WatchHistory`, on this Apple TV only): per
  film and episode, where the play stopped, with what it is (its name
  and pictures) and the release it came from; every 10 s and on
  leaving. In the last minute (or the last 3 % of a long file) it
  counts as watched. A play left in its first 30 s changes nothing that
  was kept. **An episode left by "Next episode" counts as watched,
  wherever that was pressed** (an episode had stayed unwatched at
  19:35 of 21:57 with two episodes played
  after it): no place is kept in it, and the file kept ready for the
  next one stays, since that is the file the hand-over plays (until
  then such a press in the middle removed it and fetched it again).
  The newest 200 are kept.
- **Subtitles and sound** (the file's own tracks; none are fetched
  from elsewhere): once the file is loaded the engine lists them, and
  the panel names each by its language ("Romanian"; the file's own
  name for it, its channels and codec as small print). A choice is an
  order to the engine and is kept for the film or the series
  (`TrackChoices`, on this Apple TV, and told to a server that keeps
  what its people chose) as a language, not a track
  number: the next episode's file is asked for the same language
  (`TrackMatch`: the same language or nothing, never a "close" one), on
  its load, before the picture moves. Subtitles chosen away stay away.
  A file without the chosen language plays as it is, and the choice is
  not lost. The bar says what is on. mpv draws the subtitles into the
  picture itself.
- **A language per profile, of the household's two**
  (`PreferredSubtitles`, `SubtitleLanguage`): the household reads
  English and Romanian, and each
  profile reads one of them, or none; English until somebody chooses
  otherwise. The panel lists "Off", then the file's subtitles in the
  profile's language, then those in the household's other one, a
  line, and every other language under it in the file's order.
  **Where nothing was ever chosen for a film or a series, the
  profile's language is on** if the file has it (every line of it:
  the plain track before the one with the sounds described, never a
  track of only the foreign parts). That is what stands, not
  anybody's choice: nothing is kept of it, and a kept choice, "Off"
  included, comes before it. A file without that language plays as it
  is, also where it has the household's other one, and the log says
  so once (`subtitles: none in Romanian in this file, which this
  profile reads`: the count that says whether subtitles are ever to
  be fetched from outside the file; every file measured so far
  had both languages). For a profile that reads none, a file's own
  subtitles are turned off. **It is chosen in the settings**
  (`SubtitleStyleModel`, the page "Subtitles": "Language" with
  English, Romanian and Off on the left, the focus on the one that is
  on; "Size and background" beside it), for whoever is watching. A
  trailer's subtitles follow it too. The sound is not touched: the file's
  own stands until somebody chooses.
- **How the subtitles look** (`SubtitleLook`): bold with an outline,
  inside the part of the picture every TV shows; small, medium or
  large, and a dark box behind them, from the panel's third column
  ("Subtitle style"), and from the settings, on a page with a sample
  (`SubtitleStyleModel`; the sample is the app's own drawing, as tall
  as the renderer makes each size: `SubtitleLook.Size.lineHeight` is
  the one number both draw from). It is kept for whoever is watching
  and holds for every title. A change shows at once, also on the line
  that is on the screen and on a paused picture (not "from the next
  line on", as a mistimed look once had it). While the bar is up the subtitles are lifted clear of it. A
  file's picture subtitles come as they are.
- **Skipping the intro** (`SkipPlan`): by whose word an intro is
  where it is, the surest first. A surer word takes the place of a
  less sure one and never the other way, and **a part whose offer is
  on the screen is not changed under it**.
  1. **The file's own chapters** (`IntroSkip`). Once a
     file is loaded the engine lists its chapters; one that the file
     calls its intro ("Intro", "Opening", "OP", "Opening Credits",
     "Opening Titles", "Main Title(s)", "Title Sequence": that name
     whole, whatever its case) and that is followed by another
     chapter, 5 s to 5 minutes later, is the intro. Nobody else's word
     counts for a file that says it itself.
  2. **The server, by sound** (`SkipSource`). The server fingerprints the first minutes
     of every episode it fetches and compares them with the season's
     other episodes; what they share is the intro, in this file's own
     seconds. With it comes how many other episodes begin their intro
     at the same place (`agreed`).
  3. **The crowd** (IntroDB's open list, which the server holds): what
     viewers elsewhere timed for the episode. It is the episode's and
     not this file's, so another cut may be off: the last resort, and
     only ever the button.

  **The asking:** for an episode (not a film, not a trailer), once
  its picture moves, the app asks the server about the file that
  plays (`SkipSource`). The answer says where the intro and the recap
  are, each by whose word (the sound's, the crowd's) and with how many
  episodes agreed, and whether the server is done with the file. While
  the server says it is still working on the file it is asked again
  every 20 s, as long as the play is in the file's first ten minutes
  and nothing surer than the crowd's word is known of the intro (30
  askings a play at most). A server that has no such answer, or a
  row that is not the server's own file, is asked nothing more in
  that play; an asking that fails is one line in the log and nothing
  on the screen. The file's chapters win whatever the answer says,
  and the server is asked all the same: it may know a recap the file
  does not name.

  **An Ecran server** (`EcranSkipTimes`, [asking.md](../../../docs/spec/asking.md))
  is asked by the version's reference alone. A part it says is this
  very file's own (`own`) stands with what is found by sound, and is
  skipped by itself only where it says that two other episodes agree; any
  other is the crowd's. **Credits that are not this file's own are not
  taken at all**: where the credits begin is where an episode counts as
  watched, and another cut's would have one watched that is not. It
  knows nothing of a file of its collection. By the same reference, and
  once, it is told that the file began to play (`EcranPlaybackTap`); the
  play waits for neither, and a file of another server's is spoken of to
  nobody.

  **The offer:** while the intro plays, and until 2 s before its
  end, the corner of the screen says "Skip intro", drawn as the
  button under the focus, which it is: a press of the centre seeks
  to its end. That is a seek like any other; the bar does not
  come up for it. While the bar is up the focus is in the bar, which
  then has a "Skip intro" of its own, and the corner's is not drawn;
  under the panel neither is. Back in the intro by the remote, it is
  offered again. **A recap** is offered the same way as "Skip recap"
  (`RecapSkip`: a chapter the file names "Recap", "Previously",
  "Previously on", "Last time", "Last time on" or "(The) Story so
  far", that name whole; else the server's word), and the intro has
  the corner where the two meet.

  **By itself** (`SkipsByItself`). A profile that turned "Skip
  intros by themselves" on in
  the settings (`IntroSkippingStore`, off until somebody does) has
  the intro gone past with no press, once a play, when the play runs
  into it: by playing on into it, by a jump forward that lands in
  it, or because its times came while it played. The corner then
  says "Intro skipped" for 4 s, in words that are not a button. Not
  where somebody chose to be in it (after a jump back into it by the
  remote; in a play taken up again more than 5 s inside it), not
  while the picture stands paused, and never twice: from then on it
  is the button's. **Only on a sure word:** the file's own chapters,
  or the server's by sound with at least two other episodes that
  agree on where it begins (two episodes alone can share a moment of
  the scene before it: 2.5 s were measured). With fewer, and on the
  crowd's word always, the intro is the button's as if the switch
  were off. **A recap is never skipped by itself.**

  **In the log:** `chapters: … the intro is 1:42 to 3:10`; `skip: the
  server says (asking 1): the intro 1:58 to 2:42 by sound (3 other
  episode(s) agree), no recap; that is all it will know`; `skip: the
  intro is 1:58 to 2:42, from the server, by comparing the sound of
  the season's episodes`; `skip intro offered at 1:58`; `remote: skip
  intro, from 2:01 to 2:42`; `skip: the intro is skipped by itself,
  from 1:58 to 2:42 (its times: …)`; `skip: the intro is not skipped
  by itself in this play (…): it is the button's`; `skip: the server
  could not be asked where the intro is: …`; and in the settings
  `settings: intros are skipped by themselves`.
  **Which files name it themselves:** of the files looked at, the
  Netflix releases name their intro (and their
  credits); one sitcom's HBO Max files have no chapters at all; the
  Blu-ray releases have numbered or named scenes. The app guesses
  nothing itself, and nothing is kept of a skip.
- **The next episode:** while an episode plays the catalogue is asked
  what follows it. At the end it is offered and starts after 5 s;
  Menu stops there.
- **The next episode, from the credits** (`EndCredits`): from the
  file's own chapters and nothing else, like the intro. A chapter the
  file calls its credits ("Credits", "End Credits", "Closing Credits",
  "End Titles", "Ending", "ED", "Outro": that name whole, whatever its
  case), in the second half of the file and at least 5 s before its
  end, is where they begin; of several, the last. From there the
  corner of the screen says "Next episode" with which one it is over
  it, drawn like "Skip intro", and a press of the centre hands over to
  it at once. **It starts by itself after 5 s of the credits**: the
  button counts them
  ("Next episode in 4 s") and says under it what stops that, "Menu:
  watch the credits". Menu then lets them play and is used up (it
  does not leave the player; a second one does): the offer stays
  without seconds, for a press, and the end of the file counts its
  5 s as before. The seconds run only while the picture does: paused
  there the offer stays above the bar without them, under the panel
  it is not drawn, and back out of the credits by the remote it goes;
  in again, the 5 s begin again, unless Menu chose the credits. **A
  jump in the credits begins them again too**: somebody is looking
  for a place. While the bar is up the offer is drawn above it,
  quiet (the focus is in the bar, whose "Next episode" starts it),
  and its seconds run on. Seconds counted before the file ends are
  not counted again by the card at its end.
- **After a jump to the end**, the next episode is offered with its
  seconds and the end is not waited for: most
  files name no credits. In those, a jump forward that lands in the
  file's last part (where it counts as watched: the last minute, or
  the last 3 % of a long file) is taken for somebody skipping to the
  end: the same offer, the same 5 s, "Menu: keep watching" under it.
  A jump back takes it away again, also within that part (somebody
  wants to see this), and a file played into its last minute without
  a jump offers nothing until it ends, as before: nothing is guessed
  about where an episode's story stops.
  **A file that names its credits counts as watched from where they
  begin** (`ResumePoint`), a film too: left there, "Continue watching"
  offers what follows and not the credits, and the file kept ready for
  the next episode stays. A file that names none is judged as before
  (its last minute, or its last 3 %). **Which files have it:** the
  Netflix releases, as for the intro (one anime's credits are three
  minutes of a 25-minute file).
- **The next episode is kept ready** (the file that
  plays, whole, then the next one). Once the file that plays is whole
  on the Apple TV:
  1. `PlayerModel` asks the server what it has for the next episode:
     the one stream list its play would have asked for, asked early.
     It takes a version as a press of Play would (`VersionChoice`: the
     release this one plays from, else the server's first).
  2. The engine has the `FileShelf` fetch that file. There is still one
     connection at a time: the next file starts when this
     one is whole.
  3. At the end the hand-over carries that version
     (`PlayIntent.prepared`), so the server is not asked again, and the
     next play's engine **takes** the file from the shelf, download and
     all: it plays from local bytes, and a file not yet whole goes on
     arriving on the same connection.
  - **Which file it is** is a `FileKey` (the episode, the delivery, the
    release, the file's name and size), never its address: the server
    writes a new tag into every address in every list.
  - **Both must fit:** the kept file is held against what is free at
    that moment, less the 10 GB floor; one that does not fit is
    removed, and its play starts from the network. A file taken from
    the shelf is held against the bytes still to come.
  - **What is kept, and until when:** one file. A play of anything else
    drops it. Left in the middle of an episode (not in its last minute),
    the play removes what it had kept: what comes next then is this
    episode again, and **its own file takes that place on the shelf**
    (below). The cleanup at launch removes it like any file.
  - **Not beside a file kept a part at a time**, which is never whole, and
    nothing follows a film.
  - **What it costs:** every episode that becomes whole on the Apple TV
    has the next one fetched too, whether or not anybody goes on to
    watch it: one stream list (on which the server starts its own
    fetch of the top row) and that file over the link.
- **A play left in the middle keeps its file** (before this,
  every play taken up again fetched its file anew, a
  film's 8.4 GB among them, though it was whole on the Apple TV).
  `PlayerModel.close` decides (`keepsItsFile`): the play is left where
  this file is what comes next (not at its end, in its credits or for
  the next episode), it did not fail, and something of it is here.
  The engine is then stopped with
  `stop(keepingFile: true)` and puts its store and its download on the
  `FileShelf` (`keep`) instead of removing them; **a download that is
  not over goes on there**, the one connection there is. The play that
  takes it up again asks the server for its list as any press of Play
  does, takes the same version (`VersionChoice`: the release last
  played), and its engine finds the file on the shelf by its `FileKey`:
  `kept ready on this Apple TV: 103 of 1732 MiB local`, the first frame
  from the device's own bytes (0.3 s in the simulator, where a start
  from the link took 4), no second `dl: open #1 from byte 0`. Still one
  file on the shelf: a play of anything else drops it, the next
  episode's file gives way to it, and the launch's cleanup removes it
  (nothing outlives the app: after an install or a restart the file is
  fetched again).
- **The server is told once** that the file plays, when the picture
  first moves (`PlaybackTap`). How it is told is the adapter's.
- **Awake:** while a file plays the idle timer is held off and the app
  is the system's Now Playing app; a pause by the viewer and the end of
  the file release it.
- **The app left with a play on the screen** (`LeavingTheApp`):
  `SystemPlaybackHost` says that the app went into the
  background or is in front again (`SystemEvent.inFront`), the rule
  says what that means for this play, and `PlayerModel` does it. A
  picture that moves is paused where it is and its place is kept at
  once (tvOS may end an app it has frozen without a word); when the
  app is in front again nothing starts by itself: the play stands
  paused, which shows the bar, with Play under the focus. A pause of
  somebody's own is left as it is. A play left before its picture
  came has nothing set playing until the app is back, and then starts
  as it would have. The seconds to the next episode, at the end and
  in the credits, are not counted while the app is away. **Only the
  background is this:** an overlay of the system's over an app that
  stays in front (the Control Centre, Siri) makes the app inactive
  and no more, and the picture plays on under it. Lines: `play: the
  app is left at 0:16: the play is paused there, until somebody is
  back and presses play`, `play: the app is in front again: the play
  stands paused at 0:16, where it was left`.
- **The picture's decoder is made anew when the app is back**
  (`PlaybackEngine.renewPicture`, ordered by the model once the app is
  active again after the background). tvOS ends the
  hardware decoder's session of an app it sends away, pause or no
  pause: on an Apple TV the first frame after a return failed
  (`invalid session, -12903`), six more did, and mpv decoded the rest
  of the file by software. `MPVEngine` sets mpv's `hwdec` off and on
  again, which has mpv make its decoder anew and seek, exactly, to the
  frame it shows: one `invalid session` line is still written at that
  moment (the old session's), and the picture stays on the hardware.
  **The log says which decoder the picture comes from**, when that is
  news: `play: picture: decoded by the Apple TV's hardware
  (videotoolbox)` a moment after the first frame, and `play: picture:
  decoded by software from here on (it was videotoolbox)` should mpv
  ever fall back.

## The search

- **What was found shows while the letters are typed.** A search goes
  out 0.15 s after a letter and is then left to finish; a newer letter
  does not call it back. An answer to fewer letters than are typed now
  is shown while the newest search is on its way, as long as it found
  something and its letters still begin what is typed. An older answer
  never takes the place of a newer one, and nothing lands once the
  field is cleared. (At first every letter threw away the
  search before it: with the remote, a letter comes about as often as
  the catalogue answers, 0.4 to 0.7 s, so the screen said
  "Searching…" until the typing stopped.)
- **Names to pick** (`SearchNames`): the system's own line of
  suggestions, at most six. A
  name is offered when one of its words begins with what was typed,
  letter for letter once capitals, accents and punctuation are put
  aside; nothing near enough counts. First the names of whoever is
  watching (their list, then what they watched), which need no
  answer from anybody; then what the catalogue found, a series and a
  film in turn. More letters narrow them at once. A press on a name
  types it, and it is searched like anything typed.
- **Before anything is typed** the line already has names: the
  viewer's own, the list
  first, then what was watched, six at most. Nobody is asked for
  them. One letter narrows them to the ones with a word that begins
  with it; the catalogue's follow from two letters, when it is
  asked. The words under the field then say "Pick a name, or type at
  least 2 letters of one."
- **A long name is shown short** (`SearchNames.shown`), so that more
  than two fit beside a keyboard that is a grid: a name of more than
  20 letters is cut after the words that fit and ends in "…"
  ("Star Wars: Maul…", "JoJo's Bizarre…"). The cut never ends on
  punctuation or on a joining word ("Star Wars: The…"), and a name
  keeps one more word for as long as what is left of it could begin
  another name on the line ("Star Wars: Episode IV…" beside Episode
  V). **A press types the whole name.** The system draws on the line
  what a press types, not the view's own text, so the short text is
  what it types, and it says so several times, the later ones when
  the line no longer offers the name: `SearchModel` takes the short
  text for the whole name and remembers the last pick, and the view
  hands the model's word back to the field (`SearchView.field`).
- **The keys are the app's own, QWERTY.** The
  Apple TV's keyboard has no such order to choose, so these are
  buttons of the app (`QwertySearch`, `QwertyKeyboard`): the digits,
  the letters in a typewriter's three rows, each centred under the
  one above as a phone's are, delete at the end of the last of them,
  a space bar and "clear". What is typed stands over them with a mark
  where the next letter goes. **Which keys there are and what a press
  types is `SearchKeys`'**, and the model's `press` and `pick`: a
  space goes after a letter only, nothing is typed past 60 letters.
  Letters, digits and a space are all there is: the catalogue finds
  "Spider-Man" for "spider man" and "JoJo's" for "jojos", and the
  names offered put punctuation aside.
- **The page beside the keys:** the names to pick in a line (short as
  above; a press types the whole name, by the model's `pick`, with
  nothing of the system's to work around), and under it the rows of
  what was found. Right from the keys is the first poster, or a name
  from the keys beside the line; left from the posters is the nearest
  key, so that right leads back (a middle key to land on was tried:
  the way back was five presses). The line keeps its room while it
  has no name, and two rows of posters fit the screen: nothing moves
  when a name is picked or the lower row takes the focus.
- **A name that is picked leads to its posters.** A picked name is
  typed, and what is typed is no longer
  offered: the name left the line under the focus, which fell to the
  screen's first key, "1". So the line is not changed while one of
  its names has the focus (`SearchModel.nameFocus`, the page's word);
  a pick is asked of the catalogue at once, with no rest as after a
  letter; and when its answer has a poster and the name still has the
  focus, the page moves it to the first one (`picksFound`,
  `QwertySearch.toTheFirstPoster`), after which the line shows what
  fits what is typed. The log: `search: the focus goes from the name
  to the first poster found for it`. Whoever went back to the keys
  meanwhile stays there; a pick that finds nothing leaves the focus on
  the name. The app's own keys only. **The poster is the picked
  title's own** (`pickedCard`): the viewer's own title by that name,
  or the one whose
  name is the picked one letter for letter with capitals, accents and
  punctuation aside, among the first four of a row; the first poster
  where none is (`search: the focus goes from the name to its title's
  poster`). Left from the lower row of posters reaches the keys, whose
  section runs down the page.

## What was finished, and what comes next

- **"Watched", the last tile of the services' row on Home**
  (`WatchedTile`, `WatchedTileCard`, `BrowseModel.watched`): there
  once anything was finished, made at every return to the page and
  never under the focus. It opens **the page of what was finished**
  (`WatchedModel`, `WatchedPage`, `Route.watched`; `-autoOpen watched`
  as a launch argument): the films in one row, the series in another, the
  one finished last first. **What was finished is the server's to say**
  (`NextKeeping.watched`): a film played to its credits; a series whose
  newest play is an episode played to its credits with nothing shown
  after it (`WatchedTitles`). A title is on this page or
  under "Continue watching", never both. Eight tiles fit the screen
  (`Layout.service(among:)`).
- **A collection's row says the years and marks the next film**
  (`TitleModel.caption`, `nextFilm`, `TitleRow.Mark.next`,
  `ShelfRow.caption`): the film after the one finished last, in the
  order the films came out, one finished already passed over
  (`Domain/NextFilm`). The page's own film says "This film" also when
  it is the next; a film with nothing to play says "Not here yet".
  Release order only: no source says a story order.
- **A film's end suggests the next film of its collection**
  (`FollowingFilm`, `PlayerModel.lookAheadForAFilm`, `NextFilmView`):
  the server is asked what the film leads to as it starts (a week's
  answer, no search), and where the next film has something to play
  the credits' corner offers "Next film" with no seconds running, and
  the end of the file shows its card: picture, year and facts, "Play"
  under the focus and "Back" beside it. Nothing starts and nothing
  leaves by itself; nothing is fetched for it before the press, and
  its play asks the server as a press of Play does. One with nothing
  to play is not suggested, and the film ends as before. The log:
  `next film: … follows in "…"`, `next film: … is suggested at the end
  of the file`, `remote: Play, at the next film's card`.
- **Or the Apple TV's own keyboard** (Settings, "Search keyboard";
  `SearchKeyboardModel`, `DefaultsSearchKeyboard`, one answer for the
  Apple TV; `SystemKeyboardSearch`): from A to Z, a line of letters
  over the results where the Apple TV has one keyboard language (the
  simulator does), a grid at the left where it has two (English
  and Romanian, say). **Only that one can be dictated to or typed
  on from an iPhone, and only it has letters with accents**: those
  come with the system's field, which the app's own keys do not have.
  Both keyboards type into the same `SearchModel`.
- **Nothing here asks the server**: the catalogue only, two requests
  for each search (series and films), kept on the Apple TV for half a
  day like the rest of the catalogue's answers.

## My List

A title's page has a button that puts the title on the list of whoever
is watching, and takes it off. Holding a poster on a browse page or
among the search's results offers the same, and a poster that is on
the list has a tick in its corner there (not in the list's own row).
The home page has the row under "Continue watching"; the Series and
Films pages have it with the titles of their kind.

- **All of it:** a row with more than seven titles (what the screen
  shows across) ends in a card, "See all", that opens the page of the
  whole list (`MyListModel`, `Features/MyList`): posters seven across,
  the one added last first, with whose list it is and how much is on
  it ("12 titles: 8 series, 4 films"), and the name of the one under
  the focus. Holding a poster takes it off; the focus goes to the one
  that took its place.
- **In another order, one kind at a time:** over the posters is a line
  of choices, one press each: "Newest first" (how the page opens) or
  "A to Z" (as a shelf has them: "The Body" under B), and, where the
  list has both kinds, "All", "Series" or "Films". The page opens with
  the focus on its first poster; up from the top row reaches the
  choices. **The page opens the next time the way it was left**
  (`ListArrangement`, kept per profile through `ListArrangementStore`;
  everything, newest first, is kept as nothing at all). A kept kind
  the list no longer has both of shows everything, and that is then
  what is kept. The row on the browse pages is always the list's own
  order: the one added last first. Removing a profile forgets how its
  page was left; "Clear what was watched" does not.

- **On this Apple TV, per profile** (`MyList`, in the preferences):
  the titles themselves, with their pictures and without their
  description, so the row is drawn without asking anybody, each with
  when it was put on. Where the server keeps its people's lists it is
  told which titles are on it, by their ids, and the list is the same
  on every device of the home ("The list and what was chosen, through
  the server", below); a server that keeps none is told nothing.
- **The one added last is first.** The newest 100 are kept: the one
  added longest ago leaves when one more is added. The order is that
  of the moments the titles were put on, whichever device put them on.
- **It is not what was watched:** "Clear what was watched" leaves it;
  removing a profile forgets it.
- **Where the focus goes when a card leaves its row** (taken off by
  its menu, or on its own page): to the card that took its place, else
  to the row's last, else to the first card under the row
  (`BrowseModel.heir`). The same for a card taken out of "Continue
  watching". Without it the focus is on nothing: the system gives it
  back to the card the menu was opened from, which is gone.
- **Not built:** a word when the list is full (the oldest leaves
  silently); an order or a kind that is kept between
  visits to the page.

## Profiles

Each profile has its own "Continue watching", positions, watched
marks, list, choices of subtitles and sound, language of the
subtitles that are on by themselves, and look of the subtitles. All of
that is kept on this Apple TV. **Who the
profiles are, a server that keeps profiles is told**: an id, a name, the
number of a colour and the name of a picture, so that a profile made on
one device of a home is on the others (the last point below). What is
remembered for a profile is told to a server that keeps it, each kind
by a way of its own: where its films stand, its plays, its list and
what it chose (the three sections on the server, below).

- **One profile, nobody to tell apart.** Every Apple TV starts with
  one, "Everyone", which owns what the app remembered before there
  were profiles (under the keys it was written with: nothing is
  moved). The last tab is then called "Profiles".
- **More than one:** the app still starts on its home page, as whoever
  watched last, and the last tab
  carries that name and that picture, as does the heading of
  "Continue watching" (`ProfilesModel.viewer`: nobody, while there is
  one profile). Somebody else says so on that tab: choosing another
  rebuilds the pages for that profile.
- **Rules** (`ProfilesModel`): six at most; a name of up to 20
  letters, no two alike; adding one does not change who is watching;
  removing one asks first and forgets everything kept for it; the last
  one stays. "Clear what was watched" in the settings clears the
  watching profile's only.
- **A picture and a name without typing** (`ProfileEditModel`,
  `ProfileAvatars`): nineteen pictures the app draws (animals, a
  robot, a rocket), each with a name of its own ("Clever Fox", "Sleepy
  Panda", "Night Owl"), and six more names ("Captain Couch", "Blanket
  Burrito"). "Add profile" opens the page with the first picture
  nobody has and its name already given, the focus on Save: one press
  and the profile is there. Another picture brings its own name, until
  somebody chose a name from the list or typed one: then the name is
  theirs and stays. A name somebody else has is not offered; a picture
  may be had twice. The first choice of the pictures is the letter the
  profiles had before. Holding a profile opens the same page for it,
  and there a picture never changes the name. **Who it will be stands in the
  middle of the page, over Save; the pictures are to its left and the
  names to its right**, so from Save the remote goes left for another
  picture and right for another name, and from either the way back to
  Save is towards the middle. (At first Save was the last
  thing of one column: from it only up did anything, nine presses to
  the pictures.) Save is the page's only button;
  Menu leaves with nothing changed. A profile keeps its picture's name, not the
  picture: one a later build no longer draws shows the letter.
- **How it is wired:** `Dependencies` gives every screen model the
  watching profile's `WatchHistory`, `MyList` and `TrackChoices` (from
  `ProfileMemory`), and a play what that profile reads. No screen model but `ProfilesModel` knows that
  profiles exist.
- **Where the server keeps profiles, these are a copy of the server's**
  (`ProfilesModel.look(at:)`, over the port `ProfileKeeping`, which the
  server's ways hand on or do not). They are drawn at once from what
  this Apple TV kept, and brought together with the server's each time
  the home page is opened. Who is watching stays each device's own.
  - **A change made here is so at once and told behind it**: no page
    waits for the server. One the server could not be told is kept as
    untold (`ProfileTellingStore`) and told at the next look, so a
    profile made without the server is not taken for one that was
    removed elsewhere, and one removed without it does not come back.
  - **Meeting a server for the first time, and one that has nobody, this
    Apple TV says its own.** The first profile has the same id on every
    device and is one; **another whose name the server has is that
    person too** (capitals and marks not told apart, as within a
    device), and what this Apple TV remembered for it stays with it
    (`ProfileMemory.adopt`: nothing is moved, the server's id is noted
    as leading to the same keys); any other is made there.
  - **After that the server's are what is so**: a profile it no longer
    has was removed on another device, or forgotten by the server's
    owner, and goes here with what was remembered for it.
  - One the server has no room for stays on this Apple TV, and is said
    again at every look. Nothing is taken from a server that could not
    be asked, nor over a change made here while it was.
  - A server is told from another by a name made of its key
    (`ProfileKeeping.server`), which opens nothing: to another server
    this Apple TV says its own again, and takes nothing away there.
- **A guest is told once what the server keeps of them**
  (`ProfilesModel.tellsAGuest`): where the server says that this Apple
  TV is a guest's, the app says, over whatever page it is on, what the
  server keeps of a guest, until that was read: the names of the
  profiles made on their devices, and since the server keeps where
  films stand, what each watched and where it stopped ("A film left on
  another device", below). It is the sentence the page their link
  opened said, and **it grows with what is kept**: a guest who read an
  earlier one reads the one that stands (`ProfileTelling.sentence`).

## The list and what was chosen, through the server

**What the household sees.** A title put on My List on another device
of the home is on the list here, in the same place, and one taken off
there is gone here. The subtitles chosen there (the language that is
on by itself, their size, the box behind them), whether intros are
gone past by themselves, and the sound and the subtitles chosen for a
film or a series are chosen here at the next play. Nothing is signed
in to: it is so wherever the server keeps them (an Ecran server does;
a server that keeps none hands the app no way to it, and each device
then has its own, as before).

- **This Apple TV's own list and choices are what its pages and a play
  read, and nothing waits for the server** (`ListTogether` over the
  port `ListKeeping`, `ChoicesTogether` over `ChoiceKeeping`). The
  pages and the player are handed them through these (`told`, and the
  four stores of the choices): what is put on, taken off or chosen is
  so here at once, and told behind it. What could not be told is told
  at the next chance.
- **The server is asked what changed** with every look at where films
  stand (when the home page opens, when the app is in front again, and
  every 60 s while the home page shows), and when the page of the
  whole list shows. It answers what changed since a mark it handed
  over.
- **Only "off" takes a title off the list here**, and only "cleared"
  takes the tracks chosen for the titles: what is merely in no answer
  says nothing.
- **The later moment stands**, at the server and here. Of the choices
  each has a moment of its own: a size chosen here does not undo a
  language chosen on a Mac.
- **The server keeps an id and no name**: the catalogue is asked what
  a title is that another device put on the list. One it could not be
  asked about is asked for again at the next look.
- **A track is said in words that find its like in another file**, its
  language and its own name as the file says it, never its number: a
  commentary chosen on a Mac is the commentary here. A name longer than
  the server takes is left out, and the track said by its other words.
- **What this Apple TV had before it met the server goes up once**:
  its list, each title as put on when the list was first read with a
  moment for each, in its order; the tracks with the moments they were
  chosen at; and of the other three what somebody chose away from what
  the app begins with. Two devices' lists under one profile become
  their union.
- **"Clear what was watched" clears the tracks chosen for the titles
  on the profile's other devices too**, in one word that names no
  title. It does not clear the list, and it leaves the other three
  choices.
- **What stays this Apple TV's own**: how the page of the whole list
  was left, whether a long sitting is asked about, what the TV set is
  asked to match, the search's keyboard, the app's language and the
  connection's numbers.
- **A guest is told** in the same sentence as before, which now says
  what is on a profile's list and the sound and subtitles it chose
  (`ProfileTelling.sentence`, the fourth).

**Shown by nobody on an Apple TV**: it is held by the package's tests,
against the server's own stage among them, and built for the
simulator.

## The catalogue, through the server

Where the server the app is connected to keeps a catalogue, everything
the app shows of one is the server's: a title's own page and every
picture, which rows a page has and the titles of each, and what a
search finds. The app asks the server, and the server asks its own
source and keeps a copy.

- **Every page is handed one catalogue, the kit's `CatalogueTogether`**
  (each root's `catalogue`), which is told which server's catalogue to
  ask when the library opens on one (`catalogueIs`, from
  `ServerWays.titles(on:in:)`), in the language the app speaks. On a
  server whose ways have none there is no catalogue to ask, and the
  pages say what they say on a server that has none.
- **A picture is an address of the server's own, and is no address a
  system's picture view is handed**: it is asked for with the device's
  credential, at home over a connection held to the server's key
  (`TitleKeeping.bytes(at:)`). The app's picture store asks the kit's
  `ServerPictures` first, which keeps a fetched picture a week in the
  app's caches, and fetches by itself only what is not the server's.
- **Which rows a page has is the server's to say** (the contract's
  shelves; `BrowseModel.lookForShelves`, asked once when a page first
  shows): Home has what is trending this week, Series and Films what
  is popular, new and best rated and then a row a genre, Anime its
  own. A page lists none of the catalogue's rows until the server
  answered, and words each by what the server says it is (films or
  series, how they are ranked, a genre, whether it is anime), never by
  the server's own word for it. **A row the app has no words for is
  left out**: a row the server adds later is not shown before it has
  words here. A row's titles are asked for when the row comes into
  view, by the server's word for it; each says the catalogue's rating
  where enough people voted, and has the pictures the server says
  there are.
- **A search sends what was typed to the server, in a request's body
  and in no address**, and the server sends it on to its source. One
  line of 2 to 100 characters is a search: anything else is sent to
  nobody and finds nothing.
- **On a server with no catalogue (its owner gave it no key) the app
  asks nobody in its place, and says one sentence** ("This server has
  no catalogue yet. Its owner adds a key at the server's page, under
  “Catalogue”.", `FailurePhrases.noCatalogueYet`): in place of the
  catalogue's rows on Series, Films and Anime (`BrowseModel.problem`,
  or `notice` under what else the page has), over a search
  (`SearchModel.failureHeadline`), and under the button of a series the
  server says nothing of (`TitleModel.noCatalogue`). Home has the
  server's own rows. Of a title there are files of in its own folders
  the server says the name, the year and, of a series, the episodes
  there are files of, and the page is drawn from that; any other title
  is the name and the year the app was handed, without words or
  pictures, and a film of it plays. A page asks again when it next
  shows: its owner may have given the server a key since.
- **The settings show TMDB's logo over the sentence TMDB's terms ask
  for**, under the version: TMDB's own file, as the repository keeps
  it (`packages/brand/others/tmdb.svg`), which
  `Config/make-icons.swift` copies into the app's images. It is drawn
  smaller than the app's own mark.

## What a press does, through the server

Where the server the app is connected to keeps a catalogue, what a
press does is the server's to say, and the app draws the answer and
words it: what whoever is watching has to go on with, which film or
episode a title's Play means, what follows an episode, and what was
finished. The same row and the same episode are then on every device of
theirs, by rules written once.

- **Every page and a play are handed the kit's `NextTogether`** (each
  root's `next`, over `ServerWays.next(on:in:)`), one for a server, a
  profile and a language. Where the server says a thing, the app works
  nothing of it out: "Continue watching" is the server's lines in the
  server's order (`BrowseModel.refreshContinuing`), the tile and the
  page of what was finished its titles (`refreshWatched`,
  `WatchedModel`), a title's button its word (`TitleModel`), and what
  follows an episode its answer (`NextEpisode`, asked while the episode
  plays).
- **The sentences are the app's**, in its language: a line is numbers
  and one word of why ("left", "next", "new", "first", "again"), and the
  phrasebook says "19 min left", "Next: S2 · E4", "New episode · S2 ·
  E1". A film that was watched to its end says under its button what a
  series does, that it was watched and plays from the beginning again.
- **Until the answer comes a page shows what the server said last, and
  an answer that fails changes nothing on it.** The home page is kept
  for as long as the app runs and keeps its row; what was finished is
  kept by `NextTogether` for its page, which is made anew each time. A
  film's button is this device's own place until the server has said,
  and the server's word from then on; a series' button waits for the
  server as it waits for the catalogue.
- **This device tells where its films stand before it asks**
  (`StandingsTogether.tellNow`): the answer is read from the places the
  server keeps, so a play that was just left is told first and asked
  about right after, not on a timer. The row is asked at every return
  to Home and when a play is left.
- **The device's own history says only what a line does not**: a name
  where the catalogue has none for a title (a line with neither is left
  out), and from where a play goes on, which is this device's copy of
  the place. An episode's own name is the catalogue's.
- **Which version plays, and when a play counts as finished, stay the
  device's**: the server reads "left" and "watched" as they were told.
- **A server with no catalogue says it from the files of its own
  folders**: the row and what was finished are its answers as any
  server's, with the episode that follows being the next there is a
  file of. Of a series its folders hold nothing of it says
  `NoCatalogue` to a title's Play and to what follows an episode, and
  a server whose ways have no such thing hands the app no
  `NextTogether`: there the pages draw nothing of a press. **The app works
  none of it out by itself**: it has no rule of its own for what
  follows an episode, what there is to go on with or what was
  finished. A series the server says nothing of has no button, and its
  page says the one sentence.
- **A poster says "new episode" where the server's row does**
  (`BrowseModel.hasNewEpisode`, `NextTogether.newAsLastSaid`): a series
  whose card to go on with says so has the tag on its poster wherever
  it is drawn, on every page, as the row was last said.

## The trailer in the large picture

A preview on the home page, its video fetched by the server.

- **Where it comes from.** The catalogue names a title's trailer by a
  YouTube id (`Title.trailer`; the rows carry it, a search result does
  not). The Apple TV cannot play that, so the server has it
  (`TrailerSource`):
  the server fetches the trailer once, keeps the file (720p H.264, no
  sound, 4 to 30 MB), and hands it out. The adapter only builds
  the file's address; nothing is asked until the trailer is played.
- **When it plays** (`TrailerModel`): 2.5 s after the title took the
  large picture (the focus rested; moving along a row asks for
  nothing). The page opens on what was being watched, so that title's
  trailer comes by itself. It plays once; when it ends the artwork is
  back until the focus has been somewhere else. The focus moving on
  stops it at once. **Nothing plays while a page is over the browse
  page** (a title's page, a play) or on another tab, and nothing is
  asked for then either, whatever the large picture comes to show
  (`TrailerModel.page(isOnScreen:)`). The page is told that a page is
  over the tabs (`isUnderAPage`, from `MainView`'s stack) and does
  not rely on being told that it disappeared: a launch that opens a
  play at once tells the page under it that it appeared, and nothing
  after, and that page once asked for its trailer under
  the play.
- **A title this Apple TV remembers** ("Continue watching", the list)
  was kept without its trailer's id: the catalogue is asked for it,
  after the same 2.5 s (its answers are kept on disk for 12 hours).
- **What plays it** (`TrailerPicture`): the system's player
  (`AVPlayer`), not the app's engine. A preview is one muted file read
  over HTTP; nothing of a play applies to it (no start gate, no stall
  count, no bytes kept on the device). It is drawn in the artwork's
  frame and under its fades (`Backdrop`'s `moving`), stays clear until
  its first frame is there, and never keeps the Apple TV awake.
- **The first time a trailer is asked for, the server fetches it**: 7 to
  12 s on a laptop's stand-in, during which the artwork
  stays. After that it starts as soon as the focus has rested.
- **So the server is told ahead** (`TrailerSource.prepare`):
  when a row comes onto the
  screen, which trailers its first six posters need
  (`BrowseModel.keepReady`: fetched there one after another, quietly);
  0.6 s after the focus came to rest on a title, that title's
  (`TrailerModel`, `glances`: before anything else that waits there,
  1.9 s before the trailer plays); and when a title's page opens, its
  own (`TitleModel.prepareTrailer`). The request names YouTube ids
  and nothing else, is not waited for, and cannot fail anything: a
  trailer that was not made ready is fetched when it is played. A
  title merely passed along a row has nothing asked of anybody.
- **A trailer that cannot be had is the artwork, and nothing is said**
  (the server answers 404: none named, removed from YouTube, the
  server's tool refused). The log says it: `trailer: tt… did not play;
  the artwork stays`.
- **Lines:** `home row "Popular films": 6 trailers asked to be kept
  ready`, `title tt0083658: its trailer asked to be made ready`,
  `trailer: tt2359704 asked for, after the focus rested on
  it`, `trailer: tt… played to its end`, `trailer: tt… stopped: the
  focus moved on` (or `the page is not on the screen`), `trailer: none
  named for tt…`. Never an address: `Trailer` prints as `trailer of
  tt…`, since its address may hold what opens the server.
- **Not there:** a setting to turn the trailers off; sound in the
  large picture; a trailer in the search. (A title's own page has a
  "Trailer" button: see "A title's page".)

## The languages

The app speaks English and Romanian, each language in files of its
own, and which one is changed in the settings.

- **Which one** (`LanguageModel`, `AppLanguage`): the first of the
  Apple TV's own languages that the app speaks, English where it
  speaks none of them, until somebody chooses one in the settings;
  then that one, on this Apple TV, whoever watches (`DefaultsLanguage`:
  `appLanguage` in the preferences). In the settings each language
  stands under its own name ("English", "Română"), the one spoken with
  a tick.
- **Where the words are** (`packages/apple-kit/Sources/Phrasebook`): a `Phrasebook`
  per language, made of one page per screen. A page is a protocol
  (`Pages/PlayerPhrases.swift`): a property for a fixed sentence, a
  function for one that holds a name or a number. Each language has a
  file per page (`English/EnglishPlayer.swift`,
  `Romanian/RomanianPlayer.swift`). **A sentence missing in one
  language does not compile.** A number goes into its sentence by that
  language's rules (`RomanianCount`: "19 filme", "20 de filme", "101
  filme"), a day and a decimal by its locale ("25 iunie 1982", "1,7
  GB"), and a file's tracks are named in it ("Subtitrare în engleză").
- **A page that names the device is told which** (`Device`:
  `Phrasebook.of(_:on:)`, which `LanguageModel` is given): "this Apple
  TV" here, "this Mac" in the app for one, "this iPhone" or "this
  iPad" in the app for those two. Each language says it in its own way
  (`EnglishDevice`, `RomanianDevice`: Romanian needs "acestui" beside
  "acest"), and what a hand does there with it: a press of a remote, a
  click, a tap. A sentence about what the Apple TV alone
  has (its own keyboard, its setting that matches the TV to a film)
  names it in so many words, and no other device's app shows it.
- **Who decides what is said** stays where it was: `PlainWords` still
  maps what the downloader waits on to a sentence, `VersionWords` a
  row to its line, `TrackWords` a track to its name; they take the
  sentence from the page they are given. A row of a browse page is a
  `ShelfHeading` (what is in it) until the phrasebook words it.
- **How it reaches a screen:** `Dependencies` gives every screen model
  `language.phrasebook` when it makes it; `RootView` puts the same
  into the environment for the views (`\.phrases`). **A change of the
  language makes the pages anew**, as a change of profile does (the
  language is part of `RootView`'s identity for them), and opens them
  on the settings, where it was changed: nothing on any page is left
  in the language before. The three models that outlive that
  (`ProfilesModel`, `ConnectionDetailsModel`, `SearchKeyboardModel`)
  ask for the phrasebook each time they say something (`Phrases`).
- **What is not translated, by design:** what the catalogue says (a
  title's name and story, a country, its awards), a file's own name
  for a track, a release's name, the downloader's own words in the
  connection's panel, an engine's exact reason under a failure (the
  small print), and **the log**, which is English for whoever
  reads it. A title's genres are the exception: the catalogue's
  "Action, Drama, Sci-Fi" is "Acțiune, Dramă, SF" (`RomanianGenres`),
  and a genre the book has no word for is shown as the catalogue has
  it.
- **The subtitles' languages do not follow it:** which subtitles are
  on by themselves is each profile's own choice in the settings, and
  English until it is made (`PreferredSubtitles`).
- **A new language** is a case of `AppLanguage`, a folder of pages and
  a line in `Phrasebook.of`. `PhrasebookTests` then holds it to the
  others: no sentence empty, none left in English but the words the
  two share.

## Menu at the tabs

Menu on the search, or on any other section of the tabs, goes to the
home page first and does not leave the app; Menu on the home page
leaves it.

`AppSection.menuLeadsTo`: the home page from every other section, and
out of the app from the home page alone. `MainView` gives the tabs a
handler for Menu on every section but the home page, where there is
none and the system leaves the app. A page keeps its own use of the
press, which comes first: a browse page below its first row goes back
to that row, the side bar closes, a page pushed over the tabs closes.
What was typed in the search stays for whoever comes back to it.

## The side bar

From the sixth or eighth row of the home page the tabs are that many
presses up. So where the tabs are not near, the same sections stand
at the left edge.

- **When it stands** (`BrowseModel.showsSideBar`): wherever the tabs
  do not, so one of the two is always on the screen. In the first row
  the tabs are one press up and there is no side bar; from the second
  row down the tabs are gone and the side bar is at the left edge, in
  the page's gutter: seven symbols, the page's own marked.
- **What is in it**: the app's sections in the tabs' order
  (`AppSection`: Search, Home, Series, Films, Anime, Settings, and who is
  watching, with their picture and name where there is more than one
  profile). The tabs are built from the same list.
- **How it is reached**: left from a row's first poster. It opens to
  the sections' names, over the page, with the focus on the page's own
  entry; up and down move through it.
- **What a press does** (`BrowseModel.sideBar(pressed:)`): the page's
  own entry goes back to the page's top (the first card of the first
  row, where the tabs are again: what Menu does there); any other
  opens that section. A page left this way is left at its top, so
  that somebody who comes back to it by the tabs finds them under the
  focus and not going away.
- **How it is left**: right or Menu, and the focus is back on the
  poster it came from, not on whichever is nearest (`BrowseView`
  remembers it).
- **Nothing in it has to be known**: it is on the screen before it is
  reached, and Menu further down the page still goes to the top as it
  did.
- **Lines:** `home: side bar: Series opened`, `films: side bar: Films,
  back to the page's top`.
- **Not there:** on the search's results, the list's page, a title's
  page or the settings (none of them hides the tabs for long, or has a
  way back that is one press); a side bar that stays open.

## The charts: the services' tiles, and their rows

What trends is shown per streaming service, not as one row of
everything: an overall "Trending" row and Netflix's weekly top ten
were tried and taken out again. On the home page tiles took the
rows' place, each with the service's wordmark as TMDB has it.

- **What a chart is** (`Chart`, Domain): a list somebody else keeps of
  what is watched now on one streaming service. Seven of them, in
  their order: Netflix, HBO Max, Disney+, Prime Video, Apple TV+,
  Paramount+ and SkyShowtime. The catalogue has none of this; the
  server makes the lists and the app asks
  for them by the `ChartSource` port (one request per
  list). A list also says where the service's wordmark is
  (`ChartTitles.logo`), where the server knows one.
- **On the home page the services are one row of tiles** under
  "Continue watching" (`ServiceRow`, `ServiceTileCard`; the row's
  type is `ServiceTile`, its card `BrowseCard.Row.services`): all
  seven fit the screen, so the row is never moved along to see what
  there is. How others do it was looked up first: Google TV and the
  Apple TV app keep one row of service tiles near the top, each
  opening a page of that service alone. A tile is the service's
  wordmark on a light ground (the marks are dark or in the brand's
  colour, drawn for a white page: HBO's black letters would vanish on
  the app's dark one); its name in type until the wordmark arrives
  and where the server handed none on; a wordmark drawn in white is
  drawn in black there, as a shape (`LogoInk.isTooLight`, the mirror
  of the rule for a title's logo). While the focus is on a tile the
  large preview is the service's: its name, "Trending series and
  films", the names of the first four titles there, and the first
  one's picture behind; no trailer plays behind a service.
- **A press opens the service's own page**, which is a browse page
  like the others (`BrowsePage.service`, `Route.service`): "Trending
  series on Netflix", then "Trending films on Netflix", fifty each,
  the preview following the focus. It stands over the tabs as a
  title's page does: no tabs and no side bar; Menu goes from its
  second row to its first card, and from there closes it, back onto
  the tile it was opened from.
- **The tiles are asked for once when the home page first shows**
  (`BrowseModel.loadServices`: the seven lists at once, which are the
  ones a service's page then opens from), and again at every return
  (`refreshServices`), never changed while the focus was last on a
  tile. A service whose list cannot be had, or holds nothing, has no
  tile: `home: 7 streaming service(s) as tiles, 7 with a logo`.
- **A list is never waited for twice.** Its answer is kept
  on disk (`CachingHTTPClient`): for an hour nothing is asked; past
  the hour and under a day the kept list is given at once and a newer
  one is fetched behind it, for whoever asks next; past a day it is
  waited for, and the old one stands in when the server cannot be
  reached. A row that is on a page is asked for again at every return
  to the page (`BrowseModel.refreshCharts`): from the disk, at once,
  and the row changes only where the list was made anew, never under
  the focus (the row of the last focused card waits for a later
  return): `series row "Netflix": made anew, 50 titles`.
- **Which rows** (`BrowseLayout`): Series and Films have a row for
  each service with that kind alone, then the catalogue's own rows;
  a service's page has its two; Anime has none; the home page lists
  none (its tiles and the rows of its own making are the model's). A
  chart's row is a `ShelfQuery` like any other (`Order.chart`), so the
  page loads, hides and logs it as it does the rest.
- **Under its tiles and the rows of its own making the home page has
  the rows the catalogue names** (what is trending this week), shown
  whether or not a service has a list.
- **A service's name is its own** in every language (`ServiceNames`,
  in the phrasebook).
- **Tests:** `ChartsTests` (Domain), `CachingHTTPClientTests`, the charts' tests in
  `BrowseModelTests`, `HomeRowsTests` (the tiles, a service's page),
  `LogoInkTests`; the remote's `ChartRowsTests` (skipped where the
  server keeps no charts). A remote test that has to know the home
  page finds its large preview by name (`browse.hero.home`).

## The server's own rows

An Ecran server brings rows to the home page (`RowSource`,
[asking.md](../../../docs/spec/asking.md), "Rows for the first screen"):
**its collection stands under "Continue watching"**, named in the app's
words, "My collection"; **a plugin's rows stand under "My List"**, by the
names their plugin gives them, before "Because you watched …". A server
that brings none (`ServerWays.rows` is nil) is asked for none.

- **A row names titles and holds no picture.** A card has the title's name
  and year on it until the catalogue's picture is there, and where there
  is none; the catalogue names some posters that do not exist.
- **The catalogue is asked for a title when its card comes onto the
  screen** (`BrowseModel.describe`), and for no other: a row may hold a
  hundred, and the catalogue answers one title at a time (1 KB for a
  film, up to 127 KB for a series, half a second each). Walked to its
  thirteenth card, a row of a hundred had asked for under twenty. Each is
  kept for half a day, as every answer of the catalogue's. A title it does
  not know keeps the name the server gave it.
- **The rows are asked for at every return to the page** and changed only
  where they differ, **never the row that had the focus last**
  (`RowsFromServer`). A server that cannot be asked takes nothing away,
  and neither does a plugin that did not answer (`partial`).
- A server that took this Apple TV back says so here, so it is found out
  as the app opens and not at the next press of Play.
- A title the server says has nothing to play is dimmed, as a chart's is.
  Its page does not know it, and Play asks the server.
- The Apple TV's home screen is left none of these rows: their titles have
  a picture only where their cards were on the screen.
- **Lines:** `home: the server's rows: "My collection" 2, "Out of
  copyright" 4`; `home: the server's rows could not be asked for: …`.

## Because you watched

Up to three rows, one for each of the titles finished last.

- **The rule** (`BecauseYouWatched`, Domain): for each of the three
  titles whoever is watching finished last (a film played to its
  credits, a series with an episode that was), newest first, a row of
  the titles like it: up to twelve, in the server's order, without
  those that have nothing to play, those the history already knows
  (watched, or begun and waiting in "Continue watching") and those a
  row above already shows. A row with fewer than four left is not
  shown. Jellyfin, looked up first, seeds such rows from the titles
  played last and shows up to five of eight.
- **Where they come from:** the port a title's own page asks
  (`RelatedSource`: made by the server from
  JustWatch when first asked, kept a week, with no search of its
  sources). Only
  its "titles like it" are taken; a film's collection is its page's.
- **When** (`BrowseModel.refreshBecause`): at every return to the home
  page where what was finished last has changed, since a play may
  have ended. The rows are replaced together and never while the
  focus was last in one of them. A title the server could not be
  asked about has no row this time and is asked about at the next
  return; one left by a launch argument with its id alone is named by
  the catalogue first.
- **They stand under the tiles and the list**, headed "Because you
  watched Friends" ("Pentru că ai vizionat Friends"), each a row like
  any other (`ShelfQuery(like:)`): the preview follows the focus, a
  poster opens its title's page, holding it offers the list.
- **In the log:** `home row "Because you watched Avengers: Endgame":
  11 titles`; `home: no "Because you watched" row: nothing was
  finished yet`.
- **The Apple TV's home screen**, with nothing to continue watching,
  shows the home page's first row of posters, which is now the first
  of these (or "Popular series" where there is none).
- **Tests:** `BecauseYouWatchedTests` (Domain), `HomeRowsTests`,
  `TopShelfRowTests`; the remote's `ChartRowsTests`.

## A title that is not here yet

About one title in twenty of the charts has nothing to play on the
server (3 of 60 when it was measured). Such a poster is kept, dimmed; its
page has "Tell me when it is here" in Play's place; and the household
is told that one came by a row that leads the home page.

- **Who knows.** The server looks for the charts'
  titles by itself, in idle hours, and
  marks in a list each title it found nothing of
  (`ChartTitles.notHere`). The app starts no search, and a title the
  server has not looked for yet is not marked.
- **In a chart's row** such a poster is drawn without colour and
  dimmed, with "Not here yet" across its foot (`ShelfRow.isNotHere`,
  `NotHereMark`); under the focus the large preview says the same
  (`BrowseModel.Preview.notHere`). Which posters are dimmed is the
  row's own (`BrowseModel.dimmed`) and changes with the row: at a
  return to the page, never under the focus.
- **On its page** the first button is "Tell me when it is here" (a
  bell), and neither Play nor Versions is drawn; under the buttons "Not
  here yet." A press and it reads "You will be told", with "Not here
  yet. When it is, it will be first on Home."; a second press takes
  the asking back. A series' episodes stay listed. The page knows from
  `MissingTitles` (what the charts last said, for as long as the app
  runs: a page is opened with its title alone) or because the title is
  still waited for (`TitleModel.notHere`).
- **What is waited for** is kept per profile on this Apple TV
  (`WaitList`, `DefaultsWaitList`: the titles themselves, the newest 50),
  and the server is told the titles' IMDb ids and nothing else
  (`ReleaseSource`), so that
  it goes on looking for them once they have left the charts. It is
  asked at a return to the home page, at most once in ten minutes for
  the same titles (`Arrivals`).
- **When one comes** it moves from the waited to the arrived, and the
  home page leads with a row of those, "Here now" ("Here now for Ana"
  with more than one profile; `BrowseCard.Row.arrived`), over "Continue
  watching". The title leaves the row once its page was opened
  (`TitleModel.loadIfNeeded`); the focus goes to the row under it.
- **A list kept on the disk does not outvote the server.** The lists
  are kept for an hour and given for a day; one read after a title came
  would still mark it. So when the server says a title came, the kept
  lists are asked for anew (`ChartSource.renew`,
  `CachingHTTPClient.outdate`: every kept answer is waited for again,
  across launches too), and for the rest of the run the title is not
  dimmed by a list read before (`MissingTitles.hasCome`). Without it
  the title under "Here now" had "Tell me when it is here" on its page
  at the next launch (seen in the simulator).
- **An older server** marks nothing and has no waiting route: no poster
  is dimmed, and nothing can be waited for.
- **Lines:** `home row "Netflix": 100 titles, 3 not here yet`, `home
  row "Netflix": made anew, 100 titles, 2 not here yet`, `title
  tt0204714: waited for (1 waited for)`, `title tt0204714: no longer
  waited for (0 waited for)`, `waiting: here now: tt0204714 (0 still
  waited for)`, `waiting: the server could not be asked about 1
  title(s) waited for`, `home: 1 here now`, `title tt0204714: it came
  and its page was opened`.
- **Tests:** `ArrivalsTests` and `MissingTitlesTests`, the tests of
  the dimmed row and of the "Here now" row in `BrowseModelTests`, of
  the page in `TitleModelTests`, `DefaultsWaitListTests`,
  `outdate` in
  `CachingHTTPClientTests`; the remote's `NotHereTests`, which needs
  a stand-in server that marks a title so and is skipped
  against any other.
- **Not built:** a waited title's own page of all that is waited for
  (the asking is taken back on the title's page); a mark on a poster
  outside the charts' rows (My List, the search, the catalogue's own
  rows); for a series, whether the episode somebody is at is there
  (the server asks of the series as a whole).


## A new episode

A series somebody follows gets a new episode, and the household is
told so where it goes on watching.

- **Which episode is new is the server's to say** (a line of its row
  to go on with that says `new`: the episode after the one finished
  last, first shown after the day that one was finished). The app
  finds none of it out by itself, and asks no server whether there is
  something to play of an episode.
- **On the home page** the card is where the server's row has it,
  which leads with what is new; it says "New episode" in its corner
  (`NewEpisodeTag`) and under the series' name where it is
  ("S6 · E13"); the large preview says "New episode · S6 · E13". One
  press plays it.
- **On a poster** of the series, wherever it is drawn (the list, a
  service's row, the search, a title's own rows, the page of the whole
  list), the same words in its corner (`ShelfRow`, `MyListPage`;
  `Dependencies.hasNewEpisode`, which reads
  `BrowseModel.hasNewEpisode`): the series whose card to go on with
  says so, as the row was last said. A series on the list that nobody
  played has no card, and so no mark.
- **Tests:** `NextTogetherTests` (the row's line and the poster's
  mark); the
  remote's `NewEpisodeTests`, which puts a history and a list in place
  by launch arguments (`-watchHistory '<hex>' -myList '<hex>'`, read
  from the argument domain as data and never written) and wants a
  server that has the episode its history waits for: a stand-in, or
  a real server that has found it.
- **Not done:** the series' own page does not mark the new episode in
  its list; a series in the middle of an episode is not followed until
  that episode is finished; nothing is told while the app is closed
  (whether the Apple TV's own home screen should is still open).

## The Apple TV's home screen

With the app's icon in the Apple TV's top row and the focus on it, the
upper half of the Apple TV's own home screen (tvOS's "Top Shelf") shows
what there is to go on watching, and one press on a card there starts
that play.

- **What stands there.** The app's own "Continue watching" row: the
  same cards in the same order (a new episode first), the first eight,
  wide, each with the episode's own picture and a line for how far it
  was played; the card under the focus says what the app's card says
  ("Friends · S10 · E12 · 20 min left", "JoJo's Bizarre Adventure · New
  episode · S6 · E13"). Two fill the screen; the rest is reached by
  moving right. The heading is the app's row's, in the app's language,
  and with more than one profile it says whose ("Continue watching for
  Ana"): the home screen is the same for everybody, and the row is
  that of whoever watched last.
- **With nothing to go on with** (a cleared history): the home page's
  first row of posters in its place, as ten posters under its heading
  ("Because you watched Friends", or "Popular series" where nothing was
  finished), without the titles that have nothing to play.
  With no row at all, nothing: the home screen shows the app's plain
  picture, as it does before the app was ever opened.
- **A press.** On a card of what is being watched, the centre and the
  remote's Play button do the same: the app opens straight into the
  play, resumed where it stopped, and Menu from the player leads to the
  app's home page, as from the app's own row. On a poster of the
  charts both open the title's page. The play, or the page, takes the
  place of whatever stood over the tabs; a play of the same thing left
  paused there is started again rather than shown paused.
- **How it gets there.** tvOS runs the Top Shelf as an extension apart
  from the app (the target `TopShelf`: `ContentProvider`, and
  `ShelfContent`, which puts the row into tvOS's shapes). It asks
  nobody anything (no server, no catalogue) and writes no
  word of its own: it reads the row the app left in the preferences
  the two share (an App Group, `group.live.ecran.app`, or the
  builder's own where the build has another prefix: "Build and test";
  `TopShelfStore`, `GroupTopShelf`). The home page leaves the row each
  time it is made (`BrowseModel`, `TopShelfRow`): when "Continue
  watching" was read, when the first row's titles came, and **when the
  app is left** (`WhenTheAppIsLeft`: the history is read again a
  moment after tvOS says so, since a play left by the TV button moved
  it). tvOS is told only when the row differs
  (`TVTopShelfContentProvider.topShelfContentDidChange()`), and asks
  again by itself every few minutes. The pictures are fetched by tvOS
  from the catalogue's picture host, as the app's own pages do.
- **The address a card opens** (`AppLink`, `OpenedLink`):
  `ecran://play/series/tt2359704:6:5`, `…/play/movie/tt0083658`,
  `…/title/series/tt2359704`. It names an id and nothing else; the app
  gives the title its name and pictures from the history or the list
  of whoever is watching. Anything that is not exactly one of the
  three shapes opens nothing.
- **Signing.** The simulator takes the App Group as it is. A build for
  an Apple TV needs a provisioning profile that names the group, which
  the wildcard team profile cannot; Xcode makes one by itself once an
  Apple account is signed in (Xcode > Settings > Accounts), and then
  `Config/Local.xcconfig` says `APP_GROUP_ENTITLEMENTS =
  Config/AppGroup.entitlements`. **Until then a build for the device
  goes without the group**: it is signed and installed as before, the
  app says so in its log once (`top shelf: this build was signed
  without the group …`), and the home screen shows the plain picture.
- **The log:** `top shelf: 6 to continue watching left for the Apple
  TV's home screen`; `top shelf: 10 of "Popular series", with
  nothing to continue watching left …`; `top shelf: the app was
  left; what there is to continue watching is read again`; `link: play
  tt2359704 S6 · E12, asked for from outside the app`; `link: the page
  of tt…`.
- **Not done:** the row is as old as the app's last visit to its home
  page or its last leaving (a new episode that came since is not there
  until the app was opened); the card of a title with a long name has
  it cut under a poster; no row of "My List"; the Top Shelf's
  full-screen carousel is not used. **The target is of the common
  extension type** (`app-extension`), not tvOS's own
  (`tv-app-extension`): that one starts at TVServices' main routine,
  which in tvOS 27 returns at once, and the home screen then gets
  nothing (seen in the simulator).
- **Tests:** `AppLinkTests`, `GroupTopShelfTests`, `TopShelfRowTests`,
  `OpenedLinkTests` in the package; the remote's `TopShelfTests` in
  the simulator (the home screen tells a test nothing of what it
  draws: its pictures show it, and where a press leads proves it).

## The TV follows the file

A film is made at 24 pictures a second (23.976 in most files) and a
European series at 25; a TV set left at 60 shows them with a small
stutter every few pictures. For a play, the app asks the Apple TV to
show the file at the file's own rate, and gives the set back when the
play is over.

- **What the household sees.** Nothing to press. While a play gets
  ready (the title's artwork, "Starting in about …"), the screen goes
  dark for a second or two once, as the set changes its mode, and the
  play then begins as it always did. Back on the app's pages the set
  goes dark once more as it returns. Between two episodes at the same
  rate it does not.
- **Whose setting it is.** The Apple TV's: Settings > Video and Audio
  > Match Content. tvOS switches the set only where that is on, and
  chooses the mode itself (25 is shown at 50). **Where it is off**,
  the app's Settings say so under the app's name, in a sentence with
  where to change it ("The TV's picture"); the app cannot change it.
- **What is asked, and when** (`DisplayRequest`, `DisplayRate`,
  `PlayerModel.follow`). The engine says what a file's picture is
  with the first picture it decodes (`EngineEvent.video`: mpv's
  `container-fps` and `video-params`). The rate asked for is the
  nearest of 23.976, 24, 25, 29.97, 30, 48, 50, 59.94 and 60, where
  the file's is within a hundredth of it (23.976 is never made 24);
  any other rate, or none, asks nothing. **The start gate stays shut
  until the set has answered**: the first picture stands still under
  it anyway, so the dark seconds cost a play nothing it would have
  shown. A set is never switched under a picture that plays: a play
  whose gate was already open asks nothing.
- **The range is not followed yet.** The player draws every picture
  in the standard range (an HDR file is brought down to it by mpv), so
  the standard range is what is asked for, whatever the file's. Every
  file it has played so far was in the standard range.
- **The adapter** (`tvOS/Engine/SystemDisplay.swift`, over tvOS's
  `AVDisplayManager`; one for the app). It waits for tvOS to say the
  switch began (half a second; none: the set shows that already, or
  has no such mode), then that it is over (eight seconds at most),
  then a moment, and answers. It remembers what was asked: the same
  again is no switch. After a play that another follows it leaves the
  set as it is for 4 s; after any other it gives it back half a second
  after the engine was told to stop.
- **A trailer never asks**: it would darken a browse page for a clip.
- **In the log:** `play: picture: 1920 × 804, 23.976 a second,
  standard range`; `play: display: the TV was asked for 23.976 Hz in
  the standard range and switched in 2.1 s` (or `began no switch: it
  shows that already, or has no such mode`; `stays at …, as the play
  before left it`; `its switch was not over after 8.0 s; the play goes
  on`; `not asked: the Apple TV is set not to match the TV to what
  plays (…); tvOS said so through the key window, of 1 window(s) in 1
  scene(s)`; `not asked: the app has no window to ask the Apple TV
  through (…)`; `not asked: the picture was already playing …`); and
  in a play's `summary:` line, `TV at 23.976 Hz (switched in 2.1 s)`.
- **Asked at the press where the app remembers the file.** The first
  switch came as three dark seconds in the middle of the loading
  screen and put the start at 6.1 s; so the set is asked earlier, and
  the loading screen says what the dark is.
  Every play leaves what its file was (`PictureMemory`,
  `DefaultsPictureMemory`: the rate and the release, by the film's or
  the series' id, for the device). The next play of **the same
  release**, or of **another episode of the series**, asks the set at
  the press of Play (`DisplayRequest(remembered:for:)`,
  `PlayerModel.askAhead`), so the set is dark while the file is being
  fetched anyway. **The file is not opened meanwhile**: the engine is
  told to hold it (`PlaybackEngine.holdPicture`, `openPicture`; in
  `MPVEngine` the download goes on and mpv's `loadfile` waits), so
  nothing is drawn into a set that is switching. Another release of a
  film is not guessed at (it may be made at another rate): its file is
  waited for, as a title never played is. Where the file then says
  something else than was remembered, the set is asked again and the
  log says so.
- **The loading screen says it** (`PlayerPhrases.matchingTheTV`):
  "Matching the TV to this film…" ("… this episode…"; in Romanian
  too) from the asking until the set has answered, in place of the
  screen's other sentences: just before the dark, and still there
  when the picture is back.
- **In the log:** `play: display: the TV is asked for 23.976 Hz ahead
  of the file, which is what this release was when it played before;
  the file is not opened until the TV has answered`; `play: the file
  is not opened while the TV switches`; `play: the TV has answered:
  mpv opens the file`; `play: display: the file is 23.976 a second,
  not the 25 asked for ahead`.
- **Off, or nobody to ask**: tvOS's word is read from a
  window of the app, so "not asked" has two causes that are mended in
  different places, and the port tells them apart
  (`DisplayStanding`: allowed, off, no screen; with how many windows
  there were and which one was asked through). The first play on an
  Apple TV said the setting was off, and it was: both switches were
  turned on after it. The sentence in Settings stands only where
  tvOS itself says the setting is off.
- **Seen on the Apple TV** (a film played from its page, with
  somebody at the remote): `the TV was asked for
  23.976 Hz in the standard range and switched in 3.1 s`, the first
  frame at 2.0 s held under the gate, playing at 6.1 s; on the set,
  dark for about three seconds, then a clean start, and smoother
  movement. A simulator has no set to switch, so what is asked at the
  press is again first seen on the TV. Another player on
  the same drawing path (MoltenVK) reports a crash where a frame is
  drawn during a switch; here either the engine is paused on its
  first frame under the gate, or the file is not opened at all, while
  the set switches, and the engine is stopped before the set is given
  back. **A crash, a frozen picture or a play that never starts is
  still the first thing to look for.**
- **Asked at the press, seen on the Apple TV** (a film taken up at
  3:02 by a launch from a Mac, with somebody at the TV): `the TV is
  asked for 23.976 Hz ahead of the file`, `the file is not opened
  while the TV switches`, `switched in 3.1 s`, `the TV has answered:
  mpv opens the file`, file loaded at
  3.8 s, first frame at 8.1 s, playing at 10.1 s; on the set, the
  loading screen, one or two dark seconds, the loading screen again
  for longer, then the film. No crash. **It saved no time there**: a
  launch removes the copy kept on the Apple TV, a play taken up in the
  middle with nothing kept takes about 9 s without any matching
  (9.1 s when it was measured), and during the dark seconds the download
  fetched the file's first 16 MB, which such a play does not read (it
  needs the index at the file's end and the place it is taken up
  from, and learns of both only when the file is opened). **Not seen
  yet:** a second play without a restart, where the copy is still on
  the Apple TV and the film should start about 4 s after the press.
  **Built since** ("What a file's last play read is fetched
  first"): the dark seconds are used to fetch the index and the place
  a play is taken up from. **The second start on the TV** (after
  an install, taken up at 57:32): dark at the press for 3.1 s,
  then 13 s on one 27 MB stretch at the place it was taken up from,
  which came at 18 Mbit/s over a link that gave 120 to 190 seconds
  later; playing at 23.1 s. The server's disk read that stretch in
  10 ms and the server was downloading nothing; whether the link or
  the app was slow is not known, and the server's line now says how
  long it stood with bytes the client had not taken (`clientwait`).
- **The set stays at the film's rate while the app's pages show.**
  Given back after every play, the set showed two or three dark
  seconds before the page a play was left for. A play that is left
  now changes nothing on
  the set (`SystemDisplay.release`), so its page is there at once,
  and a play of the same rate begun after it has no dark either
  (`asItWas`); the pages move at the film's rate meanwhile. Leaving
  the app for the Apple TV's home screen still has the dark, once:
  tvOS shows its home screen in its own mode. The app drops its wish
  then where no play waits in it paused (`appWasLeft`, from
  `whenTheAppIsLeft`), so that the app opened again later shows its
  pages without a switch. Before this the set was given back half a
  second after every play (four seconds where another followed).
  **Not seen yet on the TV.**
- **Off until somebody turns it on.** The dark screen, when a play
  starts and when the app is left, is not to everybody's liking, so
  the matching is for those who choose it. Settings has "The TV's
  frame rate, on this Apple TV" with what each choice costs ("Not
  matched: no dark screen when a film starts. Movement in a film may
  stutter slightly." / "Matched to each film: movement is even. The
  TV goes dark for about three seconds when a film starts and when
  you leave the app.") and one button ("Match the TV to each film" /
  "Do not match the TV"), in Romanian too. `TVMatchingStore`
  (`DefaultsTVMatching`, `matchTheTV` in the preferences, for the
  device; `-matchTheTV 1` for one run), `TVMatchingModel`, and
  `ChosenDisplay`, the display a play is given: where nobody chose,
  nothing is ever asked of the set (`DisplayStanding.Permission
  .notChosen`, `DisplayAnswer.notChosen`; the log's `display: not
  asked: the app is set not to match the TV to what plays (its
  Settings > The TV's frame rate)`), neither at the press nor at the
  first picture, and no play waits for a set. Turned off while the
  set is still at a film's rate, the set is given back at once
  (`SystemDisplay.giveBack`). The sentence about the Apple TV's own
  Match Content is shown only where the app's setting is on. What a
  file's last play read is fetched first either way.
  Tests: `TVMatchingModelTests`, `DefaultsTVMatchingTests`, one in
  `PlayerDisplayTests`, the remote's `TVMatchingTests`.
- **A launch from a Mac may never reach the screen** (seen once):
  the app's process started, played ten seconds in
  the background (`ao/audiounit: unable to initialize audio unit`,
  `VK_ERROR_DEVICE_LOST`, the set "began no switch") and was
  suspended, with the Apple TV's home screen on the set and no crash
  report. A screenshot after a launch tells; that process is ended
  before the next launch.

## What a file's last play read is fetched first

Two starts on the TV with the set asked at the press took 10.1 s and
23.1 s, each a film taken up in the middle after the app was
restarted: dark for three seconds, then the loading screen for longer
than usual, then the film. This is the app's mend of it; the server's
is its `clientwait`.

- **What the household gets.** A film or an episode taken up where it
  was left, after the app was restarted (most evenings' first play),
  starts sooner: the seconds in which the TV switches are used to
  fetch what the play reads first.
- **Measured before it.** With the set asked at the press the file is
  not opened while the set switches, and the download spent
  those 3.1 s on the file's first 16 to 35 MB. A play taken up in the
  middle reads a few hundred kB of the head, then the index at the
  file's end, then the place it is taken up from (first the picture's
  keyframe, then 9 to 14 s of film before it, for the subtitles on the
  screen at that moment): three places it learns of one after another,
  each a new request, once the file is open. 10 to 12 s to the first
  minute of a film, 3 of them dark.
- **The rule** (`FilePlaces`, in Domain): a file's index is where an
  opening first waits in the file's last twentieth
  (`openingWanted`); the place kept for the moment a play is left at
  is where the player was reading 20 s of film before it
  (`ReadingTrail`, the last minute of the player's reading: the end of
  what it had taken in, and the byte it had read up to), which is a
  few megabytes before what a play taken up there first reads; a
  trail that does not go back that far is carried back at its own
  rate. `first(startingAt:)` says what to fetch: the index, then that
  place where the play begins within five minutes of it. It is a
  guess about the next reads, not a rule for them.
- **The memory** (`PlaceMemory`, `DefaultsPlaceMemory`: the app's
  preferences under `filePlaces`, 300 files, for the device), by the
  file (`FileKey.name`: what it plays, its release, its file's name),
  with the file's size, since a file of another size is another file.
- **The download** (`Downloader.fetchFirst`, in Playback): after the
  head (512 kB), from each place on, in order, each a stretch that
  runs to the next local byte; the first read that waits somewhere
  ends it, as does the player settling where it plays (the engine
  says so at the first picture, `readerMoved`), and the order is the
  reader's again. `onWanted` tells the engine where a read waited.
- **The engine** (`MPVEngine`) looks the file up when it opens it,
  hands the places to the download before its first request, notes
  the index and the trail while it plays, and writes them every ten
  seconds of the play, at a pause and when it stops (a play is not
  always left through its end: the first try on the TV left the app
  by the TV button and closed it, and nothing had been remembered). With or without a TV to switch: without one the player opens
  at once and its own reads lead.
- **Seen in the 1080p simulator against a real server** (a film of
  17.3 GB, with `-pretendTVSwitch 3.1`, a play of 80 s left and taken
  up again at 25:20): three requests (the head, the index, the
  place), no read that waited, the file loaded 55 ms after the set
  answered (0.7 s before), the first picture at 4.5 s, playing at
  6.0 s; the run before it, with a place guessed 15 MB too early
  from a play of 19 s, 9.0 s. The place from a long play was 6.7 MB
  before what the next play first read.
- **Lines:** `places: this file was read here before: its index is at
  byte 17255043547, and it is taken up near where it was left;
  fetched ahead of its opening`; `dl: ahead of the reader: after the
  file's head, from byte 17255043547, then from byte 3073417481, as
  this file's last play read it`; `dl: open #2 bytes
  17255043547–17255239607 (the head is local: next, what this file's
  last play read first)`; `dl: nothing is fetched ahead of the
  reader: the file is … bytes, the one remembered was …`.
- **Tests:** `FilePlacesTests` (8), `DefaultsPlaceMemoryTests` (2),
  three in `DownloaderBadlinkTests` (the order of the requests and no
  read that waits; a file of another size; a read elsewhere comes
  first).
- **Not seen:** on the Apple TV, with a real switch. **Not there:** a
  play from the start (the index alone is fetched ahead, the head
  goes on by itself), another release, a file kept on the Apple TV
  (it has its bytes).
- **On the Apple TV with the set not asked: it saved nothing.** With
  no switch to wait for, the player opens at once and its own reads
  lead all the way: first picture at 6.2 s, playing at 8.1 s. What
  was left of that wait is in the next section.

## A quicker start on a fast link

The start gate's rule was 20 s of film ahead, always. That start's
numbers changed it.

- **What the household gets.** A film or an episode plays about two
  seconds sooner after the press, on a fast home link: as
  soon as its first picture is there, where a few seconds of it are
  ahead and it arrives several times faster than it plays. A file
  that is on the Apple TV already plays with its first picture, not
  up to a second after it.
- **Measured before it.** The 8.1 s of that start: five requests one
  after another, 0.3 s each before a byte comes; 26 MB the player
  reads behind the place it resumes at (2.4 s); 1.6 s to the first
  picture; then 1.8 s of gate, waiting for 20 s of film on a link
  that brings nine seconds of film every second. Three starts from
  the copy kept on the Apple TV: first picture at 0.2 to 1.1 s,
  playing at 1.1 s each time, because the gate was looked at once a
  second.
- **The rule** (`StartGate`): open at 20 s ahead, or when the whole
  file is here, as before; and, with the first picture on the screen,
  at `quickSeconds` (5 s) ahead where the film arrives `quickRate`
  (4) times as fast as it plays or faster. How fast it arrives is a
  fact of the engine's (`EngineSample.arriving`: what the link
  delivered in the last second over the file's average bitrate,
  `Ahead.arriving`). A slow link, a file the server still waits on the
  sources for, a rate nobody knows: the 20 s stay the rule.
- **Looked at between the seconds.** While the first picture is held,
  the engine says what is local four times a second
  (`EngineEvent.glance`, `MPVEngine.startGlances`: until the play is
  let go, a minute at most), and the model asks the gate with each
  (`PlayerModel.glanced`). No second passes with one: nothing is
  counted down, nothing is written to the log.
- **The log:** `start gate open after 5.3 s: 5.6 s ahead, and the
  film arrives 5 times as fast as it plays`.
- **Seen in the 1080p simulator against a real server:** a film of
  17.3 GB taken up in the middle after a restart, playing at 5.3 s
  and 5.5 s (first picture at 5.0 and 4.9 s), no stall, 283 s ahead
  half a minute later; a sitcom's episode playing at 2.8 s. **Not
  seen:** on the Apple TV.
- **Not touched:** the requests one after another (the download keeps
  to one connection) and the read behind the resume point, which are
  what is left of a start's wait now.
- **Tests:** four in `StartGateTests`, two in `AheadTests`, two in
  `PlayerModelTests`.

## Are you still watching?

- **What the household gets.** Where somebody turned it on in
  Settings ("Long sittings, on this Apple TV"): after three episodes
  and an hour and a half with nobody touching the remote, the next
  episode does not start by itself. The credits play to their end,
  and the screen asks "Are you still watching?", with the next
  episode's picture and name, "Continue" under the focus and "Stop"
  beside it. "Continue" plays the next episode at once (it was kept
  ready as always) and the count begins again; "Stop" and Menu leave
  the player for the page it was opened from. With no answer nothing
  happens: the Apple TV goes to sleep by its own timer, the episode
  counts as watched, and the next one is what "Continue watching"
  offers. Off until somebody turns it on.
- **The rule is Netflix's on a TV set** (looked up before it was
  built: Netflix 3 episodes and 90 minutes, Jellyfin 3 episodes or 90
  minutes and off by default, Plex 2 hours since the last press):
  both have to hold. Friends, at 22 minutes, is asked about after the
  fifth episode in a row; an hour-long series after the third.
- **Any press counts** (`PlayerModel.touched`): pause, an arrow, a
  hold, the centre, Menu, a button of the bar, the panel, a command
  from the system (the TV's own remote, a phone). The volume is the
  TV's and the app never hears it.
- **Measured before it.** The app's log of three days on an Apple
  TV: six sittings of two to five episodes, never more than two in a
  row that went on by themselves with no press between, 44 minutes
  the longest stretch without one. The rule would not have asked
  once.
- **How it is built.** `Domain/Sitting` is the rule (how many
  episodes went on by themselves since the last press, and when that
  press was; `Rule`, 3 and 90 minutes). Each episode has a player of
  its own, so the sitting is kept between them by
  `Presentation/Player/SittingKeeper`, one for the app, in memory: a
  play of the episode the last one went on to by itself goes on with
  the sitting, a play of anything else begins one. `PlayerModel`
  tells it of every press and of every episode that starts by itself
  (`goOn(byItself:)`); where the rule holds, nothing counts down in
  the credits (the corner's offer stays, with no seconds, and a press
  on it still starts the next episode) and the end of the file asks
  (`PlayerScreen.question`). The focus between the two buttons is
  the model's, as in the bar: left and right move it, the centre and
  play/pause take the button it is on. The view is
  `Features/Player/StillWatchingView`. The setting: the port
  `StillWatchingStore`, `DefaultsStillWatching` (`askIfStillWatching`
  in the preferences, for the device), `StillWatchingModel`, its row
  in `SettingsView`, the words in both languages.
- **The log:** `sitting: it goes on, 2 episode(s) went on by
  themselves, 90 min since the last press`; `still watching: … the
  next episode does not start by itself`; `still watching? asked at
  the end of the file: Friends · S10 · E4 waits for the answer`;
  `remote: Continue, at the question`; `remote: Stop, at the
  question: the sitting ends here`; `settings: after a long sitting
  the app asks whether anybody is still watching`.
- **Seen in the 1080p simulator** by the remote's `StillWatchingTests`
  (the row in Settings turned on and off; an episode from a real
  server played to its end with `-askIfStillWatching 1
  -stillWatchingAfter 1:0`: the question, the focus on "Continue",
  right to "Stop", left back, "Stop" leaving for the series' page).
  **Not seen:** on the Apple TV; a real sitting of three episodes;
  "Continue" pressed by a remote (the package's tests press it).
- **Tests:** `SittingTests` (4), `SittingKeeperTests` (5),
  `StillWatchingModelTests` (2), `DefaultsStillWatchingTests` (1),
  `PlayerStillWatchingTests` (10).
- **Found on the way, and mended:** a jump that lands in a
  file's last seconds (seen at 29:17 of 29:19 and at 2:21:14 of
  2:21:18) is played out and ends in the player's own pause on its
  last frame, and the engine never says that the file ended
  (`eof-reached` stays false; a jump past the end does say it).
  Neither the seconds to the next episode, nor the question, nor the
  next film's card came. Now the model takes that pause for the end
  (`PlayerModel.pausedItselfAtTheEnd`: a pause nobody asked for,
  within `StallCounter.endIsWithin` of the file's length, with no end
  named yet; the log's `the player paused itself at the file's end
  and named no end of file: this is the end`). An end the player
  names after it is not a second end; and since a player that never
  named the end will not name its being over, a position a second or
  more back from there is what says so (`endToldByPauseAt`). The
  engine writes `mpv: eof-reached=yes/no` whenever the player says
  it. Tests: five in `PlayerModelTests` and `PlayerNextFilmTests`.

## A film left on another device, through the server

**What the household sees.** A film left on another device of the home
is under "Continue watching" here, at the minute it stopped, and an
episode finished there is finished here. A card taken off "Continue
watching" here goes from the other devices too. Nothing is signed in
to: it is so wherever the server keeps where its people's films stand
(an Ecran server does; a server that keeps no such thing hands the app
no way to it, and each device then has its own history, as before).

- **This Apple TV's own history is what its pages read, and a play
  never waits for the server** (`StandingsTogether`, over the port
  `StandingKeeping`). The pages and the player are handed the history
  through it (`told`): what they record or take out is so here at once,
  and told behind it.
- **While a film plays the server is told every 30 s, and at once when
  the play stands**: paused, the app left, the player closed. The
  history itself is written every 10 s, as before.
- **What could not be told is told at the next chance, by one rule**:
  everything in the history that is newer than what was told last, the
  oldest first, 20 at once. So what this Apple TV knew before the
  server did goes up once (its newest 200 a profile), and a play made
  without the server is told when the server is back. A server that
  takes no more for now (a guest's tells are counted) loses nothing.
- **The server is asked what changed**, by the mark it handed over:
  when the home page opens, when the app is in front again, and every
  60 s while the home page shows. No connection is held open. A look
  where nothing changed is one small answer.
- **What it says is judged as a play on another device is**
  (`ElsewhereRule`, the rule Trakt's plays are judged by): what this
  Apple TV knows as lately or later stands, a place too early to matter
  leaves nothing, and an episode the catalogue does not list is not
  kept. **The server keeps an id and no name**: the catalogue is asked
  what the title is, and a title it could not be asked about is asked
  for again at the next look.
- **Only "forgotten" takes something out here.** A place that is merely
  not in an answer says nothing, so a server whose records were put
  back from an older copy takes nothing away. Such a server does not
  know this Apple TV's mark: it answers with everything, and is told
  everything this Apple TV has again; the later of the two stands at
  both.
- **This Apple TV says how long ago, never a moment**, and reads how
  long ago into its own clock: a clock that is wrong puts no place
  before another's.
- **Whether a play is far enough in to matter, and whether it is
  finished, is this Apple TV's to say** (`ResumePoint`): it knows where
  the file's credits begin. The server judges neither.
- **Clearing the history in the settings tells the server each title as
  taken out**: it goes from the profile's other devices too. Where the
  server keeps the history of the profile's plays, every line of it
  goes with them, and the question says so.
- **A play says that it is this Apple TV's own** (`Standing.here`):
  what the player records, and nothing else. The server makes a line of
  its history of the profile of that. What this Apple TV knew before it
  met the server, what the server told it, and what it read from Trakt
  are told as places and say no such thing: none was a play here. A play
  whose word could not be told is kept as untold with what was told
  (`StandingTelling.played`), so that it is still a play when the app
  is opened again.
- **A guest is told what is kept**: the sentence over the page
  (`ProfilesModel.tellsAGuest`) says the profiles' names, what each
  watched and where it stopped, that the owner's pages show the names
  and how many titles and never which, and that the server's files hold
  them unencrypted. A guest who read the earlier sentence reads this
  one once.
- It stands beside Trakt, and needs none: a play is told to both where
  a profile is signed in to Trakt (`PlayTellings`).

## The history, as the server keeps it

**What the household sees.** A tile "History" on the home page, after
"Watched": behind it, what whoever is watching played, a line a play,
by day and the newest first, each with how far it went ("Watched", "To
31:07 of 45:00"), its hour, and the device it was on ("On this Apple
TV", "On A Mac"). It is there wherever the server keeps the plays of
its people (an Ecran server does; a server that keeps none hands the
app no way to it, and the home page has no such tile).

- **The server keeps the list, and this Apple TV none of it**
  (`HistoryModel`, over the port `HistoryKeeping`): the page asks when
  it appears and at every return to it, the 50 newest lines first, and
  "Earlier plays" under the last line asks for the ones before. So a
  play somebody forgot on another device is not listed here, and
  nothing has to be remembered as forgotten.
- **The server keeps an id and no name**: the catalogue is asked what
  each title is, six at a time. A title it could not be asked about is
  a line all the same ("A title that could not be looked up"), to be
  forgotten or looked at later.
- **A day is where this Apple TV is**: "Today", "Yesterday", then the
  day by its name, with its year once it is another year's. The server
  says how long ago a play began, and this Apple TV reads that into its
  own clock.
- **A press on a line opens its title's page.**
- **Every way to forget is a button under the focus**: "Forget" beside
  each line, a press to the right of it, takes that one play out of the
  history on every device; "Forget all" at the page's head asks once
  more and takes every line. Where the film stands is another thing and
  stays: a card of "Continue watching" is taken off there. Nothing is
  held, and nothing is behind a long press.
- **What the server did not take is said beside the page's name**, and
  nothing is taken out here: a guest's forgetting is counted by the
  server with their tells, and past the count the page says to try
  again shortly.
- **A device that is no longer paired is said to be so**: the server
  keeps nothing of it to name.
- **A guest is told** in the same sentence as before, which now says
  the list of plays too, when and on which of their devices
  (`ProfileTelling.sentence`, the third).

The tile is the home page's own (`BrowseModel.hasHistoryTile`,
`focusHistoryTile`): under the focus, the large preview says the page's
name and what it holds, over the picture that was there.

**Shown by nobody on an Apple TV**: the page and the tile are built for
the simulator and compiled; the remote's tests have no part for them
yet.

## History on other devices, through Trakt

Looked at first: the app's history, which is written in one place
(`PlayerModel.keepProgress`), Trakt's own contract (developer.trakt.tv
and the `trakt/trakt-api` repository), and how Infuse, Jellyfin, Kodi,
PlexTraktSync and Stremio use it.

**What the household sees.** In the settings, under the intros, a row
"History on other devices, through Trakt" (with the viewer's name
where there is more than one profile): what stands, and one button.
"Sign in to Trakt" opens a page with **a code, where to enter it, and
the same as a QR picture**; nothing is typed on the Apple TV. Once
somebody entered the code on a phone the row says "Signed in as …" and
its button signs out. From then on, for that profile only:

- **Trakt is told what plays here**: that a film or an episode plays,
  where it was paused or left, and that it was finished.
- **What was finished on another device shows here** (the tile
  "Watched", a series' episodes, "Next" in a collection's row), and
  **a place left on another device is under "Continue watching"**.

**The rules:**

- **One account per profile, or none.** A profile that is not signed
  in tells nothing and reads nothing. The account is in the Keychain
  (it is a credential), one item per profile, and goes with its
  profile. Signing out leaves this Apple TV's history as it is.
- **Straight from the app.** The server is told nothing of it;
  nothing of it is a route or a deploy.
- **What counts as finished is this app's rule, not Trakt's.** Trakt
  writes a play into the history when it is stopped above 80 %. A
  play left before its credits is therefore told as *paused*, wherever
  it stands (Trakt keeps the place and marks nothing); one played to
  its credits is told as stopped, at no less than 90 % of the whole.
- **Nothing of a play waits for it.** `PlayerModel` hands a moment to
  `PlayTelling` and goes on; `SharedPlays` sends them behind it, one
  request at a time, no more often than Trakt allows (one change a
  second). A moment overtaken before it was sent is not sent.
- **A finished play that could not be told is kept** (the Apple TV
  was offline, Trakt did not answer) and told, with when it was, the
  next time Trakt is read. A place that could not be told is not.
- **An episode is told by Trakt's own id for it**, asked for by the
  series' IMDb id and the episode's numbers. Where Trakt numbers a
  series otherwise and has no such episode, nothing is told
  (`the service does not know … : nothing is told of it, and nothing
  is guessed`). The other way, an episode from Trakt that the
  catalogue does not list is not taken in.
- **Reading back is cheap where nothing changed.** When a browse page
  appears (five minutes apart at the least) and right after a
  sign-in, Trakt is asked when the account's plays last changed; only
  if that moved are the plays since the last look fetched. **Only
  what is news since the last look is judged**, so a card taken off
  "Continue watching" here does not come back by itself.
- **What this Apple TV knows as lately or later stands**
  (`ElsewhereRule`): its own plays come back from Trakt a moment after
  they were told and change nothing.
- **A place from elsewhere is a percent**, which is seconds only
  against a length: the file's own where the title played here
  before, else how long Trakt says it runs (whole minutes, so the
  place may be off by some seconds of a film). With neither, nothing
  is kept. It is then judged as a place left here is (`ResumePoint`).
- **The first look after a sign-in takes the newest hundred finished
  plays** and every place Trakt keeps; the history here still holds
  200 entries a profile.
- **A sign-in Trakt no longer takes** (the pass ran out and could not
  be renewed, or was taken back at trakt.tv) signs the profile out
  here, and the settings say "Not signed in" again. Passes are renewed
  by themselves, one at a time; the new one is kept before it is used.
- No code, no pass and no client id is ever in the log.

**What whoever runs the build owes Trakt.** The app is one registered
with Trakt by them (https://app.trakt.tv/settings/apps: a name, and
`urn:ietf:wg:oauth:2.0:oob` as its redirect URI), free, for an account
Trakt lets register one; its **client id** goes into `Config/Local.xcconfig` as
`TRAKT_CLIENT_ID = …` (it is no secret, but it is theirs; Trakt asks
for no secret in the sign-in by code). A build without it says so in
the settings and has no button. Trakt's terms: a free account may
connect two community apps (2026); a registration unused for 30 days
is deleted; "Trakt data cannot be used in apps or websites that
promote copyright infringement or piracy"; and the sentence in the
settings' left column ("… uses Trakt but is not endorsed or certified
by Trakt").

**Where it is.**

- `Domain/Sharing.swift`: the words (`SignInCode`, `SharingPass`,
  `SharingAccount`, `SharedPlay` and its `SharedMoment`,
  `UntoldFinish`, `PlayedElsewhere`, `SharingMarks`); the ports
  `HistorySharing` (the service), `SharingKeep` (what a profile keeps
  of it) and `PlayTelling` (what a play is given).
- `Trakt/` (a target of its own, the one that knows Trakt):
  `TraktSharing` over `Networking`'s `HTTPExchange` (a request whose
  status means something: 400 is "nobody entered the code yet", 409
  "told already"), `TraktWire`, `TraktFailures`.
- `Storage/ProfileSharingKeep`: the account in the Keychain, the
  marks and the untold plays in the preferences, per profile.
- `Presentation/Sharing/`: `SharedAccount` (the pass, renewed),
  `SharedPlays` (the telling), `Elsewhere` with `ElsewhereRule` (the
  reading back), `SharingModel` (the settings' row and the sign-in).
- In the app: `SettingsView`'s row, `SharingSignInView`,
  `Dependencies.sharingModel`, `bringFromElsewhere` (asked by
  `BrowseView` when a page appears), `PretendedSharing`.

**Seen:** in the 1080p simulator, the settings' row; the page with the
code and its QR picture (pretended: `-pretendSharing 1`), "Cancel" and
Menu leaving it; and Trakt's real answer to a client id it does not
know, said in the settings ("Trakt does not know the app this build
was registered as. Check its client id."). **Not seen, and not
provable until a Trakt app is registered and somebody signs in:**
everything after the code. Every request beyond the code's is written
from Trakt's documents and has never been answered by Trakt: the poll,
a film and an episode told, the newest plays and the places read, the
renewal. The first sign-in is the test; the log's `sharing: …` lines
say what each step did.

**Tests:** `TraktSharingTests` (18), `ProfileSharingKeepTests` (3),
`ElsewhereRuleTests` (7), `SharingTests` (19: the account, the
telling, the reading back, the sign-in), `PlayerSharingTests` (4); the
remote's `SharingTests` (2).

## Anime

A browse page of its own for anime, films and series.

- **What counts is the server's to say**: a row of the catalogue's
  says that it is anime (`ShelfQuery.anime`, from the contract's
  shelves), and the server asks its source for animation whose country
  is Japan. The app picks nothing out by itself, and guesses nothing
  from a name.
- **The page** (`BrowsePage.anime`): the browse page as it is, with
  its preview, its trailers and its side bar; no "Continue watching"
  and no row of the list (a kept title does not say where it was
  made).
- **The tabs**: seven with their words were wider than the bar, and
  the last one's name was cut off. The search and the settings are
  their symbols now (a magnifying glass, a gear); a test and VoiceOver
  still find them by their names, and the side bar says both.
- **Known wrong**: what the catalogue has wrong. "The Super Mario
  Galaxy Movie" and "Sing" name Japan first and are listed; an anime
  whose first country is another is not.
- **Lines:** `anime row "Popular anime films": 32 titles`.

## A title's page: what it says, and its trailer

A title's page says what the catalogue knows of the title, and has a
button for its trailer.

- **A film's page** had its lower half empty. Under its buttons it now
  says what the catalogue knows (`TitleFacts.list`, `TitleModel.facts`):
  Director, Writers, Cast (six names at most), Released ("25 June
  1982"), Made in, Awards, three across. A fact the catalogue has
  nothing for is left out with its heading.
- **A series' page** has its episodes there, and one line of room
  (`TitleFacts.line`, `TitleModel.credits`): "With …  ·  By …  ·
  Japan".
- **"Trailer"** is drawn where the catalogue names one
  (`TitleModel.trailer`, through the same `TrailerSource` as the
  browse pages). A press opens `TrailerPage`: the system's player over
  the whole screen, with its sound and its own bar; Menu goes back to
  the title's page, and so does the trailer's end. While the server
  fetches a trailer it does not have yet the page says "Getting the
  trailer…"; one that cannot be had is "This trailer could not be
  played".
- **Its sound is the server's file's**:
  one file per trailer, which the browse pages play muted and this
  page does not. A server that still has files it made before it
  kept a trailer's sound plays them without sound.
- **Lines:** `title tt0083658: trailer opened`.
- **Not there:** more of a series' facts than its line; a person's
  page.

## A title's page leads to other titles

The other films of a title's collection, and the titles like it,
matter more on its page than its director, writers, cast and awards:
they stand before them.

- **What is drawn.** Under a film's buttons, the films of its
  **collection** under the collection's own name ("The Avengers
  Collection"), in the order they came out; then one row **"More like
  this"**; then the film's facts. Under a series' episodes, "More like
  this". A row with nothing in it is not drawn, and a page the server
  says nothing of is as it was before.
- **In the collection** the film whose page this is has a violet edge
  and "This film" across its foot, and is passed over by the focus
  (its page is this one); a film whoever is watching saw to its end
  says "Watched" (`TitleRow.Mark`, `TitleModel.mark`). A title with
  nothing to play, a film still to come out among them, is dimmed with
  "Not here yet" as on the browse pages, and the rows' word on that
  goes into `MissingTitles`, so its own page has "Tell me when it is
  here" in Play's place.
- **Where it comes from.** `RelatedSource`. The server makes a title's rows the first time
  they are asked for (a second or two) and keeps them a week; the app
  keeps the answer as it keeps a chart (an hour, and a day when the
  server cannot be reached), so a page opened again has its rows at
  once. A collection needs the server to have a TMDB key; without one
  there is "More like this" alone.
- **The rows come once and stay** (a row is never changed under the
  focus): they are asked for beside the catalogue when the page opens,
  with the focus on its main button, and not again while it is open. A
  film's facts are drawn once it is known which rows there are
  (`TitleModel.rowsSettled`), so that they are not drawn and then
  pushed down.
- **The page's top keeps its place, and what is under it moves**
  (`TitlePage`; the whole page used to scroll between two places):
  under the top there is room for one thing whole
  (a series' episodes, a row of posters, a film's facts) and for the
  heading of the next at the foot of the screen, so that down is seen
  to lead somewhere. Which one is shown follows the focus: every
  button, chip, episode and poster says when it takes the focus
  (`PillButtonStyle.onFocus` and the like), and what is under the top
  is scrolled to the thing that has it. The top's logo takes what room
  is left to it. See "A title's page follows the focus".
- **Up from any poster reaches the buttons**: their row is a focus
  section as wide as the page (the remote moves only to what is
  straight ahead; without that, up from the fifth poster found nothing
  above it. Seen in the simulator).
- **Lines:** `title tt4154796: leads to 5 of "The Avengers Collection"
  and 9 like it, 2 not here yet`; `title tt…: the server knows nothing
  it leads to` (also an older server); `title tt…: what it leads to
  was not had: The server did not answer within 15 s.`
- **Tests:** `TitleModelTests` (the rows, the
  marks, a failing server); the remote's `TitleRowsTests`, against a
  stand-in server
  or a real one (which names collections where it has a TMDB key),
  skipped against a server that says nothing of the two titles.
- **Not there:** a collection for a series; a person's page; the rows
  of a title made ahead of its page being opened.

## A title's page follows the focus

A poster under the focus in one of a title's rows is said and
pictured at the top of the page, in the place of the page's own title,
as a browse page does it. A film's page and a series' page do the
same.

- **What the household sees.** While the focus is on a poster of "The
  Avengers Collection" or of "More like this", the top of the page is
  that poster's title: its name as artwork, the year, the rating, the
  genres, what it is about, "Not here yet" where it has nothing to
  play, and its picture behind. Once the focus has rested there its
  trailer plays in the picture without sound, as on a browse page. The
  page's own buttons are not drawn meanwhile. Up to the buttons (or
  onto an episode, or down onto a film's facts) and the page's own
  title is back, with its buttons where they were. A press on the
  poster opens that title's own page, as before.
- **The rule** (`TitleFace`, in Presentation): what the top says and
  pictures is the page's own title with what the catalogue said of it
  (`TitleFace.own`), or a card's title as its row handed it on
  (`TitleFace.card`; the catalogue is not asked about a title merely
  passed along a row, so how long it runs is said of the page's own
  only). `TitleModel` keeps which card has the focus (`previewed`,
  `focus(onCard:)`, `focusOnThePagesOwn()`) and says the face
  (`face`) and whose trailer the picture may play (`trailerTitle`:
  the card's; nothing plays behind the page's own title, which has
  its "Trailer" button). The page's own film in its collection's row
  cannot take the focus, and is the page's own there too.
- **The views.** `TitleHeader` draws a face; `TitlePage` puts the
  page's buttons under it, a `Backdrop` with the browse pages'
  `TrailerPicture` behind, and its own `TrailerModel` (the same wait:
  0.6 s, the server told, 1.9 s more; nothing plays while a page is
  over this one). `TitleFactsGrid` is a film's facts.
- **The buttons stand clear by their own style**
  (`EnvironmentValues.pillsStandClear`, read by `PillButtonStyle`): a
  view made clear from outside (`opacity(0)`) cannot take the focus,
  and up from a row then found nothing; drawn at a hundredth they left
  a ghost on the screen (both seen in the simulator). A
  series' one line of credits and the line under the buttons are made
  clear the plain way: nothing has to reach them.
- **The top does not move.** It is as tall as the screen less the room
  under it: 414 points for a film's row, or as tall as a series'
  seasons and episodes are (measured once they are drawn), and 70
  more for the next heading. What is under it ends in that much empty
  room, so that the last thing can stand where the first stood with
  nothing of what is over it left in sight.
- **A film's facts take the focus as one block** (a light ground
  under it): down from the last row reaches them and brings them onto
  the screen whole. They have nothing to press. Without that they
  would be under the screen's foot, where nothing leads.
- **Decided in the building:** the facts as a
  block that takes the focus; no trailers asked to be kept ready for a
  page's rows (a card's is asked for once the focus has rested 0.6 s,
  as for any title not kept ready); "Not here yet" under a card's
  name; the catalogue not asked about a card, so no running time
  there.
- **Tests:** three in `TitleModelTests` (the face is the page's own,
  a card's, the page's own again; the page's own film in its
  collection; a card's title that came since); the remote's
  `TitleRowsTests` (the top says the card's title along the
  collection and on "More like this", nothing under it moves, the row
  stands where the collection stood, the facts whole under the focus
  with the film's name over them, the buttons where they were, a
  series' page the same way; and a card's trailer playing in the
  page's picture and gone when the focus is back on the buttons),
  seen against a real server in the 1080p simulator.

## The server the app is joined to

The app is joined to one server at a time. How it is joined is the
entry point's (`ServerJoining`, handed to `Dependencies`): the ways
that speak to that server, the pages that join one, where what was
joined is kept, and a launch argument that joins one for a run. This
build's entry point hands Ecran's own (`EcranServer`, in the package).

**Finding it** (`FindServerPage`, the first page while there is no
server). The servers of the home's network stand there by name and
address, the first under the focus, and under them an address can be
typed.

- The list is the system's own finder's (`NWBrowser`, over `_ecran._tcp`;
  [finding.md](../../../docs/spec/finding.md)). What is kept of a server is
  the address it answers at, never its host's name, which the server
  makes up at each start.
- **The focus is put on a server only as the page opens** (its first two
  seconds). One found later takes its place in the list and leaves the
  focus where somebody has it.
- A server that lost its power may stay in the list for a while. It is
  asked for ten seconds; pressed, the page says that nothing answers.
- `http://` and the port 32726 are filled in to a typed address. **Plain
  HTTP is for the home's addresses alone**: the private ones, this
  machine, a name without a dot, a name of `.local`. The system refuses
  the rest before anything is sent (a VPN's `100.64.…`, a public
  address, a name of the internet's: run in the simulator, where the key
  `NSAllowsLocalNetworking` made no difference to it), so the page says
  that such an address has to begin with `https://`, and not that nothing
  answers there.
- A server is asked what it is (`GET /v1/server`) before it is taken. An
  address that sends on to another is none: what is sent to a server goes
  nowhere else (`URLSessionHTTPExchange`, `followsRedirects`).
- The name proves nothing, and neither does the address: the code does.

**The code** (`PairPage`; [pairing.md](../../../docs/spec/pairing.md)).
Eight digits in two groups, with where to type them as words and as a
picture a phone's camera reads. Nothing is typed on the Apple TV. A line
under the code is for a guest, who has no sign-in there: they type it on
the page their link opened ([guests.md](../../../docs/spec/guests.md)).

- The app asks every three seconds with one message for the code's life.
  It goes into the app by itself once the code was typed.
- **A code that was mistyped is followed by one new code, not by four.**
  What was typed stands at the server for a minute and would spend each
  new code in turn, under the eyes of whoever is reading it (seen: four
  codes in sixteen seconds). So the new code is shown at once and asked
  with only when the server tells the spent ask something else.
- A server that stops answering is said on the page; the code stands.
- The server's list names the device as tvOS does: "Apple TV".

**What is kept** (`KeychainServerStore`): the server's address, its key
and the device's credential, in one Keychain item of the app's alone,
which is never carried to another device. It is in no preference, no
log line and no address. The item outlives the app's removal (seen in
the simulator): an app installed again is still paired.

**Every connection to it is held to its key** (`HeldKey`,
[encryption.md](../../../docs/spec/encryption.md)). At an address of the
home's the app speaks to the server encrypted, on the port it was paired
at, and compares the key of whoever answers with the one the pairing handed
over, before a byte of a request is sent: its questions
(`HTTPExchange.held(to:)`) and each of a play's connections
(`Downloader.Trust`, from the key a version's row carries, `heldTo`). It
never goes back to plain HTTP, which only finding a server and pairing with
it use, and follows no redirect. An address given with `https://` has a
certificate the system looks at, and is held to that: tvOS refuses any
other at a name of the internet's, whatever the app answers (run in the
simulator).

- **A certificate that is not in order** (its days over, for another
  name, vouched for by nobody the system knows) is one code to the app,
  and one sentence on the screen: no secure connection could be made to
  that name, tell whoever runs the server (`HTTPError.notSecure`). The
  pairing stands: it is the operator's to mend.
- **Another server at the address** gets nothing, and one page says so,
  with one button, "Pair again" (`SessionModel.anotherAnswers`, the same
  `PartedPage`). **Nothing is forgotten**: it may be the network of another
  home, so the app looks again at its next start and when somebody comes
  back to it. It never comes over a play. A server that was set up anew is
  such a server.
- A download that meets another server waits it out as it does a link that
  is down, and plays what is here; with nothing here it ends at once.

**A server that takes this Apple TV back** answers `not-paired`. What
opened it is forgotten at once, and one page says so with one button,
"Pair again" (`PartedPage`), for the same server. It is there at the
next launch too. It never comes over a play: what is on the device plays
on, and the page comes when the play is over (`SessionModel.part`). Only
that word with its own status does this; a page in between that asks for
a sign-in of its own, or a server in trouble, leaves the pairing as it
is.

**A guest's Apple TV** is paired like any other and shows nothing of its
own: what its server has for that guest, and no word of what it has not
([guests.md](../../../docs/spec/guests.md)). Two answers of the server's have
a sentence. `guest-over` (403): their last day is over, and whoever invited
them may give another; the pairing is kept, so that another day is all it
takes. `busy` (429) to a question: too much was asked in a row. A film that
plays as the last day ends plays on as far as it is here, and then says the
same: its address is taken for one that is over, and asking for the new one
tells the app why.

- What the app holds of the server is a `ServerLink`: its host, which
  the screens show and the log says, and what the ways that joined it
  keep of it, which may hold a credential and which nothing else reads.
  It prints as `server <host>`: no log line or failure holds more.
- Settings show the host, with "Use another server" (the page that
  finds one, which may be left) and "Forget this server".
- **A server whose address changed is paired with again.** Its name on
  the network proves nothing, and a credential is not sent to whoever
  says that name.

## Replacing another app

An app that was installed under another bundle id (a fork that was
renamed, a build that changed its maker's prefix) hands what it kept to
this one, on the same Apple TV, without anybody setting anything up
again: who watches, what they watched, the lists, the settings, the
server it was joined to and each profile's Trakt account.

**It is the bridge release Apple's engineers advise**, in the two ways
tvOS allows between two apps of one team:

- **The preferences, through the other app's App Group.** tvOS keeps an
  app's preferences to itself, so the other app's last build leaves a
  copy of them, whole, in its own group under the name `handover` (a
  property list, as one value), at each launch and each time it is
  left. This app, entitled to that group beside its own, takes the copy
  in at its first start, before anything reads a preference.
- **The credentials, in the Keychain where they are.** Nothing copies
  them into a preferences file. This app's entitlements name the other
  app's Keychain access group beside its own, and a query that names no
  group reads both. Each item is kept again under this app's service,
  with the name it had. The other app's items are not touched: it goes
  on working until it is removed.

**The rule** (`TakingOver`, in `Presentation`; the ports
`HandoverSource` and `HandoverKeep`, their adapters `GroupHandover` and
`DefaultsHandoverKeep` in `Storage`):

- **Once, by an app nobody set up.** A handover is taken by an app that
  took none before and is joined to no server. An app with a server
  and preferences of its own takes nothing.
- **The copy is removed at the start after**, not at once: preferences
  reach the disk some seconds after they are set (14 s, measured in the
  simulator). An Apple TV whose power goes in between starts with its
  server and no preference at all; that is read as a start cut short, and
  the copy, still there, is taken again.
- **When it removes the copy it leaves word** (`handoverTaken`, in the
  group), and the other app leaves no more.
- **A credential this app already has is left as it is.**
- **The log says how many**, never which: a preference's name can say
  who watches.

Downloaded files, logs and the home screen's row are not handed over:
the app makes them again.

**To build it**, both apps signed by one team, `Config/Local.xcconfig`
names the other app and the entitlements that reach it:

```
HANDOVER_FROM = com.example.before
APP_ENTITLEMENTS = Config/Handover.entitlements
```

A build for an Apple TV then needs a profile that names both groups
(`group.live.ecran.app` and `group.com.example.before`), which Xcode
makes with `-allowProvisioningUpdates`. Without the two lines the app
replaces none, and none of this runs.

**What the other app has to do** is small, and is not in this
repository: where its build has its group, write
`UserDefaults.standard.persistentDomain(forName:)` of its own bundle id
as a binary property list under `handover` in the group's preferences,
unless `handoverTaken` is set there.

## What browsing costs the server

**Browsing starts no search and no download, and costs the server one
small file per trailer, one kept list per chart row and one kept
answer per title's page** (what the title leads to, which the server
makes the first time by asking JustWatch, TMDB and the catalogue,
never one of its sources; "A title's page leads to other titles") (and, where
somebody waits for a title, one small request at a return to the home
page that names the waited titles' ids, answered from what the server
found by itself: "A title that is not here yet"). The charts are lists
the server makes by itself every few hours and answers from
memory: a page asks for each of its nine once, as
its row comes onto the screen, and keeps the answer on disk for an
hour; the request names a list and nothing else. A trailer played in
the large picture is one request to the server's trailer route (2.5 s
after the focus rested, never while it moves): the first time for a
title the server fetches 4 to 30 MB from YouTube and keeps them; after
that it reads its own disk. A row that comes onto the screen also has
the server fetch its first six posters' trailers ahead, one small
request per row that names their YouTube ids: a walk down every row of
the four browse pages is about 50 such requests and 300 trailers, of
which the server keeps the 250 used last. No search of a source, no
download, no stream list. The other rows, a title's page and its
episodes come from the server's catalogue. The pictures are kept by the
system's cache.

An Ecran server is asked for its rows once at every return to the home
page, and answers its collection's from memory ("The server's own rows").

**Play, and the Versions page, each cost one request for the title's
versions**: the server may search its sources where it has no list
kept, and may begin to fetch the first row on the spot. That is right
when somebody pressed Play and wrong
when somebody is only looking, which is why a title's page does not
ask (seen once: a page that asked after 1.2 s had the server start a
download for every title looked at).

## Build and test

The commands of this section are run in `apps/client/apple-tv`, except the
package's (in `packages/apple-kit`), which say so.

```bash
# The package: every test, on the Mac (about 25 s: the downloader is run
# against `packages/apple-kit/Tests/Tools/badlink.py` with the real 5-s hang
# window; ECRAN_SKIP_BADLINK=1 leaves those out and takes a second).
# From the repository's root:
cd packages/apple-kit && swift test

# The downloader alone against any address, with a stand-in for mpv
# (in packages/apple-kit; --verify names the same file on the Mac's
# disk, which the downloaded one is compared with at the end)
swift run -c release dltest http://127.0.0.1:8766/episode.mkv \
  --verify <folder>/episode.mkv --reader 8.6 --tail-first --jump 20:0.8

# The app (in apps/client/apple-tv; xcodegen makes Ecran.xcodeproj from
# project.yml, and is run again after adding or removing a file)
xcodegen
xcodebuild -project Ecran.xcodeproj -scheme Ecran-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation) (at 1080p)' \
  -derivedDataPath build/DerivedData build

# The Apple TV (in apps/client/apple-tv; signing: Config/Local.xcconfig, below)
xcodebuild -project Ecran.xcodeproj -scheme Ecran-tvOS \
  -destination 'generic/platform=tvOS' -derivedDataPath build/DerivedData \
  -allowProvisioningUpdates build
xcrun devicectl device install app --device <udid> \
  build/DerivedData/Build/Products/Debug-appletvos/Ecran.app

```

`Config/Local.xcconfig` is git-ignored and each builder's own:
`DEVELOPMENT_TEAM = …` to sign a build for an Apple TV,
`BUNDLE_ID_PREFIX = …` with it (below),
`TRAKT_CLIENT_ID = …` ("History on other devices, through Trakt") and
`APP_GROUP_ENTITLEMENTS = Config/AppGroup.entitlements` ("The Apple
TV's home screen"), and `HANDOVER_FROM = …` with `APP_ENTITLEMENTS = …`
where the build replaces another app ("Replacing another app"). The assets are drawn by `Config/make-icons.swift`
from the brand's numbers in `packages/brand`.

**A build for an Apple TV needs identifiers of the builder's own.** An
app's identifier and its App Group belong to the one developer team
that registered them, and `live.ecran.app` is registered: no other
team can sign it. Every identifier of a build begins with one setting,
`BUNDLE_ID_PREFIX` (`Config/App.xcconfig`; `live.ecran` where nothing
says otherwise), so a builder puts a domain of their own, turned round,
into `Config/Local.xcconfig`:

```
DEVELOPMENT_TEAM = ABCDE12345
BUNDLE_ID_PREFIX = com.example
```

The app is then `com.example.app`, its Top Shelf extension
`com.example.app.topshelf`, the remote's tests `com.example.app.uitests`
and the App Group `group.com.example.app`; the code reads the group's
name from the bundle (`AppGroup`), so nothing else changes. The
simulator signs nothing and runs the project's own identifiers as they
are.

### Launch arguments

They drive the app without a remote; what it found goes to stderr as
`shell: …` lines (counts and titles, never a URL). An app that is joined
to no server shows the page that finds one whatever it is given: of
these only the first two and `-appLanguage` are seen there. The first two
are this build's entry point's (`EcranApp.swift`); another build reads
its own.

| argument | does |
|---|---|
| `-pairWith 127.0.0.1` | with no server joined: opens on the page with the code, for the server at that address |
| `-forgetServer 1` | begins with no server: what the Keychain keeps of one outlives the app's removal |
| `-autoSearch friends` | opens on the search, with this typed |
| `-autoOpen series/tt0108778` | opens a series' page |
| `-autoOpen series/tt0108778:10:1` | opens an episode's versions |
| `-autoOpen movie/tt8946378` | opens a film's page |
| `-autoOpen list` | opens the page of all of "My List" |
| `-autoOpen subtitles` | opens the page of the subtitles' look |
| `-autoTab profiles` | opens on that tab: `search`, `home`, `series`, `films`, `anime`, `settings`, `profiles` |
| `-autoPlay 1` | with `-autoOpen` of an episode or a film: plays it, as its Play button would (the title has no name then, but its artwork: the catalogue keeps every title's by its id) |
| `-fromStart 1` | that play, or `-playURL`'s, begins at the beginning, whatever was kept of an earlier one |
| `-playURL http://<laptop>:8767/episode.mkv` | plays a file by its address, without the server (`packages/apple-kit/Tests/Tools/badlink.py` serves one); such a play has no title, so nothing lists it afterwards |
| `-autoPress 30:pause,36:pause,45:seek60,90:close` | the remote in the player, pressed at those seconds: `pause` toggles, `seek±N` jumps by so much (the remote itself goes 10 s), `close` is Menu, `tracks` is the panel as the bar's "Subtitles" opens it, `sub3` chooses the file's third subtitle track (`sub0`: off), `audio2` its second sound track |
| `-autoPress 20:down,21:up,22:holdright5` | an arrow held down for so many seconds and let go (`holdleftN`, `holdrightN`): here the bar, its line, and right held on it for 5 s |
| `-autoPress 20:ok,21:right,22:ok` | the same for the centre (`ok`, or `skip`) and the arrows (`left`, `right`, `up`, `down`): here the bar, its second button, a press of it |
| `-autoPress 30:large,36:box1` | the same for the subtitles' look: `small`, `medium`, `large`, and `box1` / `box0` for the dark box |
| `-autoPress 25:skip` | the centre again: past the file's intro while that is offered, on to the next episode while that is (in the credits, after a jump to the end, or at the end); with nothing offered it brings the bar up, and in the bar it presses what has the focus (a bar is up for 5 s after a press that brought it up or was made in it; a jump over the bare picture brings none) |
| `-storageBudgetGB 1` | an experiment: pretends a file may take this much, so a larger one is kept a part at a time |
| `-matchTheTV 1` | for this run, the TV set is asked to follow each film's frame rate (0: not), whatever the settings' switch says |
| `-pretendTVSwitch 3.1` | an experiment: pretends a TV set that takes this many seconds to switch to a file's rate (`PretendedDisplay`; a simulator has none and allows no asking), so that what a play does around a switch can be seen and timed there: the file held until the set has answered, what is fetched meanwhile, the loading screen's sentence. Nothing is switched |
| `-askIfStillWatching 1` | for this run, the app asks after a long sitting whether anybody is still watching (0: not), whatever the settings' switch says; never kept |
| `-traktClientID <id>` | the app this run is to Trakt, instead of the build's own (`TRAKT_CLIENT_ID`) |
| `-pretendSharing 1` | an experiment: the sign-in page of "History on other devices" with a code nobody can enter and no service behind it; nothing is signed in, told or read |
| `-stillWatchingAfter 1:0` | an experiment: a sitting is long after this many episodes and minutes with no press (3:90 otherwise), so that the question can be seen at the end of one episode |
| `-connectionDetails 0` | for this run, the connection's panel hidden (`1`: shown), whatever the settings keep; never kept |
| `-introSkipping 1` | for this run, intros gone past by themselves for the first profile (`0`: they wait for a press), whatever the settings keep; never kept. Another profile's own choice is not touched by it |
| `-searchKeyboard system` | for this run, the search on the Apple TV's own keyboard (`qwerty`: the app's own keys), whatever the settings keep; never kept |
| `-appLanguage ro` | for this run, the app in Romanian (`en`: English), whatever the settings keep and whatever the Apple TV speaks; never kept. The remote's tests launch with `en`: they read the screen's English |
| `-profile Ana` | who is watching, by name; without it, whoever watched last |
| `-addProfile Ana` | adds a profile of that name, as its page would |

The pages and the tab a launch names are for its first start: pages
built again for another profile open on the home page.

A play logs as `shell: launch …` (which version, and why) and then
`shell: play: …`: every note of the downloader, the file's tracks by
their numbers (`tracks: 2 audio: #1 en ac3 5.1 (on), #2 ro aac stereo ·
2 subtitles: #1 en, #2 ro`), the file's chapters and which of them is
its intro (`chapters: 4 (Part 01, Intro, Part 02, Credits); the intro
is 1:42 to 3:10`, then `skip intro offered at 1:42` and `remote: skip
intro, from 1:50 to 3:10`), a kept choice given to the file and every
choice on the panel, a line of numbers every 10 s, each stall with
what it waited on, and one `summary:` line when it closes. The next
episode kept ready logs as `play: next: …` (the model: what follows,
which version) and `play: next file: …` (the shelf: its download, and
what became of it); the play that takes it says `kept ready on this
Apple TV: 1731 of 1731 MiB local (whole file)`.

The log is written so that losing its reader costs nothing
(`StderrLog`): when the connection of the Mac that launched it drops
in the middle of a play, the lines are lost to the console and the
play goes on. It once ended the app at its next line.

**The same lines are kept in a file on the device** (`KeptLog`: a
lost play once had to be explained without them), each with its time
in UTC:
`Library/Caches/logs/app.log`, and `app.old.log` once the first has
passed 2 MB (two files at most). Every start of the app is a line
(`==== the app started ====`, then its version). No line holds an
address. From a Mac paired with the Apple TV:

```bash
xcrun devicectl device copy from --device <udid> --domain-type appDataContainer \
  --domain-identifier live.ecran.app --source Library/Caches/logs/app.log --destination app.log
```

In the simulator it is the same path under `xcrun simctl
get_app_container <sim> live.ecran.app data`.

```bash
xcrun simctl launch --console-pty --terminate-running-process booted live.ecran.app -autoSearch friends
xcrun devicectl device process launch --device <udid> --console --terminate-existing \
  live.ecran.app -- -autoOpen series/tt0108778:10:1 -autoPlay 1
```

`devicectl` may echo the launch arguments: when one of them carries
what opens a server (a build that joins its server by a launch
argument reads its own, `ServerJoining.launched`), keep only the `shell:` lines of whatever of its output
is saved or shown to anybody (`… | grep 'shell:'`).

### The remote's tests

`UITests/JoiningTests.swift` launches the app in the simulator with no
server: the page that finds one, in English and in Romanian, and the
page with the code while nothing answers, which can be left.

```bash
xcodebuild -project Ecran.xcodeproj -scheme Ecran-tvOS \
  -destination 'platform=tvOS Simulator,name=Apple TV 4K (4th generation) (at 1080p)' \
  -derivedDataPath build/DerivedData test
```

**The walks through the screens are not here.** A test that presses
the remote through the search, a title's page and the player needs a
server that lists and plays, so those tests are kept with a build of
another server's, beside its adapters. Where this record names one of
them ("the remote's `TracksTests`"), it says what was seen of the
screen with such a build. The package's tests need no server, and all
of them are here.

## Made for one country so far

The app was made where the server was: for viewers who read English
and Romanian. That is in the code, not in a setting:

- **It speaks two languages**, English and Romanian ("The languages"),
  and follows the Apple TV's own.
- **The subtitles offered first** are English and Romanian, whatever
  language the app speaks (`PreferredSubtitles`).
- **The charts and the related titles** are the server's, read for
  Romania.

A setting for the languages and one for the country are among what is
not built yet.

## Not built yet

Of what the contract has: a list that not every plugin answered for
(`partial`) said as such. Of the rest:
HDR and Dolby Vision out to the TV (the player draws the standard
range; see "The TV follows the file"); surround sound looked into;
Pacing and the pre-roll offer; subtitles that are not in the file; a
subtitle or sound choice that holds for every title, not only the one
it was made on (a choice is kept per title); a lock on a profile, a
children's profile; a recap or the credits found where neither the
file nor anybody names them (see "Skipping the intro"); names of what
was looked for lately in the search (the ones offered before anything
is typed are the list's and the history's); a setting to turn the
trailers off; a setting for the languages whose subtitles come first
(they are the app's: English, then Romanian, whatever language the app
speaks); a file left by a play that is still there after the app was
closed or installed anew (the shelf is in memory, and the launch
sweeps what a play left); a resume that does not ask the server for
its list first (the file may be whole on the Apple TV, and the list is
asked all the same); a language of its own for each profile (it is the
Apple TV's);
of the history shared with Trakt: the list ("My List" against Trakt's
watchlist; a server of Ecran's own keeps the list for its people's
devices, and Trakt is told nothing of it), ratings, a play taken off the history here taken off
Trakt's too, and more than the newest hundred finished plays at the
first look.
