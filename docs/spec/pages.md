# The owner's pages

What the server shows in a browser: the first start, the sign-in, and
after it the pages its [owner](owner.md) runs the server from. This page
is how they are drawn, and why so. What each of them does is in the page
of its subject ([devices.md](devices.md), [guests.md](guests.md),
[collection.md](collection.md), [plugins.md](plugins.md),
[file-plugins.md](file-plugins.md), [finding.md](finding.md)).

## Drawn by the server, and nothing run in the browser

- **A page is HTML the server wrote, and a form.** No script: the
  [policy](requests.md) every answer carries forbids any, and no page
  needs one. A page that waits for something (a code a device shows, a
  name tried on the network) asks for itself again after a second or two.
- **A page fetches one thing: the style sheet**, from the server itself.
  No picture and no font is fetched, from anywhere: the policy lets none
  in, the server's own neither.
- **What is drawn on a page is in the page's own text.** The mark, the
  word `ecran` and the icons beside the ways are drawings written into
  the page, which fetch nothing and which the policy has no word against.
  No element carries a style of its own; everything a page looks like is
  in the one sheet.
- **The mark and the word are the brand's own shapes**
  (`packages/brand`): the tile with its two colours, and the word as
  outlines made from its font, never as text set in a font that the
  reader's machine may not have. A test holds them equal to the brand's
  files.
- **The icons are drawn for these pages**, some lines on a grid of 24
  each, so that no set of somebody else's is copied.

So the pages cost a release nothing: they are files the program carries,
and no tool but Go's builds them.

## The ways round

- **Every page of the owner's has the same eight ways beside it**:
  Overview, Devices, Guests, People, Collection, Catalogue, Plugins,
  This server;
  and under them the password and signing out. The way a page stands under is
  marked, in words a screen reader says (`aria-current`) and not by its
  colour alone.
- **Under the wordmark every such page says which server this is, and
  whether devices find it**: its name, and one line
  ([finding.md](finding.md)) with a shape and a word, which leads to
  "This server". It is what the act answers whoever is signed in, asked
  again at every page; a page anybody is shown says neither.
- **A way carries a number where something behind it asks for its
  owner**: titles without an id on the collection's, a plugin whose last
  answer was none on the plugins', a server that is not found, or
  whose owner is told of a version that is out, on its own. It is what the first page says in a line
  each, counted again at every page, so that it is seen from any of
  them; a screen reader is told what the number is of.
- **No page leads "back"**: the ways are beside every page.
- **At a phone's width the ways go under the page**: four of them and
  "More", which leads to the rest on the first page. Nothing is behind a
  menu that has to be opened: a menu would need a script.
- **A page that anybody is shown has no way on it.** The first start, the
  sign-in and the page a [guest's link](guests.md) opens stand alone: the
  mark, the word, and what the page is for. The guest's page names no
  address of the server's but its own.
- **A browser that asks in plain HTTP from another machine is shown one
  page in the pages' place**, which stands alone too: that this is an
  Ecran server, and the ways in that are encrypted
  ([encryption.md](encryption.md), "Plain HTTP is refused to a browser
  on another machine"). The address it names for the server's own
  machine is words and no link: from where the page is read, it leads
  nowhere.
- **A page that crossed a network in plain HTTP says so before anything
  else on it**, in the place of what asks to be heeded: only a server
  whose operator let the pages through answers one so.
- **A way is a link, and signing out a form**: a `GET` changes nothing
  here either.

## The first page

"Overview" is what the owner sees after signing in: the server at a
glance, as it is the moment the page is asked.

- **What asks for the owner comes first**, a line each, with where it is
  mended: devices that do not find the server
  ([finding.md](finding.md)), a version that mends a fault of security
  in the one that runs, or else a newer version that is out, where the
  owner chose to be told of one ([releases.md](releases.md)), titles in the collection that have no id
  and so are shown to no device ([collection.md](collection.md)), a
  plugin whose last answer was none. Where nothing asks, the page says
  that all is well.
- **A server that is new says what to do first**: three steps, each
  marked done by the server itself once it is so (an owner; something to
  play, a folder or a plugin; a device). The steps go once the last is
  done.
- **Four numbers, then a card for each page behind the ways**: what plays
  now, the devices used last, the collection's folders, the server
  itself, the guests, the plugins. A card shows four of a list at the
  most, and leads to the rest.
- **A list with nothing in it says what it is for**, and the one thing to
  do about it.
- **Which devices play now, and from where; never what**
  ([devices.md](devices.md), "What the owner is told of a play"). It is
  read from the count of plays when the page is asked, and kept nowhere.
- **The page decides nothing**: every line of it is what an act answered
  to the signed-in owner. Nobody else is shown any of it, the server's
  version least of all.

## A list

- **A list is rows in a card, and no table.** A row is a drawing of the
  kind of thing, its name, one quiet line under it, and at its right its
  state, when, and the one thing done to it, which is a button with the
  verb on it. At a phone's width the right of a row goes under its left;
  a table of six columns had to be moved sideways.
- **A path or a name that is read whole is never cut short**: it breaks
  into lines.
- **The devices are listed under whose they are**
  ([devices.md](devices.md)): the owner's, then each guest's with the day
  that guest is let in until. A device whose guest is not there is listed
  apart, never among the owner's. A device that plays says so on its row.
- **The people are listed under whose they are too**
  ([profiles.md](profiles.md)): the home's profiles, then those under
  each guest. A row is a name, the day it was first kept, how many
  films and episodes it left or watched ([places.md](places.md)), how
  many plays its history has ([history.md](history.md)) and how many
  titles are on its list ([list.md](list.md)), with "Forget". **It says
  who and how many, and never what anybody watched, when or on what**;
  of what a profile chose ([choices.md](choices.md)) it says that it is
  kept, and nothing more.
- **The catalogue's page says how many, and never which**
  ([catalogue.md](catalogue.md)): how many titles and pictures are kept
  and how much room they take, whether the source answers and when it
  last did. No title is named there: what a home looked at is nobody's
  to read off a page. **The key is typed into a field that hides it, and
  is drawn back on no page**: a form that was refused comes back empty.
  Until there is a key the way to the page carries a number, as a thing
  that asks for its owner does.
- **A device's drawing and its word are from what it said it runs**: a
  screen, a thing held in a hand, a computer. A word the pages do not know
  is shown as the device said it.
- **A state is a word in a small label**, with a shape before it where it
  is good, asks to be heeded, or is a fault.
- **A list with nothing in it says what it is for**, and the one thing to
  do about it.

## A form

- **A form is in a card, a label over its field, one thing under
  another**, and its one button says what it does. What is said of a
  field stands under it and is tied to it, so that a screen reader says
  it with the field.
- **What is done somewhere else stands beside what is done here.**
  Pairing a device is two cards: the steps on the device, each with its
  number, and the field for the code it shows. The second step says how
  the device comes to the server: by its name where devices find it
  ([finding.md](finding.md)), by its address where they do not.
- **What the server says of a thing that goes on, or that went well, is
  set apart with its shape**: a code that waits for its device, a device
  that paired. What went wrong is set apart otherwise, and is said to a
  screen reader at once.
- **The machine's folders are walked as a list's rows**
  ([collection.md](collection.md)): a folder a row, its name the way
  into it, and under them the form that adds the folder one stands in.
- **Each site a file plugin asks for is a row of its own**
  ([file-plugins.md](file-plugins.md)), under a head that asks to be
  heeded; a site the file of that name did not ask before says "New".
  What a site will see is said in the card's own words, not at its foot.
- **A plugin that can be turned on is a card**: its name, whether it is
  on, what it says it is, and its one button.

## With keys alone, and read aloud

- **Every page of the owner's begins with a way past the ways**, to the
  page itself: it is seen once the keys reach it.
- **What the keys stand on is drawn round**, on every ground.
- **Every field has its label**, and a list's own field its name for a
  screen reader; a drawing beside a word is hidden from one, and a
  drawing that stands alone has its word.
- **A page says once what it is**: one first heading, the ways named as
  the ways, the page as the page.

## A time

- **A time is said as a person says it**: "today, 21:14", "yesterday",
  "Sunday", "19 December", and with its year only where that is another
  than this one. Within a week either way a day has its name; the
  sentence it stands in says which way.
- **In the time of the machine the server runs on**, which is the
  home's: the pages have no script to ask the reader's own with. A
  machine that was told no place (a container without `TZ`) counts by the
  world's clock, and then an hour says so: "today, 21:14 UTC".
- **A guest's last day is said with the days it leaves**: "until
  Saturday, 3 days left".
- **The day a device was last used is a day of the same clock**
  ([devices.md](devices.md)), and is said the same way: "used today",
  "used yesterday".
- **How a time is said is the domain's**, with the moment and the place
  handed in; no page writes an hour by itself, and a test holds that.

## What a reader can tell apart

- **Light or dark is the reader's system's choice.** Every colour is
  said twice, once for each.
- **Words stand 4.5 to 1 or more from what they are read on, and the edge
  of a thing that is typed into 3 to 1**, on both grounds: what WCAG 2.2
  asks (1.4.3, 1.4.11). A test reads the sheet and holds each pair, so a
  colour that is changed is held again.
- **The brand's violet is not used for small words, nor under white
  ones.** It stands 4.23 to 1 from white and from the brand's ink alike,
  which is under what small words need. A button's ground is a deeper
  violet; a link is the brand's indigo on light and a lighter violet on
  dark.
- **What asks to be heeded is never said by its colour alone**: a rule
  beside it, and its own sentence.
- **The colours of a state, of a button's ground and of a link are the
  brand's** (`packages/brand`), as the mark is: a test holds the sheet
  equal to them, so that every face of the product says a state in one
  colour.
- **The reader's system font**: the pages bring none of their own.

## What the pages do not do

- **They show no title's picture.** The server asks nobody on the
  internet what a file is ([collection.md](collection.md)), so it has
  none to show.
- **They do not change by themselves.** What a page says is what was so
  when it was asked; a page that waits says that it asks again.
