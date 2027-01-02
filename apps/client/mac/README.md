# The Mac app

Ecran's Mac app: the client of an Ecran server, in a window, under a
pointer and a keyboard.

It finds a server on the home's network or takes a typed address, is
paired with it by a code, and shows its library (what was being
watched, the server's own collection, the rows its plugins bring and
the catalogue's), with a title's page, a search, a list, profiles and
settings; and it plays a film or an episode from it, with a player's
manners on a Mac. For other Macs it is built as a signed disk image, a
file of a release ("A build for other Macs"). What it does not do yet
is under "Not built yet".

It speaks to an Ecran server over the contract
([packages/contract](../../../packages/contract/README.md)), through the
same Swift packages the Apple TV's app is built over:
[packages/apple-kit](../../../packages/apple-kit) (the models, the rules,
the adapters and the words) and
[packages/apple-player](../../../packages/apple-player) (the playback
engine over libmpv). This folder is the Mac's views and wiring. What a
screen does on both devices is said once, in
[the Apple TV app's README](../apple-tv/README.md); this record says
what a Mac does differently, and why.

## What it is like

| page | what it does |
|---|---|
| **Connect to your server** | The app's first page while it has no server. The servers found on the home's network, each to click, and under them an address to type, with a button beside it. A server found later moves nothing that is there. macOS asks whoever uses the Mac, once, whether Ecran may look on the local network. |
| **Pair this Mac** | A code of eight digits, and where it is typed: at the server's own pages, under Devices, "Pair a device". Whoever owns the server signs in there and types the code; the Mac sends it nowhere. **The page says where those pages open** (the kit's `CodePlace`; "Where the code is typed", below). Chosen at a name with a certificate, it names that address, and **"Open the server's page" opens it in the Mac's browser**. Chosen at an address of the home's, where a browser on another machine is shown no page of the server's, it names the two ways that are open: Ecran on a Mac, an iPhone or an iPad of the home, at "Manage this server…" in its settings, and a browser on the server's own machine, at `http://localhost:` and the server's port. **The button is then there only on the Mac the server runs on, and opens `localhost`.** The code is typed by a hand. "Choose another server" goes back. |
| **The library** | One window. Down its left edge, the brand's word, the search's field, and what there is to open: Home, Series, Films, Anime, then My List and, where the server keeps one, History; at its foot the server, one line where a newer version of the app is ready to install or the one that runs has a fault of security, who is watching, and the way to the settings. Beside them the page of the one that is open. A section's page: a large picture of a title across the top, then rows of posters. The page moves up and down as one, and is as wide as the window. A click on a card of "Continue watching" plays it from where it was left. **A click on a poster opens its title's page**; a right-click offers Play, its versions, and to put it on My List or take it off. Under the large picture's words the same two things stand as buttons (Play, or Resume where it was left; My List), and a click anywhere else on it opens its title's page. |
| **A title's page** | In the library's place, with the way back in the window's bar (and ⌘[). At its top the title's wide picture, its name as artwork, when it is from, how long it runs, what it is about; then its buttons: **Play** (or "Resume", or "Play S1 · E1": what is next for whoever watches), "From the beginning" where a play was left, My List, Versions; and under them how far the play is. **A series has its seasons to choose from and the chosen one's episodes one under another**, each with its picture, its name, what it is about and how much of it was watched: a click plays one, a right-click offers its versions. A film has what the catalogue knows of it, each under its heading. The page moves up and down as one. |
| **The search** | The field at the side bar's head, typed into from the keyboard; a click in it, "Search" under View (⌘F) or a first letter opens its page in the library's place. **The series and the films that fit come while the letters are typed**, a row of each. Over them, names to pick, each typed whole by a click: before anything is typed the ones of whoever is watching (their list, what they watched), then the ones that finish what was typed. What is on My List is marked. Esc, or the cross at the field's end, empties it; what was typed stays while another section is open. |
| **My List** | Its own entry of the side bar (⌘5): every title whoever is watching put aside, as a wall of posters, as many across as the window has room for. Over them, the order (the newest first, or A to Z) and, where the list has both, the kind that is shown; the page opens the way it was left. A right-click takes a title off. **Where the server keeps its people's lists, the list is the same on every device of the home**: a title put on it here is on the Apple TV's, in the same place, and one taken off there is gone here. It is so here at once and told behind; the server is asked what changed when the page shows, when the library opens, when the app is in front again and every 60 s while the library shows, and the catalogue is asked what a title is that came from elsewhere. The 100 put on last are on it. How the page was left, its order and its kind, stays this Mac's. |
| **Watched** | Once something was finished, a tile on the home page, under the server's collection: a click opens the films and the series that whoever is watching has finished, the one finished last first, each to open and play again. |
| **History** | Its own entry of the side bar (⌘6), where the server keeps the plays of its people: what whoever is watching played, a line a play, by day and the newest first, each with how far it went ("Watched", "To 31:07 of 45:00"), its hour and the device it was on ("On this Mac", "On The television"). The 50 newest come first, and "Earlier plays" under them asks for the ones before. **A click on a line opens its title's page. "Forget" at a line's end takes that one play out of the history, on every device, and leaves where the film stands**; "Forget all" at the page's head takes every line, once it was asked again, and is dimmed while there is none. The Mac keeps no copy of the list: it asks the server whenever the page shows. |
| **Who is watching** | At the side bar's foot: their picture and their name, and behind the name the profiles of this Mac to choose from. Whoever is chosen has the library anew: their own "Continue watching", their list, their choices of sound and subtitles. The same menu adds a profile, and changes or removes the one that watches. **The sheet that adds one opens with a picture and that picture's name already given**: Return makes it, and nobody has to type. Another picture brings its name along until a name was chosen or typed. A profile that is removed goes with what this Mac remembers for it, once that was confirmed. **Where the server keeps profiles, they are the same on every device of the home**: one made here is on the Apple TV, and one removed there is gone here, each when the library is next opened; who is watching stays this Mac's own. A guest is told once, in an alert over the library, what the server keeps of them. The rules are the package's, and the Apple TV's README has them ("Profiles"). |
| **A film left on another device** | Where the server keeps where its people's films stand, what was left on the Apple TV is under "Continue watching" here at the minute it stopped, an episode finished there is finished here, and a card taken off here goes from there. The server is told behind a play (every 30 s, and at once when the play is paused, left or closed) and asked what changed when the library opens, when a play ends, when the app is in front again and every 60 s while the library shows; nothing waits for it. It is the Apple TV's own (`StandingsTogether`, in the package; the Apple TV app's README has how), and needs no account anywhere. **A play tells the server that it is this Mac's own**, and the server's history of the profile has its line; what this Mac only knew of, from before or from elsewhere, is told as a place and is no line. Clearing the history in the settings takes each title out on the profile's other devices too, and every line of the profile's history at the server with them: the question says so. |
| **What was chosen on another device** | Where the server keeps what its people chose, four things follow whoever is watching to this Mac: which subtitles are on by themselves, their size and the box behind them, whether intros are gone past by themselves, and the sound and the subtitles chosen for a film or a series. Each has a moment of its own, and the later stands: a size chosen here does not undo a language chosen on the Apple TV. They are so here at once and told behind, and asked for with the list; a play reads them as it begins, so what is chosen elsewhere while a film plays here is there at the next play. **A track is said by its language and its own name as the file says it**, so a commentary chosen there is the commentary here. Clearing the history in the settings clears the tracks chosen for the titles on the profile's other devices too, in one word that names no title; the other three are not cleared. The sound's level, and whether a long sitting is asked about, are this Mac's own. It is the package's (`ChoicesTogether`, and `ListTogether` for the list). |
| **The settings** | A window of their own, as a Mac's are (⌘,, the app's own menu, and the gear at the side bar's foot): the server (use another, forget this one); the language the app speaks, each under its own name; the subtitles of whoever is watching (the language that is on by itself, their size, a dark box behind them); whether intros are gone past by themselves; whether a long sitting is asked about; the history shared with other devices; what this Mac remembers of what was watched, to clear; and a newer version of the app itself ("Updates", the next row). What a setting does stands under it in small print. |
| **A newer version** | "Updates", in the settings: which version this is; what is out, and of when; where the newer version's file stands (it is being fetched, it is fetched and is the file the project's signed list names, or why it is not); **"Install version … and restart"**, dimmed while something plays; what was chosen ("Check for updates": "All releases", "Security fixes only", "Off"; "Channel": "Stable", "Beta"; and, where the app can put a newer one in its own place, two boxes that are ticked at first, "Fetch a newer version by itself" and "Install a newer version when Ecran is quit"); when the update feed was last asked, with "Ask now"; and what the feed's host learns by being asked. **"Check for Updates…", in the app's own menu under "About Ecran", opens the settings at that part and asks now.** Outside the settings there is one line, at the side bar's foot, and only where a version is ready to install or the one that runs has a fault of security: a click on it opens that part. Nothing of it is over a play. A build that is no release says so in that part, in one sentence, and asks nobody ("A newer version", below). |
| **The versions** | A sheet over the window: every version the server has of the film or the episode, how sharp, how big, where from, the app's own choice first. A click plays that one. Over a play (Playback, "Versions…") the one that plays is marked, and another that is chosen takes its place from where it was. |
| **A play** | The picture has the window whole, and the library is under it as it was left. While the app finds a version and the file starts: the title's artwork, its name and one sentence of what is waited for. Nothing is over the picture while it plays. **The bar comes when the pointer moves, and on a pause, and goes by itself**: at its top the way back and what plays; at its foot the line of the file, with what of it is already on this Mac in a lighter shade, where the play is and what is left, and a button for each thing the player can do now (pause or play, past the intro, the next episode, the subtitles, which sound of the file's), and at their end how loud: a button that silences, and the level to drag. **The pointer over the line is shown the scene at that place, with its time; pressed, it has the line's knob, which goes with it until it is let go; a click on the line goes there; a click on the picture, or Space, pauses and plays; left and right go ten seconds back and forward, said at the picture's side for a moment, and held down they run the line's knob; up and down are the sound, and M silences it; F, or a double click, is full screen; S goes past an intro; Esc leaves full screen, else takes the bar away, then leaves.** Everything a play can do is in the menu bar too, each with its key. The corner offers "Skip intro" and the next episode as buttons, and an episode's end the next one, as on the Apple TV. |
| **The server's own pages** | "Manage this server…", in the settings under the server's address and in the app's own menu under the settings: **a window of its own with the pages the server's owner manages it by** (its devices, its guests, who is kept, its collection, its catalogue, its plugins, its name, the password), drawn by the server as a browser is shown them, and here encrypted. The window is called as the server is, and says under its name that it is encrypted and held to the server's key; its one button asks for the page again (⌘R). The first time, and whenever the server's sign-in has run out, the server's own sign-in comes first: **the password is typed into the server's page, and the app reads and keeps none of it**. The window stays open beside the library and beside a play. A link that leads to somebody else's site opens in the Mac's own browser. Where the server does not answer, a sentence says so with "Try again"; where another server answers at its address, the window closes and the app says so on its own page. **A guest's Mac is shown no such button**, and the menu's item is dimmed there. |
| **Acknowledgements** | A window of its own, from the app's own menu, under "About Ecran": what the app contains that others wrote. Down its left the pieces, the app itself first, then the typeface the word is drawn from, then the player and each library beside it, each with its licence's name; beside them the one that is chosen: what it does here, its version, its licence, where its source is, and the licence's own text, to select and copy. The first says which of them are under the GNU Lesser General Public License, where their source is as built, and the commit a release's app was built from. **Its words are the files' own, in English whatever the app speaks**, as a licence is; the window asks nobody. The system lists the window under its own Window menu too, by the same name. |
| **A server that took this Mac back** | The page that says so, with "Pair again". The same where another server answers at the address: nothing was sent to it. Nothing happens by itself. |

## What a Mac does differently

- **A pointer, not a focus.** A poster rises a little under the pointer
  and names its title after a moment; a click opens its page. A
  right-click, or two fingers, is what holding a poster is on the Apple
  TV: Play, its versions, on or off My List; on a card of "Continue
  watching", off the row.
- **A page opens in the library's place, and the side bar stays.** On
  the Apple TV a title's page takes the screen; in a window the
  sections stay down the left edge, and what was open over one of them
  goes when another is chosen. The way back is the window's own
  (a button in its bar, ⌘[, "Back" under View).
- **A title's page moves as one.** On a television its top keeps its
  place and what is under it moves a part at a time, since the remote
  goes a step at a time; under a pointer the whole page goes up and
  down, as a page to browse does. Its top stays its own title's: a
  pointer that crosses a row of posters changes nothing of it.
- **A season's episodes stand one under another**, where the Apple TV
  has them side by side: a list is read down in a window, and a wheel
  goes that way. The season is chosen from the Mac's own list of
  choices, which holds thirty as well as three.
- **The versions are a sheet**, not a page: a short list to choose one
  thing from, over what it is of, gone when one is chosen or by Esc.
- **The large picture does not follow the pointer.** On a television
  the title under the focus is previewed across the top, and the focus
  moves a step at a time. A pointer crosses a dozen posters on its way
  somewhere: a picture that changed under it would never be still. The
  page's picture stays what the page opened on.
- **A row moves sideways two ways**: under two fingers or a wheel, and
  by an arrow at each end that has further to go, which show while the
  pointer is over the row. Each arrow goes most of a windowful.
- **The window is any size** from 900 by 560 points. Nothing is laid
  out for one size of screen.
- **The library stays under a play.** A play does not push a page over
  the library: it takes the window, and the library is there as it was
  left when the play is over. **A play that is left writes where it
  stopped before it hands the window back** (`PlayerPage.end`): the
  library looks again at what there is to go on watching the moment it
  has the window, and would read the place of the play before
  otherwise.
- **The line is pointed at.** On the Apple TV a scene is looked for by
  holding an arrow, and the picture over the knob says where the hold
  has got to. A pointer says a place by being there: the scene at the
  place under it stands over the line, with its time, and the knob
  stays where the film is; pressed, the pointer has the knob, on the
  line and off it, and the film goes where it is let go, in one jump.
  A held arrow still runs the knob, as there.
- **How the subtitles are drawn** (their size, a dark box behind them)
  is chosen in the tracks' panel beside the tracks, and under
  Subtitles in the menu bar.
- **What the corner offers stands still.** "Skip intro" and the next
  episode stand where the bar leaves them room, whether the bar is up
  or not. A pointer on its way to one brings the bar up; an offer that
  made way for the bar then would move from under the pointer, and the
  click would fall on the bar's button that came there.
- **The menu bar says what the app can do.** The app's own menu has
  "Check for Updates…" and "Acknowledgements" under "About Ecran", and
  "Manage This Server…" under the settings, dimmed where there is no
  server or the Mac is a guest's. "Check for Updates…" is never dimmed:
  where nobody is asked, the settings' part it opens says why. View has
  the library's
  sections, My List, History and the search, as the side bar has them
  (⌘1 to ⌘6, ⌘F; "History" dimmed where the server keeps none), over the system's own items for the side bar and full screen,
  with "Back" (⌘[) from a page that is open over the side bar's own; Playback has everything a play
  can do, each with the key the player's page takes it by, and
  "Versions…" for what the window shows: the title whose page is open,
  or what plays (`EcranCommands`). **An item that cannot be used now is
  dimmed, never hidden**: "Skip Intro" in a film that names none, the
  sections under a play. A key is never the only way to a thing.
  **What a menu is handed is a value that stays the same while nothing
  changed** (the open pages, a switch that asks for the versions), never
  a closure, which would be another at every drawing and have the menus
  made anew with it.
- **The sound has a level of the player's own**, under the Mac's. A
  television's sound is its own remote's, and the app there has no
  notion of it; a Mac's player has a slider, a key up and a key down
  (a twentieth a press), and a way to be silent that keeps the level.
  It is kept from one play to the next, for the app and not for
  whoever watches (`Sound`, `SoundStore`).
- **Full screen is the system's own**, in a desktop of its own, by F,
  by a double click on the picture and by the View menu; Esc leaves it
  before it leaves anything else. A click answers at once, so a double
  click pauses and plays on its way there.
- **While a film plays the window keeps the film's shape.** As its
  first picture comes, the window takes the film's shape at the width
  it has, and keeps it however its size is changed, so that the film
  has the window whole and no bars stand beside it; when the play is
  over the window is any shape again, at the size it has. In full
  screen the screen's shape is the screen's, and the bars show.
- **The pointer and the window's three buttons go with the bar.**
  While a film plays and nothing is over its picture, there is
  nothing over it: not the bar, not the pointer, not the three
  buttons. The pointer's first move brings all three back.
- **The film's picture is drawn once and fitted to the window.** A
  window is any size, and changes it under a hand and into full screen
  and out; the player is not told. It draws at the screen's size for
  the whole play, and what it drew is scaled and placed so that the
  film fits the window (`PictureFit`; the player's package, "On a Mac").
- **Another window in front pauses nothing.** A film plays on behind
  it. While it plays the Mac's screen is kept awake; on a pause the Mac
  sleeps as it would.
- **No TV set to ask.** The Apple TV asks the set behind it to follow a
  film's rate; a Mac shows a film on its own screen, and asks nobody
  (the kit's `NoDisplay`).
- **The search is the Mac's own field, and the app has no keys of its
  own.** The Apple TV's search is typed on a keyboard the app draws, or
  the system's; a Mac has a real one, and a field in the side bar that
  is there on every page. Its names to pick stand over what was found,
  as buttons, and the pointer goes where it likes: nothing leads a
  focus from a name to a poster.
- **My List has a place in the side bar**, where the Apple TV has it
  behind its row of the home page: in a window what is opened often
  stands down the left edge.
- **A poster is the same poster on every page** (`PosterTile`): a click
  opens its title's page, and its right-click plays it, lists its
  versions, and puts it on the list or takes it off. What "Play" and
  "Versions…" mean for a title is said once, for the window
  (`PosterVerbs`), and found by the package, as the title's page finds
  it (`TitleModel.intentOnceKnown`, `versionsOnceKnown`).
- **Who is watching is a menu, not a page.** The Apple TV has a page
  of large pictures to move a focus over; under a pointer the name at
  the side bar's foot opens the list of profiles, and what the Apple TV
  offers by holding a profile (its picture or name changed, the profile
  removed) stands in the same menu, for the one that watches.
- **The settings are a window of their own, and stay open beside a
  play.** On the Apple TV they are a tab, and nothing plays while they
  are looked at. Here a film can play beside them: the subtitles'
  language for the next play, the intros and the rest are changed as
  it plays. **What would take the play away is not changed under it**,
  and says so (`SessionModel.isPlaying`): another language makes every
  page anew, and another server ends what plays from this one.
- **A setting that is on or off is a switch**, named for what it turns
  on, where the Apple TV has a sentence and a button that changes it;
  the sentence stands under the switch.
- **Not a Mac's settings**: the search's keyboard (a Mac has its own)
  and the TV set's frame rate (there is no set).
- **What is not made yet stands in its place, dimmed**, so that nothing
  moves when it comes.
- **The words say "Mac", and name a keyboard's keys.** Every sentence
  that names the device, or a key of the remote, is made for the one
  the app runs on ("Pair this Mac", "Esc: watch the credits"); see "The
  languages" in the Apple TV app's README. **And what a hand does is
  said of a pointer and a keyboard**: a poster is right-clicked where
  the Apple TV's is held, a button is clicked where it is pressed, and
  whoever is still there touches the keyboard or the pointer and not a
  remote. No sentence of the Mac's phrasebook speaks of holding, of a
  press, of Menu or of the centre, in either language, and a test of
  the package holds that.
- **A title's logo too dark for the ground is drawn in white**, as on
  the Apple TV: the catalogue's logos were drawn for whatever page they
  came from, and a black one vanishes on a dark picture. The rule and
  the look at the picture are the package's (`LogoInk`); each app keeps
  what it found, a picture once.

## How it is built

Two layers, as the Apple TV's app, and the same rule for each: a view
renders its model and tells it what somebody did, and holds no logic; a
screen model sees no adapter.

**`packages/apple-kit`**: everything that is not a view, shared with
the Apple TV's app. Nothing in it knows which device it runs on but the
phrasebook, which is told (`Device`). **`packages/apple-player`**: the
playback engine, shared likewise; it alone names libmpv.

**`macOS/`, the app target: views and wiring.**

| folder | what is in it |
|---|---|
| `App/` | `EcranApp` (the entry point: the one window, and the one place that says which server the app speaks to, by the `ServerJoining` it hands on), `Dependencies` (the composition root: the one place that names an adapter, the server's excepted, which it is handed), `RootView` (the page that joins a server until there is one, the app after), `MainView` (the side bar and the open section's page, the pages opened over it, and a play over all), `Route` (those pages, how one is asked for, and how a film's or an episode's versions are), `StartPlay` (how a page asks for a play), `PosterVerbs` (what a poster's menu does with its title), `ThisApp` (what the build says of itself: its version, what it tells a server it is, the Mac's name), the stderr log |
| `Features/<page>/` | the views of one page each: `Setup` (finding a server, the code that pairs, the page of a server that took this Mac back), `SideBar` (with what it opens, `SideBarEntry`), `Browse` (the large picture, a row and its arrows, a poster and what a click and a right-click on it do, what continues, the tile of what was finished), `Search` (the side bar's field, and what was found), `MyList`, `Watched`, `History` (the plays of whoever is watching, as the server keeps them, and a line of them), `Profiles` (who is watching, and the sheet that adds or changes a profile), `Settings` (the window, the subtitles, the history shared with other devices and its sign-in), `Title` (a title's page, a season's episodes, a film's facts), `Versions` (the sheet that lists them), `Player` (from the click to the picture, the player, its bar, what it says over the picture, the corner's offers, the tracks to choose from), `Acknowledgements` (the window that says what others wrote, and `AcknowledgedFiles`, which reads the folder it is said from), `ServerPages` (the window of the server's own pages, and the system's web view under it) |
| `Engine/` | the Mac's own side of a play: `SystemPlaybackHost` (the screen kept awake, Now Playing, the keyboard's play and pause key); that there is no TV set to ask is the kit's `NoDisplay`; `PagesStores`, which takes away what the pages of a server the Mac left kept here; and `TheInstaller`, the way to the installer inside the app, which hands over what it is handed and decides nothing |
| `DesignSystem/` | what the pages share: the brand (below), the sizes, a picture from the catalogue and where pictures are kept, a title's logo, its wide picture and the line of facts under its name, a thin line for how much has played, a profile's picture, an address as a picture for a phone's camera, the note a page shows in place of content it could not have |
| `Assets.xcassets` | the app's icon and the accent colour, written whole by `Config/make-icons.swift` from the brand's file (`pnpm --filter @ecran/mac icons`), never by hand |

**`Installer/`, the installer's target**: one file, which starts the
package's `InstallerProgram` ("A newer version", below). It links the
package's `Releases` and `Installer` and nothing else of it.

- **Every page is SwiftUI.** AppKit is for what SwiftUI has no way to
  do, each use named here when it is made. There are five. Two are
  the surface mpv draws into: `MPVSurface` of the player's package (a
  view controller with the Metal layer mpv is handed, which it scales
  and places in its view), and `SurfaceHost`, which shows it in the
  player's page. The third is `TheWindow`: whether the app's window is
  in full screen, and going there and back from a key, a double click
  or Esc; the window kept to a film's shape while one plays; its three
  buttons faded with the player's bar; and the pointer hidden when the
  bar goes, until it next moves (`NSCursor.setHiddenUntilMouseMoves`),
  only where it rests over the window of the app in front. The system
  brings it back at its first move, so the app cannot leave it hidden.
  SwiftUI's own word for a hidden pointer is not used: under it the
  pointer stays hidden outside the window too, over every other app's,
  for as long as this app is in front. The fourth is the system's web
  view under the server's own pages (`ServerPagesWeb`, WebKit's
  `WKWebView`): SwiftUI's own is of a newer system than the oldest the
  app runs on. The fifth is the app's delegate (`AppDelegate`): that
  the app is asked to quit, in time to answer "not yet" while the
  installer is handed a newer version, and that it is in front again,
  whichever window is; SwiftUI says neither of an app.
- **The brand is read, not written again.** The app carries two files
  of [packages/brand](../../../packages/brand): `brand.json` (the colours
  and the mark's numbers) and `wordmark.json` (the word's outlines).
  `BrandFiles` reads them, `BrandMark` draws the mark on its tile and
  `BrandWord` the word, at any size. The word is never set in a font.
- **What the app says of what others wrote is a folder it carries**,
  `Acknowledgements` in its resources, put together by `project.yml`
  from where the repository keeps each part: the app's own words and
  list (`Acknowledgements/ABOUT.txt`, `pieces.json`, in this folder),
  Ecran's licence and notice, the licence of the typeface and of what
  the pairing's arithmetic was ported from, and
  [the player's package's](../../../packages/apple-player) `Licences`
  whole: the list of what it links and each licence's text, as the
  library's own source has it. `AcknowledgedFiles` reads the folder and
  the window draws it; a text that is not there is left out. Nothing of
  it is written in Swift, and a library that changes changes files.
- **Each app has a composition root of its own.** The Apple TV's names
  what an Apple TV has (the row on its home screen, the TV set matched
  to a film); this one names what the Mac's pages need so far. What a
  root wires is checked by the compiler, and the rules it wires are in
  the package once.
- **A picture from the catalogue is decoded away from the screen's own
  thread and kept in memory** (`ImageStore`), as on the Apple TV: a
  card that scrolls back into view asks nobody again.
- **A view says what it shows in its name**
  (`accessibilityLabel`), for whoever cannot see it and for the app's
  spec: the picture of a play is "Night of the Living Dead, Paused,
  0:41", and an episode's names the episode between the two. macOS
  hands on no value of an element that is neither words nor a control,
  so the place is part of the name.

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

## Where the code is typed

A device is paired by a code typed at the server's own pages, and since
the server shows those in plain HTTP to its own machine alone ("The
server's own pages", below), the page with the code cannot point a
browser at the server's address on the home's network: a browser there
is turned away. **A Mac that is not paired yet shows none of the
server's pages itself**: it holds no key of the server's, and could not
tell it from another that answers in its place.

- **Which page shows is the kit's rule** (`CodePlace`, of the address
  the server was chosen at), and the view draws what it says. At a name
  with a certificate the page is as a browser anywhere opens it. At an
  address of the home's nothing on the page leads a browser to that
  address, and a test of the kit holds that.
- **Whether this Mac is the server's own machine is read from the Mac's
  own addresses** (`OwnAddresses`, by the kit's `SystemAddresses`, which
  the entry point hands the page): the system's list of its network
  interfaces, which a sandboxed app is handed. Nobody on a network is
  asked, and no entitlement is added for it. The loopback is this Mac
  whatever the list says; **a name is not looked up**, so a server
  chosen by a name of the home's (`server.local`) has no button, and the
  words stand alone.
- **The button opens `http://localhost:<port>/devices/pair`**, the port
  the server was chosen at: nothing leaves the Mac. A server that
  listens on one address of the machine alone and not on its loopback
  does not answer there; the address in words is then wrong too, and
  whoever set it so knows where their server answers.
- **The app does not know whether whoever runs the server let its pages
  through in plain HTTP** (`ECRAN_PLAIN_PAGES=home`), and asks nothing
  to find out: the page says the ways that are open on every server.

## The server's own pages

The server draws the pages its owner manages it by, and shows them in
plain HTTP to a browser on its own machine alone: from another machine
the owner's password would cross the home's network readable, and a
browser there is shown the ways in and no page
([encryption.md](../../../docs/spec/encryption.md), "Plain HTTP is
refused to a browser on another machine").
**The app shows the same pages encrypted, and sure of who answers**,
since it holds the server's key from its pairing. Nothing of the server
is changed for it, and the app reads nothing of a page.

- **What an app is handed is the kit's `ServerPages`**
  (`ServerWays.pages(on:)`): where the first page is (`https://` and the
  address the Mac was paired at), the key whoever answers is held to,
  the server's name, and the name of a store. A link that opens nothing
  has none, and neither has a guest's Mac (`Dependencies.managedServer`,
  by `ProfilesModel.isAGuests`).
- **Everything the web view is asked is put to the kit's rule**
  (`PagesRule`, through `ServerPagesModel`), and nothing is opened that
  it did not take:
  - **who answers**, before anything is sent, at every connection the
    web view makes: the certificate is taken only where its key is the
    pairing's. Another is sent nothing, and the app is told as it is
    told for a play (`SessionModel.anotherAnswers`). At a name with a
    certificate, which a Mac paired through a proxy holds, the system
    judges the certificate as a browser does;
  - **every address a page, a link or an answer asks for**: the
    server's own, over `https://`, is opened in the window. Plain HTTP
    is opened nowhere, the server's own least of all: nothing of the
    system's refuses it in a web view at an address of the home's. An
    address of somebody else's is no page of the server's: it is handed
    to the Mac's browser when it was clicked, and goes nowhere when a
    page asked for it by itself.
- **What the pages keep on the Mac is the owner's sign-in, in a store
  that is that server's alone** (`WKWebsiteDataStore`, named by
  `ServerPages.store`, which is made of the server's key). A cookie is
  kept by a host without its port: in one store for all, a server's
  sign-in would be sent to the next server paired at the same address.
  It lasts as long as the server lets a sign-in last, as in a browser,
  and "Sign out" on the page ends it. **A server that is forgotten or
  replaced, or that took this Mac back, leaves none behind**: every
  store but that of the server the Mac is paired with is taken away as
  the app starts and whenever the server is another (`PagesStores`, by
  `PagesRule.left`). The store of a server another answers for
  meanwhile is kept, since nothing of that server is forgotten. A run
  apart takes none away: the stores are the app's, not a run's.
- **The web view is set up for what the pages are** (`ServerPagesWeb`):
  the pages run no script, so the web view runs none; it says what the
  app says it is to a server (`Ecran-macOS/<version>`); and the
  system's check of an address against a list of harmful sites, the one
  thing a web view asks of somebody else by itself, is off, since the
  one address it opens is held to the server's key.
- **Nobody but the server is asked anything.** The pages fetch nothing
  from elsewhere, which their own policy forbids. What crosses the
  home's network is encrypted: whoever listens there sees that this Mac
  speaks to the server, when and how much, and nothing of what.

**What was run, and what was not.** What a web view does with the
server's pages was run before any of this was written, by a bare app
with the same settings, on a Mac in the sandbox and in the hardened
runtime, against the stage: the pages and their forms over a connection
held to the key, another key refused before a request, the sign-in kept
over a start, and a cookie of one server sent to another on the same
host where the two shared a store. **The window itself was seen by
nobody**: its part of the spec is written and was not run, and nobody
typed a password into it or clicked a link that leads elsewhere.

## A server with no owner

A server that was just installed has no owner, and says a long word
once as it starts. A browser on another machine is not shown the page
where it is typed: the word and the new password would cross the home's
network readable. **From the app neither does**
([first-start.md](../../../docs/spec/first-start.md), "From an app").

- **A server is asked whether it has an owner once it is clicked, and
  never before** (`FindServerModel`, by the kit's `FirstStarting`): the
  list marks no server as new, and no server on the network is asked
  anything until somebody chose it. One that says nothing of it is
  paired by a code, as ever.
- **The word's page stands in the code's place** (`FirstStartPage`,
  over the kit's `FirstStartModel`): "Make this server yours", a field
  for the word, the system's own "Paste", "Continue" and "Choose
  another server". The word is taken in either case, with or without
  its dashes. **"Continue" is dimmed until a whole word stands**: a
  slip of the hand is caught by the app, and costs none of the
  server's ten tries; a whole word that is wrong costs one.
- **The word is proved, never sent** (`EcranFirstStart`): the pairing's
  proof, over what the server kept of the word. What answers and does
  not prove that it holds the word is sent nothing more, and the page
  says one sentence for a wrong word and for something that answered
  in the server's place, since the two cannot be told apart. A server
  that takes no word any more says so, and is asked again every few
  seconds: started again, it takes a word again; made somebody's
  elsewhere, its code is shown.
- **A proof that holds has paired this Mac, the server's first device,
  and what is kept of the server is kept at once**
  (`Dependencies.began`), before any page of the server's is shown: a
  server pairs one device by its word, and an app that was quit before
  the password was chosen would otherwise have lost it. The library
  opens, empty.
- **The owner is made at the server's own page, in the window of its
  pages** ("The server's own pages", above), which opens by itself at
  that page, over TLS held to the key the proof handed over, the word
  in the page's field. The password is typed into the server's page:
  **the app reads none of it.** "Done" in that window's bar closes it
  for the library.
- **The word goes from the field into the proof and into the one
  address that page is opened at, and into nothing that is kept**: no
  preference, no line of the log, no Keychain item. The field is
  emptied once the word was proved; the address is handed once to
  the window that shows that page (`Dependencies.serverPagesModel`),
  and is in nothing that outlasts it. The server's pages ask that
  nothing of them is stored (`Cache-Control: no-store`); what the web
  view's store holds on the disk after a first start was looked at by
  nobody.
- **Over that page the app says one line of its own, about a password
  manager** (`ServerPagesModel.saysOverThePage`): that a password is
  made in the manager and pasted into both fields, since nothing
  offers one in that window. To macOS a page an app shows is no
  browser's: a manager is offered such a page by itself only for a
  domain the app has proved its own, which a home's address cannot be.
  The line is told by the page's address alone, since the app reads no
  page (`PagesRule.makesTheOwner`): it stands over the first page and
  over that page sent back with a slip, and is gone for good once
  another page of the server's came.
- **"Paste" is the system's own button** (SwiftUI's `PasteButton`): the
  app is handed what is pasted on that press, and reads the clipboard
  at no other moment, so macOS asks nothing about it. Its word is the
  system's, in the system's language, whatever the app speaks.

**A first start that is left before the password** leaves this Mac
paired with a server that has no owner. "Manage this server…" then
opens the server's first page with an empty field: the word is typed
there by hand, since the app kept none, and the app's line about a
password manager is not over it.

**What was run, and what was not.** The kit's way from a word to a
paired device and to the server's page is run against a server left at
its first start, by the package's tests (`NoOwnerStageTests`), with
another word, the server's own, and a second device after it. **The
page and the window after it were seen by nobody**: their part of the
spec is written and was not run, no hand typed or pasted a word into
the app, and no password was chosen through it.

## A newer version

A release of Ecran for a Mac asks the update feed whether a newer
version of itself is out, fetches that version's image, and has it put
in its own place by its installer: on a press, or when it is quit
anyway. Three parts, each under its heading: the installer, which
trusts nothing the app says (here); what asks, fetches and hands over,
which is the package's ("What asks, fetches and hands over"); and what
the app itself does with them, which is wiring and a page ("In the
app"). **Nobody ran the whole**: what was run, and what was not, is
said at the end of each part.

The app is in the sandbox and cannot write where it is installed. A
newer Ecran is put in its place by a program of the app's own that is
outside the sandbox: the installer, `EcranInstaller`, a service in the
app's bundle (`Contents/XPCServices/EcranInstaller.xpc`; the target
`Ecran-macOSInstaller`, whose one file is `Installer/main.swift`). The
system starts it for the app that asks and for no other program, and
ends it with that app. It is signed with no entitlement at all, which is
what leaves it outside the sandbox; the app is given no entitlement more
to reach it.

```
 Ecran, in the sandbox
     │  hands over: a release's list · its signature · the image, as a
     │  file that is open
     ▼
 the installer, outside the sandbox, finds itself:
     where the app is · who signed it · which version it is ·
     which program asked (the other end of the connection)
 and holds, in this order:
     the list        signed by a key of the project's, for a release
     the version     newer than the one installed
     the image       the list's own line of it: its size, its SHA-256,
                     as its bytes are copied into a folder of the
                     installer's own
     the app in it   signed by the team that signed this installer, as
                     a Developer ID's; and the installer in it as well
     │  the app is copied beside the installed one, and its own
     │  installer is started:  install <the app> <the program> open|leave
     ▼
 the newer app's installer
     waits for the program that asked to end, then for nothing to run
     from the installed app; puts its app in that one's place; after a
     press, opens what stands there
```

- **It trusts nothing the app says.** What the app hands over is three
  things, and each is held by the installer itself; where the app is,
  who signed it, which version it is and which program must have ended
  are the installer's own to find (`InstallerAnswers`, in the package's
  `Installer`). An app that were made to ask for something else could
  have a real, newer release of Ecran installed, and nothing besides.
- **The list is the project's by its signature, and nothing of a list
  that is not signed is read as one** (`Install.line`). It is held as
  the server holds one: OpenSSH's own way of writing a signature,
  Ed25519, one of the project's keys, for a release and no other use
  (`ReleaseSignature`, `ReleaseKeys`, `Release`, in the package's
  `Releases`). The keys are the server's own lines, and a test of the
  server's holds the two equal; both read a list, a version and a
  signature by the same vectors
  ([packages/contract](../../../packages/contract/README.md), "A
  release's list, and its vectors").
- **A version newer than the one installed, and no other.** The app's
  version whole is a key of its bundle, `EcranVersion`, which a
  release's build writes: the system's own two keys say three numbers,
  so two betas say the same there. A signed list of long ago installs
  nothing, and an app that is no release installs nothing.
- **The image is the list's by its line.** The installer writes the
  image's name itself from the list's version
  (`ecran-<version>-macos.dmg`) and takes the list's line of that very
  name. As many bytes as the line says are copied from the file it is
  handed into a folder of the installer's own, hashed as they are
  copied, and never one more (`Bringing.take`). **What is opened is that copy**: whoever handed
  the file over cannot change it after it was held.
- **The app in the image is run only once the system says who signed
  it** (`AppSignature.holds`): Apple's own chain, a Developer ID's, the
  team that signed the installer that runs, under the app's identifier;
  and the installer in it the same, under its own. So a key of the
  project's that were taken installs nothing on a Mac by itself: the
  list's signature and Apple's are two keys. A build nobody signed for
  a team has no team to ask for, and installs nothing.
- **The place is taken by the newer app's own installer**, as the app
  that starts the server on a Mac does it
  ([docs/spec/on-a-mac.md](../../../docs/spec/on-a-mac.md), "A newer
  version"). The newer app is copied beside the installed one as
  `.Ecran (coming).app`, and its installer is started with its one
  word, `install`, the app whose place it takes, the number of the
  program that asked, and `open` or `leave`: it opens what stands there
  after a press, and nothing after a quit. It moves an app of the app's
  own name, in the folder it stands in, and nothing else
  (`Install.Asked`); each move is a rename in the one folder, and the
  old app is put back where the newer could not be moved there
  (`Swap.exchange`).
- **It is a program of its own that waits, and not the service.** The
  system ends an app's services with the app. The program is started
  in a session of its own, with no environment and none of the
  service's open files (`Bringing.start`), and is given a minute for
  the app to end.
- **An app is not taken from under a program that runs from it.**
  Where Ecran is open twice, or open for somebody else who is signed
  in to the Mac, the installer waits ten seconds more and then moves
  nothing (`Swap.take`, `Swap.running`): the next try finds out anew.
- **Where the app cannot be replaced it is told of a newer version and
  installs none** (`Install.canReplaceItself`, `Install.Here`): opened
  from its image, never moved by hand since it was downloaded, or in a
  folder its person cannot change. Nobody is asked for a password.
- **No dependency.** It is the package's own code, with the system's
  tool for a disk image (`/usr/bin/hdiutil`, by its whole path, the
  image opened for reading alone and in no window).
- **What of this was run, and what was not.** The rules and what
  carries them out are held by the package's tests, on a Mac: a
  signature and a list by the vectors; an image made by the system's
  own tool handed over, copied, opened, and the app in it left beside
  the installed one only where it is held; the exchange; the wait. How
  the system treats such a service was tried in an app put together
  for it and signed by nobody: an app in the sandbox reaches a service
  in its bundle that is not, with no entitlement more; the service is
  ended with its app; a program the service started goes on, and sees
  the app end; two apps that are open each have a service of their own,
  and each sees every program that runs from the app, of another
  account too. **Nobody ran the installer in a signed, notarized app,
  and nobody ran the whole**: no release of Ecran was put in another's
  place by it.

### What asks, fetches and hands over

It is in the package (`UpdatesModel`, in `Presentation`; its rules and
its ports in `Releases`; its adapters in `Updating`), held by the
package's tests; the app's settings draw what it says ("In the app",
below).

- **The app asks the update feed itself, and not its server**: a Mac
  that is paired with no server, or whose server is no release, hears
  of a newer Ecran all the same. It reads the newest stable release's
  list, and the newest beta's too where it follows the betas or is one,
  at the addresses a server reads them at
  ([docs/spec/releases.md](../../../docs/spec/releases.md), "A newer
  version").
- **The feed's host is told nothing of the Mac.** The ask says that an
  Ecran for a Mac asks (`Ecran-macOS (https://ecran.live)`), and never
  which version runs; no cookie is kept, and an answer that sends on to
  another address is not followed. **What the host sees is the address
  the Mac asks from, when, and whether it asks for the betas too; and,
  where a newer version is fetched, which version that is.** A laptop
  asks from whatever network it is on.
- **Once a day, however often the app is opened**: when it last asked
  is kept. An ask that learnt nothing is made again after an hour, and
  "Ask now" asks a minute after the last ask at the soonest.
- **Nothing of an answer is read before its signature holds, and
  nothing of one that is not held is kept** (`UpdateFeed.read`): the
  same keys, the same reading of a list and the same rules as the
  server's, so a feed that is somebody else's for a day says nothing
  here. A list is taken only at the address of its own kind, and never
  an older one in the place of one that was held. What was held is kept
  as it came, and held to its signature again when it is read back.
- **The image is fetched from the feed's host and kept only where it is
  its line of the signed list**: never more bytes than the line says,
  under no release's name while it comes, and under its name once its
  size and its SHA-256 are the line's. One file at the most; it goes
  once it is installed, or another version is the one to be had. The
  installer holds it all again, and trusts none of this.
- **What somebody chose is this Mac's own**: what to be told of (every
  release, security fixes only, nothing), the channel, whether a newer
  version is fetched by itself and whether it is installed when Ecran
  is quit. It is kept in the app's preferences, told to no server, and
  follows no person to another device. Until somebody chooses, the app
  follows the kind of release it is itself, fetches by itself and
  installs at a quit.
- **A fault of security is said whatever was chosen but "Off"**: the
  app is held to the list's lowest safe version as a server is.
- **A version is installed at a quit once.** The try is kept before
  anything is handed to the installer; the app that opens after, and is
  still the older one, says so and does not try that version at a quit
  again. The button tries as often as it is pressed, and never while
  something plays.
- **Where the app cannot be replaced** (the installer's own answer) it
  tells of a newer version and fetches nothing; a build that is no
  release, or that nobody signed, asks nobody.
- **What of this was run.** The package's tests hold all of it against
  doubles and a host of their own on the loopback. The adapters were
  run once against the feed itself, from a program put together for
  it: the stable releases' address answered that there is none, the
  newest beta's list was held to its signature, a file of that list
  came whole and was its line, and the same file asked for with a line
  one byte short was refused. No app did any of it.

### In the app

The app makes one model of it (`Dependencies.updates`) and draws what
that says; it decides nothing of a newer version itself.

- **Which version the app is** is the key `EcranVersion` of its bundle
  (`ThisApp.release`), which a release's build writes. A build from the
  repository has none: it is the version of no release, asks nobody,
  and its settings say so in one sentence.
- **The way to the installer** is `TheInstaller` (`macOS/Engine`): the
  service of the app's own bundle, by the app's identifier and
  `.installer`, a connection an ask, ended once it is answered. **An
  ask is answered exactly once** (the kit's `AnsweredOnce`): by the
  installer, by the connection's failure, or by the end of the time it
  is waited for, which is ten seconds for how the app stands where it
  is and two minutes for an install; and on whatever thread that is.
  It reads nothing of what it hands over.
- **The feed is asked under whichever window shows, and under none**:
  the entry point starts the look as the app starts
  (`Dependencies.lookForANewerVersion`), which asks the installer once
  how the app stands where it is and then has the model look every
  minute; the app coming to the front has it look too
  (`AppDelegate`). When the feed is in fact asked is the model's: once
  a day.
- **The image is kept in the app's caches** (`Library/Caches/updates`
  of its container), since it can be fetched again: one file at the
  most. Where the system took it away meanwhile, the next start finds
  none and fetches it again; a quit then installs nothing.
- **The settings' part draws the model's lines, each where the model
  has one** (`UpdateSettings`): a line that is not said is not drawn,
  the button that installs is dimmed where the model says a press may
  not install now, and a choice that is changed is handed to the model
  whole. The two boxes are there only where the installer said that it
  installs here. "Check for Updates…" and the side bar's line ask the
  settings for that part (`Dependencies.showsUpdates`), which the
  settings' window scrolls to once it shows.
- **The quit** (`AppDelegate.applicationShouldTerminate`). Where a
  quit installs (the model's `atQuit`: that was chosen, a version is
  kept, and it was not tried at a quit before), the app answers "not
  yet", hands the newer version to the installer, and ends once the
  installer answered: the system ends the installer with the app, so
  an app that ended at once would have handed it to nobody. **The
  quit is answered through the run loop, never through the main
  actor**: while a quit waits, AppKit runs the run loop inside the
  call that asked, and where that call came from a block of the main
  queue the queue runs nothing more. An app put together to try it
  hung so, and ended where the answer came through the run loop. A
  quit that installs takes as long as the installer takes to hold and
  copy the newer app, some seconds, and two minutes at the most.
- **"Install version … and restart"** hands the same over with the
  word to open what then stands there, and ends the app; the quit that
  follows has nothing more to hand over.
- **A run apart (`-apart`) is no release, whatever its bundle says**:
  it asks nobody, so no version is ever ready in it, and nothing is
  installed over the app as it is used on that Mac; its folder for an
  image is its own. Its installer is asked how the app stands all the
  same, which reads and changes nothing. The spec therefore sees the
  one sentence of a build that asks nobody, and none of the rest.
- **What of this was run.** The app was built. **Nobody ran it**: no
  page of it was seen on a screen, the app's way to its installer was
  not run in this app (an app put together for it reached such a
  service), and no quit of this app waited for an installer. The
  spec's part is written and was not run.

## What the app may do on a Mac

It runs in Apple's sandbox from its first build
(`Config/Ecran.entitlements`, written by `project.yml`): it reaches its
own container, and what an entitlement names. There is one: it connects
out (`com.apple.security.network.client`), to its server, to the
catalogue, to the update feed where the app is a release ("A newer
version", above: `updates.ecran.live`, told nothing of the Mac), and,
where the build names a Trakt app and a profile signed in, to Trakt.
Nothing connects to it, and it opens no file of the Mac's.
An entitlement is added with what it is for.

**One program of the app is outside the sandbox, and has no
entitlement**: the installer ("A newer version", above), which can
write where the app is installed, and does one thing there. The app
reaches it as the service of its own bundle that it is, which takes no
entitlement; nothing else on the Mac is connected to it.

- **The local network.** The app looks for `_ecran._tcp` there
  (`NSBonjourServices`), and macOS asks once whether it may. The list
  of servers is what that look finds; an address can be typed whatever
  it finds.
- **The server it joined** is kept in one Keychain item under the
  app's identifier, as on the Apple TV: its address, its key, and the
  device's credential, which is in no preference, no log and no
  address.
- **A profile's account at Trakt** (its pass) is in the Keychain too,
  under the app's identifier, a profile each; what the profiles are and
  what each watched is in the app's preferences, in its container.
  **Who the profiles are is told to a server that keeps profiles** (an
  id, a name, a colour's number, a picture's name), **and where each
  profile's films and episodes stand to a server that keeps that**: the
  title's id, the second it stands at and its length, how long ago, and
  no name of anything.
- **The owner's sign-in at the server's own pages** is kept by the
  system's web view in the app's container, a store a server ("The
  server's own pages", above). The owner's password is kept nowhere.
- **The clipboard, to read, on one press**: what is pasted into the
  field of a server's word, by the system's own paste button ("A
  server with no owner", above). Nothing is read from it at any other
  moment, and nothing is written to it.
- **What somebody chose of the app's own updates**, what the update
  feed last gave and when it was asked are in the app's preferences,
  and are this Mac's own: told to no server.
- **What it can fetch again** (the catalogue's answers, pictures, the
  file of a play, a newer version's image, its log) is in its
  container's caches. A play's file
  is the downloader's, as on the Apple TV: mpv reads it from there and
  is itself never on the network.

## Build and run

Xcode, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) for the
project. macOS 15 or newer.

```bash
# In apps/client/mac. xcodegen makes Ecran.xcodeproj from project.yml, and is
# run again after adding or removing a file.
xcodegen
xcodebuild -project Ecran.xcodeproj -scheme Ecran-macOS \
  -destination 'platform=macOS' -derivedDataPath build/DerivedData build
open build/DerivedData/Build/Products/Debug/Ecran.app
```

The first build fetches MPVKit, which is large.

A build is signed to run on the Mac that built it, by no team
(`Config/App.xcconfig`): nothing is registered anywhere for it, and it
opens on no other Mac. A team's own settings go in
`Config/Local.xcconfig`, which is not kept in git.

**History on other devices** is shared through Trakt, as on the Apple
TV (its README, "History on other devices, through Trakt", has what is
told and what is read back): a profile signs in by a code, in the
settings, and from then on what it plays here is told, and what it
finished or left on another device is in this Mac's "Continue watching"
and its history. It needs an app registered at Trakt by whoever builds:
its client id, which is no secret, in `Config/Local.xcconfig`
(`TRAKT_CLIENT_ID = …`). A build that names none tells nobody and reads
nothing, and its settings say so.

Two launch arguments, for a run from a terminal or from Xcode:

| argument | what it does |
|---|---|
| `-pairWith 127.0.0.1` | opens the page with the code at once, for the server at that address |
| `-forgetServer 1` | begins with no server: what the Keychain keeps of one outlives the app's removal |
| `-apart spec` | a run apart: what it keeps (the server it joins, who watches, what was watched, and what the system keeps of its window: where it was, how its side bar stood) is kept under that name, beside the app's own, and begins with nothing. The name is letters and digits |

The app's log is on stderr, and in `Library/Caches/logs/app.log` of its
container (`~/Library/Containers/live.ecran.app/Data`). It is English
whatever the app speaks.

## A build for other Macs

`tools/release.sh mac-app` is the one way a build for other Macs is
made: `Ecran.app` for both of a Mac's processors, in a disk image,
`ecran-<version>-macos.dmg`, which is a file of a release and a line of
its list ([docs/spec/releases.md](../../../docs/spec/releases.md)).

```bash
tools/release.sh mac-app 0.1.0 <the folder a release was built into> "Developer ID Application: …" <a profile>
```

```
 a clean clone of the commit that is checked out
     │  Xcode's Release build, for arm64 and x86_64, with the packages
     │  the kept Package.resolved names; signed by nobody
     ▼
 held:  one program and one installer · both processors · the two
        identifiers · the version · the licences of what it links,
        each text
     │  signed from the inside out with a Developer ID: the hardened
     │  runtime, a time from Apple's clock; the app with its two
     │  entitlements, the installer with none
     ▼
 held again, as it is signed:  the sandbox · the entitlements the
        repository keeps and no other · no entitlement on the
        installer · the hardened runtime on both · each signed as an
        older Ecran asks of a newer one
     │  Apple's notary; its ticket stapled; this Mac's own gate asked
     ▼
 the image:  Ecran.app · a link to Applications · Acknowledgements
     │  signed, notarized, stapled
     ▼
 its line in the release's list, which is then signed
```

- **From a clean clone, not from the checkout.** What git does not
  keep is not in a clone: no machine's `Config/Local.xcconfig` (a
  team, a prefix, a Trakt app) reaches a release, and nothing an
  earlier build left. The packages are fetched anew, as the kept
  `Package.resolved` names them and at no newer version.
- **Signed after it was held, by what the command line names.** Xcode
  signs the build for nobody. The script then holds the app, and signs
  it itself, as it signs the server's app: the Developer ID and the
  notary's credential are in a keychain (`xcrun notarytool
  store-credentials <a profile>`) and in no file here. **A release's
  image is made by the CI**, on a Mac of its host's, in a keychain that
  is made for the run and named after the profile, and taken away after
  it ([docs/spec/releases.md](../../../docs/spec/releases.md), "How a
  release is made").
- **What Xcode leaves of each library is signed first.** The libraries
  are linked into the app's one program; of each, Xcode still puts a
  small framework with no code of the library's into the app, and a
  notary wants every one of them signed, before the app that holds
  them.
- **In the sandbox and the hardened runtime, with the two entitlements
  and no exception.** The signature is read back and held to
  `Config/Ecran.entitlements`: an app that came out with another
  entitlement, or with none, is not handed on. **The one thing that
  wanted an exception was given none**: mpv's own Lua scripts, which
  make machine code as they run, and which the runtime ended the app
  for at its first play. The app uses none of them, and the player
  starts none
  ([the player's README](../../../packages/apple-player/README.md), "On
  a Mac"). It is the spec, driving a build for other Macs, that holds
  this: a build for the Mac it is made on plays either way.
- **The installer is signed with no entitlement, and held to that.**
  It is what puts a newer version in the app's place ("A newer
  version", above), and is outside the sandbox only because its
  signature names none: the script signs it so, reads the signature
  back, and refuses an installer that came out with any.
- **A release's app is one an older Ecran would take.** Where a
  Developer ID signs, the app and the installer in it are held, as they
  are signed, to the very words an older installer asks the system of a
  newer app (`Install.requirement`; a test of the package's holds the
  script's words equal to them).
- **`none` for the profile** sends nothing to Apple. The image is then
  `not-notarized-….dmg`, opens on the Mac it was made on and on no
  other, and is written into no list: for trying the word.
- **The app it is to Trakt is named by whoever makes the release**, in
  `TRAKT_CLIENT_ID`, as the identifier's root is in `BUNDLE_ID_PREFIX`
  (`live.ecran` unless it says another). The repository names no Trakt
  app: a release made with none shares no history, and its settings
  say so.
- **The version is the release's**, written into the built app; what
  `project.yml` names is the version of a build that is no release. A
  bundle's own two keys say three numbers, and the version whole is
  written under `EcranVersion`, which a build that is no release does
  not have.
- **The app says what it holds of others, and the image says it
  again**: the folder `Acknowledgements` is in the app's resources and
  beside the app in the image, with the commit the app was built from.
  The script refuses an app that lacks a text its list names.
- **No second machine wrote any part of the image.** The server's
  image holds two programs that anybody who builds the commit writes to
  the same bytes; nothing in this one is such a file. It is Xcode's build on
  the one Mac, with libraries the MPVKit project built and published,
  held to the hashes its package names. That the image is the
  project's is what the list's signature says; that it is this source,
  nothing here shows a stranger.
- **An optimised build is another build than a test's.** The optimiser
  has refused code that every other build took. So the CI's Mac job
  builds the package as a release does, and a release is not the first
  to find such a thing.
- **What of this was run, and what was not.** The word was run to its
  end with `none`: the build for both processors, the signatures, the
  image, and each hold, which was shown to refuse what it is there
  against (a build that is no release's, an app without one licence's
  text, another Trakt app or identifier than was asked for, a checkout
  with a change). The app in that image is, to the Mac's own gate, an
  unnotarized Developer ID's. **That app, taken out of its image, was
  then driven by the spec whole**, on the Mac that made it: it pairs
  and keeps what it joined, shows the library, plays in the hardened
  runtime, and every test of the spec passes against it. **What asks
  Apple's notary was run by nobody**: the lines that send the app and
  the image, staple the ticket and ask the gate. So no image was opened
  on a second Mac. And whether macOS asks about the local network for
  an app so signed was seen by nobody: the spec joins a server at the
  Mac's own address, which is asked about by no question.

## The end-to-end spec

`UITests/PlayTests.swift` drives the app itself, as a person does and
with nobody's hand, against a real server:

1. the page with the code comes, and says "Pair this Mac"; the stage
   runs on this Mac at an address of its own, so the page names the two
   ways to the server's pages, the second at `http://localhost:` and the
   stage's port, and has "Open the server's page", which is not clicked:
   it would open the Mac's browser;
2. the server's owner types the code at the server, and the library
   comes, with the server's collection as a row of it;
3. a right-click on the collection's film, then Play: the picture
   comes, and time passes in it;
4. Space pauses, and the place stands still;
5. the pointer over the line is shown the scene there, with its time,
   and the film does not move; a click in the middle of the line goes
   to the film's middle, and Space plays on from there;
6. Esc leaves, and the library is back;
7. the film is first of "Continue watching", and a click on it takes it
   up where it was left.

And of a series, in a run of its own:

1. Play on its poster is its first episode, for somebody new;
2. while the intro that the file names plays, the corner offers "Skip
   intro", and a click lands where the intro ends;
3. in the credits that the file names, the corner offers the next
   episode and counts down;
4. nobody presses anything, and the second episode begins by itself,
   at its beginning.

And of a play's keys and the menu bar, in a third:

1. with the library in the window, View offers its sections and
   Playback offers nothing;
2. the window takes the film's shape, and the film has it whole; the
   right arrow goes ten seconds on, once, and the picture's side
   says "+10 s"; the left arrow goes back;
3. the down arrow takes the sound a step lower, and the bar comes with
   its slider, which says so; M silences it, and M again ends that;
4. Playback offers what a film can do and dims what it cannot ("Skip
   Intro", "Next Episode", "Watch the Credits", "Subtitles"); "Pause"
   pauses, and "Play" stands where it was;
5. under a play View's sections are dimmed;
6. F takes the window to full screen, where the film has the screen;
   Esc brings the window back, and the film plays on in it, whole;
7. the play is left, and a section chosen from View opens.

And of a title's page and its versions, in a fourth:

1. a click on the series' poster opens its page, which names it, and
   whose Play is its first episode for somebody new;
2. its episodes stand under it, and View offers "Back";
3. "Versions" lists what the server has of that episode, and a click
   on the first plays it;
4. over the play, Playback's "Versions…" lists them again, the one
   that plays marked; Esc takes the list away and the play goes on;
5. the play is left, and the page is there as it was; ⌘[ leads back
   to the library.

And of the search, the list and what was finished, in a fifth:

1. "Search" under View gives the field the keys, and its page says
   what to do;
2. letters typed find the title in the catalogue, as a poster, and its
   right-click puts it on My List;
3. ⌘5 opens My List, which has it and says how much is on it; its
   right-click takes it off, and the page says that nothing is on it;
4. the film is played to its last minute and left: the home page has
   the tile "Watched", and a click on it opens the page with the film.

And of who is watching and the settings, in a sixth:

1. the name at the side bar's foot opens the profiles, and "Add
   profile" a sheet with a picture and a name already given; Save
   makes the profile;
2. the server is told behind it: the page that names who is kept, as
   the server's owner is shown it, names the profile (the stage opens
   it for the spec);
3. the new profile is chosen from the same menu: the library comes
   anew, and the foot says its name; it is removed again, once that
   was confirmed, and is gone from the server's page too;
4. ⌘, opens the settings, which say that this build names no Trakt
   app; and, of a newer version of the app, the one sentence of a run
   that is no release and asks nobody: no button asks the update feed
   or installs, the side bar's foot has no line of it, and the app's
   own menu has "Check for Updates…";
5. another language is chosen there, and the side bar says its
   sections in it; English again.

And of what the app says of what others wrote, in a seventh, with no
server joined:

1. "Acknowledgements", in the app's own menu, opens its window, with
   the app itself first: which libraries are under the LGPL, and where
   they are built from;
2. the player is chosen from the list, and its licence's own text is
   beside it.

And of a film left on one Mac and taken up on another, in an eighth.
**Two runs of the app apart, under two names, are two Macs of one
home**: each has its own Keychain item and preferences, and pairs by a
code of its own.

1. on the first, the film is played to its middle and left;
2. the server was told: the page that names who is kept, as its owner
   is shown it, says that one film or episode was left or watched, and
   has no title's id;
3. the second, which joined nothing and watched nothing, pairs and
   opens the library: "Continue watching" has the film;
4. a click takes it up from where the first Mac left it.

And of the history, in a ninth:

1. ⌘6 opens "History", which says that nothing was played yet, and
   whose "Forget all" is dimmed;
2. the film is played to its middle and left: the server's page of who
   is kept says that the profile's history has one play, and has no
   title's id;
3. "History" under View lists the play under "Today", "On this Mac",
   with how far it went;
4. a click on the line opens the film's page, and the way back leads
   to the history again;
5. "Forget" takes the line out: the page says that nothing was played,
   the server's page has no play, and still says that one film was
   left; the home page still offers the film to go on with.

And of the list and what was chosen, on two Macs of one home, in a
tenth:

1. on the first, a right-click on the film's poster puts it on My
   List: the server's page of who is kept says that one title is on a
   list, and has no title's id;
2. in the settings, larger subtitles are chosen and intros gone past
   by themselves; the server's page says nothing of either;
3. the second, which joined nothing and chose nothing, pairs and opens
   the library: ⌘5 has the film on My List, named by the catalogue;
4. its settings have the larger subtitles and the intros gone past by
   themselves;
5. a right-click takes the film off there: the server's page says
   nothing of a list any more.

And of the rows the server's catalogue names and what its search
finds, in an eleventh:

1. the home page, moved down, has "Trending series this week" and
   "Trending films this week", and no row of the app's own list;
2. ⌘2 opens Series, whose rows are "Popular", "New this year" and "Top
   rated", the stage's series on the first of them;
3. ⌘4 opens Anime, whose rows say that they are of anime;
4. the first letters of the series' name, typed into the search, find
   the series and not the film.

And of the server's own pages, in a twelfth, with the password the
stage made up for its owner at that start:

1. the settings have "Manage this server…", and the app's own menu
   the same; it opens a window called as the server is, with the
   server's own sign-in;
2. the password typed there signs in, and the server's overview comes;
   a way of the pages' own opens the page that names who is kept, in
   the same window;
3. the window is closed and opened again: the overview comes with no
   sign-in.

And of a server with no owner, in a class of its own
(`UITests/FirstStartTests.swift`), against a second stage that the
script leaves at its first start, whose word it hands to the spec and
says nowhere:

1. the stage's address is typed, and "Make this server yours" comes in
   the code's place, "Continue" dimmed;
2. a part of a word leaves it dimmed; a whole word that is not the
   server's is answered with one sentence, and the page stays;
3. the server's own word opens the window of the server's pages at the
   page where its owner is made, the word in its field, the app's line
   about a password manager over it, and the library under it;
4. a password made up for the run, typed twice into the server's page,
   makes the owner: the overview comes, and the app's line is gone;
5. "Done" closes the window for the library.

**No picture is kept while the server's word shows**, in the app's
field or in the server's page. Xcode's own recording of a test that
failed would show it: the word of a stage that ends with the run.

**That eleventh, the twelfth and the class of a server with no owner
were written and run by nobody**, and
neither were the lines of the sixth that hold the settings to TMDB's
logo and to what they say of a newer version. What they say was held without a screen: the kit's ways to a
server against the stage (its own pages among them, over a connection
held to its key), the pages' models in the package's tests, and the
logo drawn from the built app's own images.

```bash
pnpm --filter @ecran/mac e2e        # or apps/client/mac/UITests/run.sh
```

**The script starts the server, and then the spec.** The server is
[`ecran-stage`](../../server/core/cmd/ecran-stage) of the server's own module:
the real server and the stand-in plugin on this Mac alone, on ports the
system gives, its owner made, and a control that types a pairing's code
as the owner would at the server's page. Its collection is made up: a
film (a test picture that counts its seconds, three minutes of it) and
the first two episodes of a series (two minutes each, with an intro and
credits named in the file's chapters), each with a quiet tick of sound a
second. What Xcode runs a Mac's UI tests in is sandboxed, and
nothing started from inside it may listen: so the script starts the
stage, tells the spec where it is, and ends it when the spec is over.
Run from Xcode itself, the spec is skipped, and says how it is run.

It takes the pointer and the keyboard for about two minutes, and macOS
may ask once whether UI testing is allowed. It needs Go beside Xcode.
One test alone:
`UITests/run.sh -only-testing:Ecran-macOSUITests/PlayTests/<its name>`.

**It drives a build for other Macs too**: with `ECRAN_APP` set to the
path of an `Ecran.app`, the spec opens that app and not the one Xcode
builds for it. So what is handed on (optimised, in the hardened
runtime, signed with a Developer ID) is held to the same steps as the
build a change is made in.

**It runs the app apart, and in English** (`-apart spec`): what a run
keeps is kept under the spec's own name and begins with nothing. Every
run is a first one, and whoever uses the Mac finds the app as they left
it: the server it is paired with, what was watched, where its window
was. It is also started with nothing of the system's own memory of how
the app was last quit (`-ApplePersistenceIgnoreState YES`): macOS opens
an app in full screen, in a desktop of its own, where it was quit so,
and a spec looks for a window on the desktop in front.

**A run needs the Mac to itself.** The spec's keys go to whatever is in
front, and it brings the app there as each test begins.

**It keeps a picture of the app's window at each step**, with the run's
results (`build/DerivedData/Logs/Test`), whatever the run finds: what is
in the window's bar, or what hangs over the picture, is in no label.
`xcrun xcresulttool export attachments --path <a result> --output-path
<a folder>` writes them out. Xcode keeps beside them, of a test that
failed, a recording of the screen whole, with whatever else was on it:
it stays in that folder, which git does not keep.

**Why the film is three minutes long**: a film left in its first half
minute or its last minute is not taken up again, so a shorter one has
no middle to leave it in.

**Not in the spec yet**: "Are you still watching?" (it takes a long
sitting), the tracks to choose from, and the pages that find a server
by itself or say that a server took the Mac back. **And an arrow held
down, and the line's knob dragged**: a spec can press a key and cannot
hold one, and its drag of the knob did not move the pointer. What a
hold and a drag do is held by the package's tests of the player's
model, and a click on the line goes the knob's own way (taken and let
go in one place); that a held key and a dragged knob of a real hand
reach the model is seen by a hand.

**A page that is made comes with its part of the spec.** The Swift
package's own tests (`pnpm --filter @ecran/apple-kit test`) are the fast
ones, and hold the rules; the spec holds that the app, the engine and a
server do together what a person sees. **The fast ones are run with
every change; the spec once a step is finished**, since it takes the
Mac's screen whole for as long as it runs.

### Without a screen

What an app does with its server that no page is needed for is held
with no page: the package's `StageTests` run the ways the apps use
(`EcranPairing`, `EcranWays`, the downloader) against the same stage.

```bash
pnpm --filter @ecran/mac e2e:kit    # or apps/client/mac/UITests/kit.sh
```

1. a device is paired by a code that the server's owner types, and
   keeps the server's key and a credential;
2. the server's rows are its collection and its plugin's;
3. a film of the collection has a version at the server's own address,
   asked for encrypted; each of its two episodes has its own file, and
   an episode that is not there has none;
4. the version's bytes come whole over a connection held to the
   server's key, and none from whoever shows another;
5. the server is told that a file began, and asked what of it can be
   skipped;
6. a credential the server does not know opens nothing, and the app is
   told that it was parted with; a server that shows another key is
   not spoken to;
7. a profile made here is kept by the server, named on its owner's
   page, and taken out again;
8. where a film was left is kept by the server for its profile and
   told back by a mark: what is said late takes nothing newer away, a
   title taken out is said to be so, a mark the server does not know
   is answered with everything, the owner's page says how many and
   never which, and a profile that goes takes its places;
9. the server's own pages answer over a connection held to its key,
   and are not taken from whoever shows another;
10. against a stage of its own, left at its first start: a server with
    no owner says so, another word than its own proves nothing and
    pairs nothing, its word pairs this device as its first and hands
    over a key and a credential the server takes, the page its owner
    is made at answers over a connection held to that key with the
    word in its field, the server still has no owner, and no second
    device is answered. The word goes from the stage to the tests in
    a variable, and is said nowhere.

They take seconds, and neither the pointer nor the keyboard. The
package itself starts no server: its tests are told where one is, in
two variables, and are not run where they are told of none, so
`swift test` alone asks nobody. The script here starts the stage
(`UITests/stage.sh`, which the spec's script reads too), since an app
may name the server and a package may not. **A way to the server that
is added or changed comes with its test there**; what only a screen
shows is the spec's.

## Not built yet

- **Of the player**: the connection's numbers; picture in picture;
  the Mac's screen driven brighter for HDR.
- **After a play that went through full screen, the side bar is folded
  away** until its button is clicked: the window's way back out of full
  screen folds it, and nothing unfolds it yet.
- **The system's own menus** (File, Edit, Window, Help, and the name of
  View) are English whatever the app speaks: the app's languages are
  its own, and the system looks for one in the app's bundle.
- **Of a title's page**: its trailer, "Tell me when it is here" for a
  title that has nothing to play yet, and the marks of a film's
  collection (this film, the next one, the ones watched). An Ecran
  server names no trailer, says of no title that it is still to come
  and leads from a title to no other, so none of them could be shown
  against one; they are made with a server that does.
- **Of the settings**: the connection's numbers, with their panel in
  the player. **The sign-in to Trakt was shown by nobody**: this
  build names no Trakt app, so the spec reaches the sentence that says
  so and not the sheet with the code.
- **In the large picture**: a title's trailer, for the same reason.
- **"Because you watched"**, the rows of the titles like what was
  finished last.
- **A picture of the pairing's address for a phone's camera**, where
  the server was chosen at a name with a certificate: on a Mac the
  button opens the page; a guest with a phone reads the address. At an
  address of the home's there is none to make: a phone's browser is
  shown no page there.
- **A stable release.** The releases so far are betas, each on the
  project's page of releases with its image for a Mac; none of them
  asks for a newer version of itself, so the first that does is
  downloaded and dragged into the old one's place, as they were.
- **Some lines of the log name an Apple TV** where they mean the
  device (a file kept ready, its picture decoded by the hardware):
  they are the player's own, written before a second device, and the
  Apple TV app's record quotes them as they are.
