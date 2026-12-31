# The app for iPhone and iPad

Ecran's app for an iPhone and an iPad: the client of an Ecran server,
under a finger. One app for the two devices, laid out by the width it
has.

**Every page of it is made, and an iPad with a keyboard and a
trackpad is used as a Mac is; a build for others is not made.** It finds a server on the home's network or takes a
typed address, is paired with it by a code, shows its library's pages
to browse (Home, Series, Films, Anime), with what was being watched on
the person's other devices, the server's own collection, the rows its
plugins bring and the catalogue's, opens a title's page from its
poster, lists a title's versions to choose from, searches the
catalogue, puts a title on the person's list and takes it off, plays a
film or an episode under a finger, and has what is a person's own: the
list's page, the history of their plays where the server keeps one,
what they finished, who is watching, and the settings. What is not
made is listed under "Not built yet".

It speaks to an Ecran server over the contract
([packages/contract](../../../packages/contract/README.md)), through the
Swift packages the Apple TV's and the Mac's apps are built over:
[packages/apple-kit](../../../packages/apple-kit) (the models, the rules,
the adapters and the words) and
[packages/apple-player](../../../packages/apple-player) (the playback
engine). This folder is the views and the wiring.
What a screen does on every device is said once, in
[the Apple TV app's README](../apple-tv/README.md), and what a window
does differently in [the Mac app's](../mac/README.md); this record says
what an iPhone and an iPad do differently, and why.

## What it is like

| page | what it does |
|---|---|
| **Connect to your server** | The app's first page while it has no server. The servers found on the home's network, each to tap, and under them an address to type, with a button beside it. A server found later moves nothing that is there. iOS asks whoever holds the device, once, whether Ecran may look on the local network. The page moves under the keyboard. |
| **Pair this iPhone**, **Pair this iPad** | A code of eight digits, and where it is typed: at the server's own pages, under Devices, "Pair a device". Whoever owns the server signs in there and types the code; the device sends it nowhere. **The page says where those pages open** (the kit's `CodePlace`). **Chosen at an address of the home's**, where a browser on another machine than the server's own is shown no page of the server's, it names the two ways that are open: Ecran on a Mac, an iPhone or an iPad of the home, at "Manage this server…" in its settings, and a browser on the server's own machine, at `http://localhost:` and the server's port. The code is then typed on another device, and the page has no button but "Choose another server". **Chosen at a name with a certificate**, the page says "In a browser, open" and that address: the server's page is opened on the device itself. **"Copy the code" is then the first button**: the browser opens over the app, and the code is out of sight where it is typed; the server's page takes a paste as it is. "Open the server's page" opens it in the browser. "Choose another server" goes back. |
| **The library, narrow** | On an iPhone, upright and on its side, and in an iPad's window made as narrow: a bar of tabs at the foot (Home, My List, History where the server keeps one, and the search apart at its end, where iOS puts it). **Series, Films and Anime are chips at the head of Home**, under the brand's word and the picture of whoever is watching: a chip opens its kind's page, the one that is open is filled and has a cross, and a tap on it leads back to Home. A page opened from a tab's own is pushed over it, the tabs still at the foot; **a tap on the tab that is open leads back to its first page**. |
| **The library, wide** | On an iPad: the Mac's side bar down the left edge (the brand's word, the search's field, Home, Series, Films, Anime, My List and, where the server keeps one, History; at its foot who is watching and the way to the settings), and beside it the page of the one that is open, with the pages opened from it over it. Another entry of the side bar is another page: what was open over the one before goes. **Where the window leaves the page beside the side bar a phone's room, the page is a phone's**: its large picture across the width, its words under it. |
| **A place that is low** | An iPhone on its side, of every size, and a window made low: the tabs, and **a large picture no taller than leaves the first row in sight**. A title's page has its wide picture lower the same way. |
| **A keyboard's keys** | On an iPad with a keyboard, the Mac's own: **⌘1 to ⌘4** Home, Series, Films and Anime, **⌘5** My List, **⌘6** History (dimmed where the server keeps none), **⌘F** the search, its field taking what is typed next, **⌘[** back from a page that is open over one of those, **⌘,** the settings. Under a play: **Space** pauses and plays; **← and →** go ten seconds back and on, and held down they run the line's knob, the picture going there when the key is let go; **S** goes past an intro or a recap; **⌘→** is the next episode; **F** fills the screen with the film or shows it whole; **Esc** closes the sheet of the sound, else takes the bar off a picture that plays, else leaves the play. iPadOS lists them while ⌘ is held, and has them as the menus "View" and "Playback" of its menu bar where it has one, with the subtitles, the sound and the versions of what plays beside them. **An item that cannot be used now is dimmed, never hidden**: the library's under a play, a play's without one. Every key does what a button does. |
| **A pointer** | On an iPad with a trackpad or a mouse: **a poster rises a little under it and is outlined**, a card of "Continue watching" rises, and a row of the history, an episode, a version and the "Watched" tile lighten. A right-click on a poster opens what a hold opens. **Under a play the bar comes when the pointer moves, and the pointer goes with the bar** while the film plays with nothing over it; over the line the pointer is shown the scene at that place, with its time. **A click is a tap.** |
| **A page to browse** | A large picture of a title across the top, then rows of posters, each row moving sideways under a finger; the page moves up and down as one. Where it is narrow the picture fills the width and reaches under the clock, the title's name as artwork and its buttons under one another, Play as wide as the page; beside a side bar the picture keeps to the right and the words stand at its left, as on a Mac. **What was left on another device of the same person is under "Continue watching", and a title put on their list elsewhere is marked**, where the server keeps those: it is asked when the page shows, when the app is in front again and every 60 s while the library shows. |
| **A poster** | **A tap opens its title's page**, wherever the poster stands: a row of a page to browse, what the search found, a row of another title's page. **A hold on it is the Mac's right-click**, iOS's own menu: Play, "Versions…", and the list (put on, or taken off). Each of the three is a button on the title's page too. A poster that is on the list has a tick. The large picture's own title opens by a tap on its name or on the picture, and "My List" beside its Play puts it on the list or takes it off. |
| **A title's page** | Pushed over the page it was opened from, the way back at its top's left (and iOS's own drag from the left edge beside that button). The title's wide picture across the top, reaching under the clock, its name as artwork over the picture's foot; the year, the length and the kind; then the buttons, **Play first and as wide as the page** ("Play S1 · E4", "Resume" where something was left), **"From the beginning" under it where something was left**, then "My List" and "Versions" side by side; how far the play is; what the title is about. Beside a side bar the picture keeps to the right and the buttons stand in a row, as on a Mac. A title with nothing to play yet says so, and its Play is dimmed. |
| **A series' episodes** | Under the buttons: **the seasons as chips**, the one looked at filled, the row moving sideways where a series has many; under them that season's episodes, one under another, each with its picture, its number and name, its day, what it is about, and how much of it was watched. A tap plays one. **The button at a row's end lists that episode's own versions.** The page opens on the season of the episode its Play would play. |
| **A film's page, further down** | The rows the server names for it (its collection, titles like it), and what the catalogue knows of it, each under a heading. |
| **A title's versions** | A sheet from the foot, half the screen and drawn up to all of it: whose versions they are, and every version the server has, how sharp, how big, where from, the app's own choice first. **A tap plays that one.** Asked for from the title's page (of what its Play would play), from an episode's row, from a poster's menu, **and from a play's bar**: there the one that plays is marked, and one that is chosen takes its place from where that one was. "Cancel" closes it. |
| **The search** | On an iPhone the tab at the bar's end: a field at the page's head, names to pick under it (the viewer's own before anything is typed, then the ones that finish what was typed; a tap types one whole), and what was found while the letters are typed, as a row of series and a row of films. On an iPad the field at the side bar's head, with what was found beside the side bar. What is on the list is marked. |
| **A play begins** | From **Play** on a title's page and on a page's large picture ("Resume" where something was left), which plays a film itself and, of a series, the episode that is next for whoever watches; from an episode's row; from "Play" in a poster's menu; from a card of "Continue watching", at its minute; and from a version that was chosen. Where nobody picked a version the app finds the best one, says "Finding the best version…" over the title's picture, and tries another by itself where one does not start. The way out is a button at the top's left from the first moment. |
| **A play** | The picture has the screen whole, and nothing is over it while it plays; the clock's line and the bar under the picture are out of sight. **On an iPhone the picture is on its side by itself**, either way round, and stays so while the phone is held upright; when the play is left the library is as the phone is held. On an iPad nothing is turned: the film is fitted in the window as it is. |
| **The bar** | A tap on the picture brings it, and a tap takes it away; it goes by itself after a few seconds, and stays while the play is paused. At the top: the way out, what plays, and the button that fills the screen with the film or shows it whole. In the middle, three large buttons: ten seconds back, play and pause, ten seconds forward. At the foot: the line of the file, with what of it is on the device already, dragged with the scene at that place over the finger; where the play is and what is left; "Next episode", "Subtitles", "Audio" and "Versions", with their names where there is room and as pictures alone in a narrow window. **No level of sound**: the device's own buttons. |
| **Two gestures, each with its button** | A double tap at the left or the right of the picture goes ten seconds back or forward and says so at that side, with no bar. A pinch fills the screen with the film (fingers apart) or shows it whole (together). A play begins with the film whole. |
| **The sound and the subtitles** | One sheet from the foot, over a play that goes on: the sounds of the file, its subtitles, and how subtitles are drawn (their size, a dark box behind them), side by side where the sheet is wide and one under another where it is not. A tap chooses; "Done" closes it. |
| **The corner** | "Skip intro" or "Skip recap" while one plays, and the next episode while the credits run, counting down, with a button under it that lets the credits play. At an episode's end, the next one's card, which starts by itself; at a long sitting's end and at a film's, the question the other apps ask. |
| **My List** | Its tab on an iPhone, its entry of the side bar on an iPad: whose list and how much is on it, then a wall of posters, **three across on an iPhone held upright** and as many as there is room for elsewhere, each filling its share of the width. Over the wall, where the list has more than one title, the order ("Newest first", "A to Z") and, where it has both kinds, which is shown (All, Series, Films), each a row of words to tap; **the page opens as it was left on this device**. A tap opens a title's page; a hold offers to play it, its versions and to take it off, as everywhere. With nothing on it, the page says how a title is put there. |
| **History** | Where the server keeps the plays of its people, and nowhere else: its tab, its entry of the side bar. By day, the newest first, each play a row: the title's poster, its name, the episode's, and then how far it went, its hour and the device it was on, **the words under one another** where a Mac has columns. A tap on a row opens its title's page. **"Forget" at a row's end takes that one play out, on every device; no swipe does.** "Forget all" at the page's head asks again first. No device keeps a copy: the server is asked whenever the page shows, and again when a play is left. |
| **Watched** | Behind its tile on the home page, which is there once something was finished: the films in one row and the series in another, the one finished last first. Pushed over Home, with the way back. |
| **Who is watching** | A menu behind the picture in Home's corner on an iPhone, behind the foot of the side bar on an iPad: the profiles of the device to choose from, the one that watches ticked; "Add profile"; "Change picture or name"; "Remove", where there is more than one, asked again first; and "Settings". **Whoever is chosen has the library made anew for them.** |
| **A profile's sheet** | A new profile, or one that is changed: its picture and its name as they will be, the pictures to pick from, the names offered, and a field for another name. Nobody has to type: a new profile comes with a picture and that picture's name. "Cancel" and "Save" at its top. |
| **The settings** | **A page on an iPhone**, pushed over Home from the menu of who is watching; **a sheet on an iPad**, with "Done". The server (its address, "Use another server", "Forget this server"); the language, each under its own name; the subtitles of whoever watches (which are on by themselves, their size, a dark box behind them); whether intros are skipped by themselves; whether a long sitting is asked about; **"Play over mobile data"**; the history shared with Trakt, in a build that names an app of its builder's there and in no other; "Clear what was watched", asked again first; the version, and whose data the app uses. Each part says under it what it does as it stands. **A language or a server chosen there makes every page anew, and the settings stay open.** |
| **The server's own pages** | "Manage this server…", in the settings under the server's address: **the pages the server's owner manages it by** (its devices, its guests, who is kept, its collection, its catalogue, its plugins, its name, the password), drawn by the server as a browser is shown them, and here encrypted. They come over the whole screen, under the server's name, with "Done" at the head's left and a button that asks for the page again at its right; the pages lay themselves out for the room they have, a phone's or an iPad's, and have their own ways about. The first time, and whenever the server's sign-in has run out, the server's own sign-in comes first: **the password is typed into the server's page, and the app reads and keeps none of it**. A link that leads to somebody else's site opens in the device's own browser. Where the server does not answer, a sentence says so with "Try again"; where another server answers at its address, the pages go and the app says so on its own page. **A guest's device is shown no such button.** |
| **Before a film is played over mobile data** | A play that would begin on what iOS calls an expensive way to the network (the device's own mobile data, or another phone's hotspot) asks first: "Play over mobile data?", with "Not now" and "Play". **"Play" is kept**: the settings' switch goes on, and nothing is asked again. **"Not now" keeps nothing** and plays nothing: the next play asks again. A play that loses its Wi-Fi goes on, and so does the episode that follows one by itself. |
| **A server that took this device back** | The page that says so, with "Pair again". The same where another server answers at the address: nothing was sent to it. Nothing happens by itself. |
| **A guest's device** | A guest is told once, in an alert over the library, what the server keeps of them: the sentence the page their link opened said. |

## What an iPhone and an iPad do differently

- **A finger first.** Nothing is reached by a gesture alone: what a
  tap does is a button. **A pointer, where an iPad has one, shows
  nothing that a finger cannot reach**: what rises or lightens under
  it takes a tap as it did.
- **A place is laid out by its room, across and down.** The side bar
  wants room down as well as across (the brand's word and the search
  at its head, who is watching at its foot), so a place that is wide
  and low keeps the tabs: every iPhone on its side, the large ones
  too, which are wide to iOS. In a low place the large picture of a
  page is lower, so that the first row under it is in sight.
- **A page beside the side bar is drawn by its own width**, not the
  window's: in a window that is just wide enough for the side bar the
  page has a phone's room, and a phone's sizes.
- **The keys are the Mac's, but for the sound and for F.** ↑, ↓ and M
  are not here: the sound is the device's own keys', and the player is
  handed no level. **F fills the screen with the film or shows it
  whole**, which is what the button in the bar's corner does; a window
  in full screen is iPadOS's own doing, where on a Mac it is F's.
- **A click is a tap.** On a Mac a click on the picture pauses; on an
  iPad a click is what a tap is everywhere, and brings the bar or
  takes it away. Space pauses.
- **The settings are ⌘, in the system's own place for an app's
  settings**: iPadOS hands that key to no other command.
- **On iPadOS 18, ⌘F reached nothing.** In a simulator of iPadOS 18
  the key did not arrive at the app, with the search's command where
  it is or with the system's own place for "Find" emptied; on iPadOS
  26 it opens the search. Whether a real keyboard's ⌘F arrives there
  is nobody's to say yet. The search is a tap on its field either way.
- **The keys are an iPad's.** iOS makes menus of an app's commands,
  and so their keys, on an iPad alone: on an iPhone with a keyboard
  Space and ⌘5 were pressed and did nothing. Nothing is built for an
  iPhone's keyboard.
- **A hold on a poster offers nothing that has no button.** It is the
  Mac's right-click, and iOS's own menu: Play, the versions, the list.
  Each is a button on the title's page, which a tap on the same poster
  opens.
- **An episode's own versions are a button at its row's end.** On a
  Mac they are behind a right-click on the episode and nowhere else,
  which a phone must not copy.
- **A page is pushed, and the way back is iOS's own**: the button at
  the page's top, which a spec and a person both find, and beside it
  the drag from the screen's left edge, which iOS gives every pushed
  page. One stack of pages is kept for the library (`MainView`), over
  both ways about it; each tab reads it only while it shows, so that a
  tab out of sight opens nothing.
- **A sheet from the foot, where a Mac has a sheet over its window**:
  a title's versions come up over half the screen and can be drawn up
  to all of it; over a play, on a phone on its side, they have the
  screen.
- **The seasons are chips, where a Mac has a list to choose from**: a
  finger reaches the next season in one tap, and a series of thirty
  moves the row sideways.
- **Where the server's page opens on the device, it opens over the
  app.** That is at a name with a certificate alone: at an address of
  the home's no browser on the device is shown a page of the server's,
  the code is typed on another device, and **a copy that stays on this
  one would be of no use, so the page has no button for it**. On a Mac
  the browser's window stands beside the app's, and the code is read
  from one and typed into the other. On a phone one app has the screen,
  so there the code can be copied: **the copy stays on that device alone, is not handed
  to the person's other devices, and goes by itself after five
  minutes** (`CodeCopy`). For those minutes it is on the clipboard,
  where another app that the person opens and lets paste could read
  it; a code pairs one device, once, while its page is open.
- **The device's name is iOS's word for it.** A server lists a device
  under the name it gave as it was paired. An iPhone says "iPhone" and
  an iPad "iPad": iOS hands an app the name its owner gave the device
  only where Apple granted the app that, and this app asks for no
  grant. Two iPhones of a home are two lines of the same name on the
  server's page of devices.
- **One layout, chosen by the width.** The app asks how wide its place
  is (`horizontalSizeClass`), never which device it is on: a bar of
  tabs where it is narrow, a side bar where it is wide. What is open
  is kept over both (`MainView`), so an iPad's window that is made
  narrower shows the same section. The sizes a page is drawn with go
  the same way (`Layout`, handed down as `\.layout`). The words alone
  are told the device, since they name it.
- **Home's kinds are chips, not tabs.** A bar of tabs has room for
  five at the most, and iOS keeps the search apart at its end: Home, My
  List and History have their tabs, and the three kinds of Home are at
  its head.
- **The large picture reaches under the clock.** A phone's screen is
  the picture's to its top edge; what stands over it (the word, the
  chips) keeps under the clock, on a shade that makes it read on any
  picture.
- **A play's bar is a finger's.** Its buttons are 44 points and more,
  the three in the middle 56 and 76; the line takes a finger in a band
  44 points high, though it is drawn in six. **A tap on the picture
  waits a moment for a second one before it means anything**, so that
  the bar does not come and go under a double tap. Where the bar has
  nothing, a tap falls through to the picture.
- **Two gestures and no more**, a double tap at a side and a pinch,
  and each has a button that does the same. No drag changes the
  brightness or the sound.
- **An iPhone's picture is on its side while a film plays.** A film is
  wider than it is high: held upright a phone would show it a third as
  large. The app asks iOS for the turn itself as the play's page comes,
  and allows only a screen on its side for as long as it shows, so the
  picture does not fall upright with the hand; the phone may be turned
  round to its other side. **When the play is left the app asks again**:
  iOS turns nothing back by itself, so the library is asked for upright,
  unless the phone is held on its side at that moment. An iPad is not
  turned: its window is any
  shape, and iOS takes no such wish of an app whose window it may size
  (`TheScreen`).
- **The app left while a film plays pauses it.** The home screen,
  another app, the phone locked: the play is paused and its place kept
  at once, and stands paused when somebody is back. Nothing plays that
  nobody sees, and the app asks iOS for no leave to sound from the
  background. So **the lock screen starts nothing**: what plays is
  told to iOS (a headset's button, Control Centre) while the app is in
  front.
- **A call pauses the play, and so does a headset that is pulled out
  or gone.** Nothing starts again by itself when the call is over.
- **The sound is the device's own buttons'.** The player's model is
  handed no level of sound here, as on the Apple TV, and the bar shows
  none. **A film is heard with an iPhone's switch on silent**: the app
  tells iOS that the sound is a film's before mpv opens its output
  (`SystemPlaybackHost`), and that switch silences no film.
- **The settings are a page, or a sheet, and never beside a play.** A
  Mac's are a window of their own, open beside a film, and say of a
  language or a server that it waits for the play to be over. Here a
  play has the screen whole and the settings cannot be reached under
  one, so nothing waits. They are kept open over the library
  (`RootView`), which a language or a server chosen in them makes
  anew.
- **Who is watching is a menu behind a picture**, where the Apple TV
  has a page of profiles and the Mac a name to click: on a phone the
  picture in Home's corner is all the room there is. Every thing it
  offers is a button of that menu, and nothing is held.
- **History's "Forget" is a button on each row.** A row swiped aside
  is a gesture alone, and this app has none.
- **The question before a play over mobile data is a phone's own.**
  The app asks iOS whether the way to the network is one it calls
  expensive, and nothing else: not which network it is, nor its name,
  nor where the device is, so it does not know whether it is "at
  home", and a phone at home on mobile data is asked as one outside.
  A film can be several gigabytes, which is somebody's month of data.
  **A no is not kept**: a kept no would leave a Play that does
  nothing, with the reason two pages away. The switch is the device's
  own and follows nobody to their other devices: the data is the
  device's.
- **Sharing with Trakt has no picture for a camera.** A Mac and an
  Apple TV show the address as a picture a phone reads; on the phone
  itself the address is a tap away, and opens over the app. The code
  is typed there by hand: it can be selected, and the app copies
  nothing by itself.
- **The film is fitted whole, or fills the screen.** mpv draws once,
  at the screen's size on its side, and what it drew is placed in the
  view (the player's README, "On an iPhone and an iPad"): to fill, it
  is placed larger and loses its edges, and mpv is told nothing. Which
  of the two a play had is kept nowhere.

## How it is built

Two layers, as the other two apps: `packages/apple-kit` is everything
that is not a view, and `iOS/` is views and wiring. A view holds no
logic and a screen model sees no adapter; the rules are the Apple TV
app's ("How it is built").

- **`iOS/App`**: the entry point (`EcranApp`), which says which server
  the app speaks to and hands the composition root how one is joined
  (`ServerJoining`); the root (`Dependencies`), the one place that
  names an adapter; what the build says of itself (`ThisApp`); the page
  that joins a server or the library (`RootView`); the library with
  the ways about it that its place has room for, and a play over it
  (`MainView`, by `Layout.hasASideBar`); what a keyboard's keys do, as
  the menus iPadOS lists and shows (`EcranCommands`); what the library has open (`LibraryEntry`) and the
  pages open over it (`Route`, and `RoutePage`, which draws one); how
  a page asks for a play (`StartPlay`), for another page (`OpenPage`),
  for a title's versions (`OpenVersions`), for the settings
  (`OpenSettings`) and for what a poster's menu does (`PosterVerbs`),
  each through the environment: a page names no other page. **Which film or episode a poster's Play means, and whose
  versions its menu lists, is the kit's** (`TitleModel.intentOnceKnown`,
  `versionsOnceKnown`), the same answer the title's page gives.
- **The history and the list a page is handed are the ones that tell
  the server** (the root's `history` and `myList`), as on the other
  two apps: a page is never handed the device's own. **A play is
  handed the same history, and the choices that tell the server** (the
  tracks chosen a title, how subtitles are drawn and in which language,
  whether intros are gone past): what a play records is so on the
  device at once and told behind it, and where it stopped is a line of
  the person's history with this device on it.
- **The library is kept under a play** (`MainView`: out of sight, and
  taking no tap), and looks again the moment it has the screen: a play
  that is left writes where it stopped first (`PlayerPage.end`).
- **Every play somebody asks for begins in one place**
  (`MainView.begin`), which puts it to the kit's rule for mobile data
  first (`MobileDataModel`: the question, its two answers, the switch).
  The episode that follows one by itself is no new play, and is not
  asked about. What iOS says of the way to the network is the app's to
  ask (`iOS/Engine/ThePath`, over `NWPathMonitor`).
- **Whether the settings are open is kept over the library**
  (`RootView`), which is made anew for another server, profile or
  language: where it is narrow the library then begins with the
  settings' page over Home, and where it is wide the sheet is the
  root's own and never left.
- **A menu acts on what the window shows, through a value the page
  that shows it hands on while it has a use** (`OnTheScreen`, which
  the root keeps: the app has one window): what the library has open,
  its pages, whether the search or the settings are asked for, the
  play that has the screen, whether the film fills it. Each is a
  binding or a model, which stays the same while nothing changed,
  never a closure. **A menu's items are not drawn again by themselves
  when such a value changes**: an item stayed dimmed that had a use.
  So what changes is counted, the app's own body reads the count
  (`EcranApp`), and its menus are made anew with it; a play says what
  its menu offers when that changes, not at every second. A Mac's
  menus read the same through the window's focused values, which on
  these devices did not reach a menu while the library had the screen. **Which item of a play's menu is dimmed,
  and what it says, is the kit's** (`PlayMenu`), which the Mac's menu
  reads too. A menu's command is told that a key was pressed and never
  that it was let go, so **a held arrow, and Esc, are UIKit's**
  (`iOS/Engine/PlayKeys`): a view controller under the play's page has
  the keys while the page has the screen to itself, takes the two
  arrows and Esc, and hands every other key on to the menus. A view's
  own keys (`onKeyPress`, the Mac's way) are not built on: with a
  keyboard on an iPad a view does not reliably have them.
- **`iOS/DesignSystem`**: the brand read from `packages/brand`'s two
  files (`BrandFiles`), which the app carries, the mark and the word
  drawn from them and the word never set in a font; the catalogue's
  pictures; the sizes (`Layout`: which way about the library a place
  has room for, a page's sizes by its own width and height); what a
  pointer does to what it is over (`UnderThePointer`); the words
  (`\.phrases`).
- **`iOS/Features`**: `Setup` (finding, pairing, the page of a server
  that took the device back), `Browse` (a page to browse and its
  rows; `PosterTile`, the poster every page has), `Title` (a title's
  page, its episodes, a film's facts), `Versions` (the sheet),
  `Search` (the page of what was found, and the side bar's field; the
  tab's own field is iOS's), `Tabs` and `SideBar` (the two ways about
  the library, each with its stack of pages), `MyList`, `History` and
  `Watched` (a person's pages), `Profiles` (the menu of who is
  watching, and a profile's sheet), `Settings` (the page, and the sheet
  around it), `ServerPages` (the server's own pages over the whole
  screen, and the system's web view under them),
  `Player` (from the tap to the picture, `PlayPage`; the play's page,
  its bar and line, the sheet of the sound and the subtitles, what the
  corner offers and what the page says over the picture).
- **A wall of posters fills its width** (`Layout.wall`): the page asks
  how wide its place is, and is told how many posters stand across it
  and how large each is, never fewer than three.
- **`iOS/Engine`**: the device's own side of a play.
  `SystemPlaybackHost` keeps the screen awake while a film plays, tells
  iOS what plays, hears a headset's button, and passes on a call, a
  headset that is gone and the app's leaving the front. `TheScreen`
  says which way round the app may be shown, and asks iOS for the turn.
  `PlayKeys` has a keyboard's held arrow and Esc, and hides the pointer
  while a film plays with nothing over it. `PagesStores` takes away
  what the pages of a server the device left kept here.
  That there is no TV set to ask is the kit's (`NoDisplay`). The engine
  itself is the player's package, and the page is handed its surface as
  a view controller and no more: it never learns which engine draws.
- **UIKit is for what SwiftUI has no way to do**: the engine's surface
  shown as it is (`SurfaceHost`), the screen's turn (`TheScreen`, and
  the app's delegate that answers iOS for it), what iOS is told of
  a play (`SystemPlaybackHost`), a key that is let go and a pointer
  that is hidden (`PlayKeys`), and the system's web view under the
  server's own pages (`ServerPagesWeb`, WebKit's `WKWebView`: SwiftUI's
  own is of a newer system than the oldest the app runs on).
- **`iOS/Assets.xcassets` is written whole by
  `Config/make-icons.swift`** from the brand's file, never by hand:
  the icon (the brand's tile filling the square, since iOS rounds an
  icon's corners itself; one picture, which iOS makes every size
  from), the accent colour and the ground's, which the screen has
  while the app starts.
- **`Ecran.xcodeproj` is made by `xcodegen` from `project.yml`** and is
  kept in git, with `Config/Info.plist`, which it writes: run it after
  adding or removing a file under `iOS/` or `UITests/`, or changing a
  key of `project.yml`.
- **The oldest system is iOS 18**, an iPhone's and an iPad's.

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

## The server's own pages

The server draws the pages its owner manages it by, and shows them in
plain HTTP to a browser on its own machine alone: from another machine
the owner's password would cross the home's network readable, and a
browser there is shown the ways in and no page
([encryption.md](../../../docs/spec/encryption.md), "Plain HTTP is
refused to a browser on another machine").
**The app shows the same pages encrypted, and sure of who answers**,
since it holds the server's key from its pairing. Nothing of the server
is changed for it, and the app reads nothing of a page. It is built as
on the Mac, whose README has the whole of it ("The server's own
pages"); in short:

- **What the app is handed is the kit's `ServerPages`**
  (`ServerWays.pages(on:)`), and everything the web view is asked is
  put to the kit's rule (`PagesRule`, through `ServerPagesModel`): who
  answers, before anything is sent, and every address a page or a link
  asks for. The server's own pages over `https://` are opened; plain
  HTTP is opened nowhere; an address of somebody else's goes to the
  device's browser when it was tapped, and nowhere otherwise.
- **The owner's sign-in is kept in a store that is that server's
  alone** (named of the server's key), for as long as the server lets a
  sign-in last, and goes with a server that is forgotten or replaced,
  or that took the device back (`iOS/Engine/PagesStores`).
- **The web view runs no script, says what the app says it is to a
  server, and asks nobody whether an address is a harmful one**
  (`ServerPagesWeb`). Nobody but the server is asked anything.
- **The pages are a cover of the settings' own** (`SettingsPage`):
  "Done" leaves them for the settings, as they were. There is no item
  of a menu for them: an iPad's menus are its keys', and the pages have
  none.

**What was run, and what was not.** What a web view does with the
server's pages was run before any of this was written, by a bare app
with the same settings, in an iPhone's simulator on iOS 18.6 against
the stage: the pages and their forms over a connection held to the key,
another key refused before a request, the sign-in kept over a start,
and the pages laid out for a phone. **The page itself was seen by
nobody**: its part of the spec is written and was not run, on an
iPhone or an iPad, and nobody typed a password into it.

## A server with no owner

A server that was just installed has no owner, and says a long word
once as it starts. **The app makes it its owner's with nothing in the
clear**, as the Mac's app does, whose README has the whole of it ("A
server with no owner"); in short, and what is this app's own:

- **A server is asked whether it has an owner once it is tapped**, and
  one that has none has the word's page in the code's place
  (`FirstStartPage`, over the kit's `FirstStartModel`): a field for
  the word, "Continue", dimmed until a whole word stands, iOS's own
  "Paste", and "Choose another server".
- **"Paste" is iOS's own button** (SwiftUI's `PasteButton`): the app
  is handed what is pasted on that press, and iOS asks nothing. The
  clipboard is read at no other moment.
- **The word is proved, never sent**; the proof that holds pairs the
  device, and what is kept of the server is kept at once
  (`Dependencies.began`).
- **The server's own page, where its owner is made, comes over the
  library** (`RootView`, the cover of "The server's own pages"), the
  word in its field, over TLS held to the server's key. The password
  is typed into the server's page, and the app reads none of it.
  "Done" is the library. Where the settings were the way to that
  server ("Use another server"), they are closed first: iOS shows one
  thing over a page at a time.
- **Over that page the app says one line of its own**: that the
  password manager is behind the key over the keyboard. Nothing offers
  a password by itself in a page an app shows, at a home's address.
  The line is gone for good once another page of the server's came.

**What was run, and what was not.** The kit's way is run against a
server left at its first start, by the package's tests. **The page and
the cover after it were seen by nobody**, on an iPhone or an iPad:
their part of the spec is written and was not run, and no hand typed
or pasted a word into the app. That a key over the keyboard leads to
passwords was seen in a simulator, with no manager behind it; what a
manager shows there, and whether it offers to save, was seen by nobody.

## What the app may do on a device

- **The local network**: it looks for `_ecran._tcp` there, and speaks
  to the server it finds. `Info.plist` names the service and says why
  (`NSBonjourServices`, `NSLocalNetworkUsageDescription`), and iOS asks
  once.
- **Plain HTTP on the home's network alone**
  (`NSAllowsLocalNetworking`), for a server there, which is found and
  paired with before the device holds its key; everything a paired
  device asks goes over TLS, held to that key. The catalogue and its
  pictures are HTTPS with real certificates.
- **The Keychain**: the server that was joined and the device's
  credential, in an item that stays on the device.
- **The owner's sign-in at the server's own pages**: kept by the
  system's web view in the app's own container, a store a server. The
  owner's password is kept nowhere.
- **The clipboard, to write**: the pairing's code, when its button is
  tapped, which the page has at a name with a certificate alone. **And
  to read, on one press**: what is pasted into the field
  of a server's word, by iOS's own paste button ("A server with no
  owner", above). Nothing is read from it at any other moment.
- **The screen kept awake** while a film plays, and no longer.
- **"Now Playing"**: iOS is told what plays, where it is and how long,
  and the app hears a headset's button for it, while it is in front.
- **No sound from the background**: the app asks for no background
  mode, and a play is paused when the app is left.
- **Whether the way to the network is an expensive one**, which iOS
  tells any app without a question: asked when a play begins.
- **Trakt, in a build that names an app of its builder's there**
  (`TRAKT_CLIENT_ID` in `Config/Local.xcconfig`), for a profile that
  signed in: what plays is told, and what was played elsewhere is
  read. A build that names none asks Trakt nothing, and its settings
  have no such part.

It asks for nothing else: no camera, no photos, no place, no
notifications, no account.

## Build and run

A Mac with Xcode, a simulator's runtime for iOS, and
[xcodegen](https://github.com/yonaskolb/XcodeGen).

```bash
(cd apps/client/ios && xcodegen)               # Ecran.xcodeproj, after a file was added or removed
xcodebuild -project apps/client/ios/Ecran.xcodeproj -scheme Ecran-iOS \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.6' \
  -derivedDataPath apps/client/ios/build/DerivedData build
pnpm --filter @ecran/ios icons          # the app's images, drawn anew from packages/brand
```

The first build fetches the libraries the player's package links
(MPVKit's, some hundreds of megabytes) and takes minutes; the app's
build folder is then some 2.5 GB.

A build for a simulator is signed by nobody. A build that goes onto an
iPhone or an iPad is signed by a team, named in `Config/Local.xcconfig`
(not kept in git; `Config/App.xcconfig` says how), with a prefix of the
builder's own for the identifiers where the team is not the project's.
**No build of it was put on an iPhone or an iPad.**

Launch arguments, for a run from a terminal or from Xcode:

| | |
|---|---|
| `-pairWith 127.0.0.1` | opens the page with the code at once, for the server at that address |
| `-forgetServer 1` | begins with no server: what the Keychain keeps of one outlives the app's removal |
| `-apart spec` | keeps what the run keeps under that name, begun with nothing |

A simulator is booted without its window and read by its own pictures:

```bash
xcrun simctl bootstatus <a simulator's id> -b
xcrun simctl install <id> apps/client/ios/build/DerivedData/Build/Products/Debug-iphonesimulator/Ecran.app
xcrun simctl launch <id> live.ecran.app -pairWith 127.0.0.1:32726
xcrun simctl io <id> screenshot a-picture.png
```

A simulator reaches the Mac's own `127.0.0.1`, so a server started on
the Mac is at that address there.

## The end-to-end spec

`UITests` drives the app itself, as a person does and with nobody's
hand, in a simulator, against a real server on the Mac.
`GroundTests.swift`, from the first page to the library:

1. the first page comes, with nothing joined; a name outside the home
   that is typed without `https://` is not asked, and the page says
   why; the server's address typed leads to the page with the code,
   which says "Pair this iPhone" or "Pair this iPad"; "Choose another
   server" leads back;
2. begun at the server, which the simulator reaches at an address of
   the home's, the page with the code says the two ways to the server's
   pages, the second at `http://localhost:` and the stage's port, and
   has neither "Copy the code" nor "Open the server's page". **The page
   at a name with a certificate, and its copy, are held by the kit's
   tests and run by no spec**: the stage has no such name;
3. the server's owner types the code at the server, and the library
   comes, with the server's collection as a row of it; Play on the
   large picture takes a tap, and so does My List beside it;
4. on an iPhone: the bar of tabs, Home open, My List and History in
   it; the three chips in their order; Films opens by its chip, which
   is marked, and a tap on it leads back to Home;
5. on an iPad: the side bar's four sections in their order, My List
   and History under them, and no bar of tabs; Films opens by its
   entry, and Home again.;
6. Films, opened either way, has the row "Popular" that the server's
   catalogue names, with the stage's film on it; Home, moved up, has
   "Trending series this week", and no row of the app's own list.

`PlayTests.swift`, a play, as one test in the order a person would do
it (the stage's server keeps where an episode was left from one play to
the next, as it does for a home):

1. Play on Home's large picture plays the first episode of the stage's
   series, and on an iPhone the app is on its side; "Skip intro" in the
   corner lands past the intro the file names; a tap on the picture
   brings the bar, its large button pauses, and the place stands still;
   the bar has no slider; ten seconds forward and back by their
   buttons; the line dragged on takes the play there; the corner's
   button fills the screen and shows the film whole again; a tap on the
   picture takes the bar away; a double tap at the left goes ten
   seconds back, says so, and brings no bar; left by the bar's button,
   the library is back, upright on an iPhone, with the series under
   "Continue watching", and a tap on its card goes on from where it was
   left;
2. "Audio" opens the sheet over a play that goes on, with one sound
   marked as the one that is on, and "Done" closes it; the app left for
   the home screen and opened again finds the episode paused where it
   was, the bar up, and on an iPhone still on its side;
3. a tap on the line goes into the credits the file names, the corner
   offers the next episode, and the second episode starts by itself
   from its beginning.

Every play of that test is of the stage's series, begun from Home's
large picture, which is the first of the server's collection. Its
episodes are two minutes long, and such a file counts as watched from
its middle: the first two parts keep under it.

`TitleTests.swift`, a title. **The stage's server remembers from one
test to the next**, so each test reads what a button says before it
holds anything to it:

1. a tap on the film's poster opens its page, which names it; "My
   List" says what a tap would do, does it, and undoes it; "Versions"
   lists the film's versions in a sheet, which "Cancel" takes away;
   Play plays the film; "Versions" in the play's bar lists them again,
   one marked "Playing now", and "Cancel" leaves the play as it was;
   the play left, the page is under it as it was, offers "Resume" and
   "From the beginning"; the way back leads to the library;
2. the series' page offers an episode to play and lists its episodes,
   each with the button of its versions; the second episode's button
   lists that episode's versions, and a tap on one plays that episode;
   the play left, the page is there;
3. a poster held offers Play, "Versions…" and the list; the list's
   word is tapped and the poster says the other thing; the menu's
   "Versions…" lists the film's; the search, by its tab on an iPhone
   and by the side bar's field on an iPad, says what to do, finds the
   film by the letters typed, and a tap on it opens its page; the way
   back leads to what was found; the first letters of the series' name
   then find the series, and the film is no longer among what was
   found; and Home comes back.

`WhoWatchesTests.swift`, what is a person's own. Its name puts it
after the others: it finishes a film, which the plays before it must
not find finished.

1. both titles of the collection are put on the list, each by its
   page's button; the list's page shows both and counts them; newest
   first the series stands before the film, and from A to Z the film
   before the series; "Films" shows the film alone, and "All" both; a
   hold on the film's poster offers to take it off, and it leaves the
   wall; a tap on the series' opens its page, whose button takes it
   off, and the list's page then says that nothing is on it;
2. the film is played from its page into its last minute and left;
   Home has the tile of what was finished, and behind it the page with
   the film; History has the play as a line under "Today", and a tap
   on it opens the film's page; "Forget" on a line takes one line out;
   "Forget all" asks again, and the page then says that nothing was
   played;
3. the menu of who is watching offers a new profile, a change and the
   settings; a new profile comes with a name nobody typed and is
   saved; it is among the profiles to choose, is chosen, and the
   library comes anew with its name on the menu's button; it is
   removed, once that was asked again; the settings name the server,
   and have TMDB's logo at their foot;
   the switch of the intros and the one of mobile data are each turned
   and turned back; Romanian is chosen and the settings are still
   open, in Romanian, and English again; what was watched is cleared,
   once that was asked again, and the settings say that nothing is
   remembered; left, the library is under them;
4. the settings have "Manage this server…", which opens the server's
   own sign-in over the whole screen, under the server's name; the
   password the stage made up for its owner signs in, and the server's
   overview comes; "Done" leaves for the settings, and the pages opened
   again come with no sign-in.

`FirstStartTests.swift`, a server with no owner, against a second
stage that the script leaves at its first start, whose word it hands
to the spec and says nowhere (**written, and run by nobody**):

1. the stage's address is typed, and "Make this server yours" comes in
   the code's place, "Continue" dimmed;
2. a part of a word leaves it dimmed; a whole word that is not the
   server's is answered with one sentence, and the page stays;
3. the server's own word brings the server's page over the app, where
   its owner is made, the app's line about a password manager over it;
4. a password made up for the run, typed twice into the server's page,
   makes the owner: the overview comes, and the app's line is gone;
5. "Done" is the library.

No picture is kept while the server's word shows; Xcode's own
recording of a test that failed would show it, the word of a stage
that ends with the run. iOS's "Paste" is pressed by nothing there.

`WidthsTests.swift`, the library at the sizes a place is made (named
to run after the classes above, as `WithAKeyboardTests` is):

1. an iPhone turned on its side keeps its tabs and has no side bar,
   Play on the large picture is in reach and the first row's heading
   in sight; a title's page, My List and the settings are a phone's
   pages there, and the settings are open still when it is upright
   again;
2. an iPad turned on its side has its side bar and its large picture;
3. where iPadOS has windows of any size: the settings are a sheet over
   the side bar; a double tap on the window's top makes the whole
   screen a window, which has the side bar and the sheet still; a
   title's page opens beside the side bar; the window's corner dragged
   in makes it narrow, which has the tabs and the title's page still;
   the settings there are a page; and the window made whole again has
   the side bar, and the settings as its sheet, open still.

`WithAKeyboardTests.swift`, the app under a keyboard's keys:

1. ⌘5 opens My List and ⌘6 History; ⌘1 leads back to Home; ⌘3 opens
   Films, the open one of the side bar's entries or of Home's chips;
   ⌘F opens the search, and what is typed next is in its field (on
   iPadOS 26; on 18 the key reached nothing, and is not held); a
   title's page opened by a tap is left by ⌘[; ⌘, opens the settings;
   (both tests on an iPad alone: an iPhone has no such keys);
2. under a play: Space pauses, and the bar is up; the right arrow
   goes on and the left one back; F fills the screen, and the corner's
   button says so, and F shows the film whole again; Space plays;
   ⌘5 opens no list under a play.

A play's picture is found by a name of its own and says what plays and
where in its label ("Sherlock Holmes, S1 · E1 · …, Paused, 0:41"), as
the Mac's does.

```bash
pnpm --filter @ecran/ios e2e            # on an iPhone, iOS 18.6
ECRAN_SIMULATOR='platform=iOS Simulator,name=iPad Air 11-inch (M3),OS=18.6' apps/client/ios/UITests/run.sh
apps/client/ios/UITests/run.sh -only-testing:Ecran-iOSUITests/GroundTests/testFromTheCodeToTheLibraryAndAboutIt
```

`UITests/run.sh` starts the server's stage on the Mac
(`apps/server/core/cmd/ecran-stage`: the real server and the stand-in
plugin, the owner made, a code typed for whoever asks), a second one
left at its first start, and then the spec, and ends both whatever the
spec found. **It takes nothing of
the Mac's screen, pointer or keyboard**: the simulator needs no window.
The spec asks the stage over a plain socket (`Stage`): iOS lets no app
load an `http://` address that has not said it may, and the program
Xcode runs a spec in is not the spec's to say it of.

The app is run apart (`-apart spec`, `ThisApp.apart`): what a run
keeps is under the spec's own name and begins with nothing, so that
every run is a first one. It keeps a picture of the screen at each
step, with the run's results.

What the spec does not hold: that a copied code is on the clipboard,
and that it is gone after its five minutes (a spec that reads the
clipboard is asked by iOS whether it may); a server found on the
network, since a stage announces nothing; a device taken back. Of a
play: the scene over a finger while the line is held (a spec's finger
is down and up in one step); the pinch; a call, a headset, the lock and
the switch on silent, which a simulator has none of; what the film's
picture looks like, which only its kept pictures show. Of a title: a
version other than the first chosen over a play (the stage has one
version of each of its files); a name of the search picked; a series
of many seasons. Of a person's pages: **the question before a play over
mobile data, which no simulator can be made to ask** (it has the Mac's
network; the rule is held by the kit's tests, and the switch by the
spec); a sign-in to Trakt, in a build that names no app there; a second
device of the same person, whose list and plays would show here; a
history of more than its first page; a profile's picture or name
changed. **Of a keyboard and a pointer, what a spec cannot do was done
by nobody**: a key held down (a spec's key goes down and up at once),
so the line's knob running under a held arrow; Esc, which reached the
app by no way of a simulator; and everything of a pointer, since a
spec moves none that the app hears of: a poster rising, a row
lightening, the bar coming when the pointer moves, the pointer going
with the bar, the scene over the line. Each is written as iOS's own
documents say, and waits for an iPad with a keyboard and a trackpad.
A spec's own first key with ⌘ reaches nothing until its keyboard has
pressed a plain key, which is iPadOS's doing with a spec's keyboard:
the test presses one first. Of the widths: a window of a chosen width
(a spec has the whole screen, the window iPadOS makes of it, and the
narrowest), and a window on an iPadOS before 26.

## Not built yet

- **A second picture of the icon** for a dark or a tinted home screen.
- **Picture in picture, the film handed to AirPlay, sound under a
  locked screen, downloads**: none is made, and none is planned in
  this app's first form.
- **A build for others**, and with it the licences of what the player
  links, carried in the app and shown by it ("Acknowledgements", which
  the settings will lead to): no build of this app has left the Mac it
  was made on.

**What was run, and what was not.** The spec, in simulators: an iPhone
on iOS 18.6 and an iPad on iPadOS 26.2. **Its parts for the rows the
server's catalogue names, for the search by a series' letters, for
TMDB's logo and for the server's own pages were written and run by
nobody**: the rows were read in the
app's own log of one start in a simulator (iOS 18.6) against the stage
("the catalogue names 2 row(s)", then the first row's titles), and the
logo was looked at as the built app's own images draw it. **Of a keyboard and the
widths, each test was run alone and the spec whole was not run over
them**: the widths' on an iPad (iPadOS 26.2) and on a large iPhone on
its side (iOS 18.6); a play's keys on an iPad on iPadOS 26.2 and on
18.6; the library's keys on both, ⌘F on 26.2 alone, and not again on
26.2 after the search was last changed for 18. The classes written
before them were not run over what a keyboard, a pointer and the
widths changed. A play there is decoded by
software, and the stage's files are small test pictures. **Not run**:
iOS 18.0 to 18.5, and iOS 27, for which there was no simulator; a real
iPhone or iPad, and so a film of a real size on a phone's own decoder,
a call, a headset, the lock, the switch on silent, a phone turned in a
hand while a film plays (the spec turns the library, and the app
itself a play), **a real keyboard and a real trackpad** (a key held, Esc
and a pointer: the spec's part above says what nobody did). **The question before a play over mobile data was put by
nobody's play**: a simulator has no mobile data, and what holds it is
the kit's tests of the rule. **Nobody signed in to Trakt from this
app**: no build of it named an app there.
