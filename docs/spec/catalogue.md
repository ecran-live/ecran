# The catalogue

What an app shows of a film or a series: its name, what it is about,
who is in it, a series' episodes, and its pictures; the shelves an app
browses, and what its search finds. **A device asks its server for it
and nobody else.** The server asks a source on the
internet, with a key its owner got there, keeps a copy, and answers its
devices from the copy.

The source is TMDB (The Movie Database), behind one seam
(`domain.CatalogueSource`): `adapters/tmdb` is the one place that names
its hosts, its paths and the shapes of its answers. What is sent to
TMDB, and what TMDB sees of a home, is a page of its own:
[tmdb.md](../server/tmdb.md).

## What is feared

| | What | Held by |
|---|---|---|
| C1 | Somebody at the owner's browser points the server's asks at an account of their own | The key is kept by `acts.Catalogue.KeepKey` alone, on the owner's password given in that very form |
| C2 | The key is read off a page, an answer, an address or the log | It is kept in the records and handed to the source's adapter for one host, in a header; no page draws it back, no line of the log and no error has it |
| C3 | The key reaches a host that is not the source's | `fetch.FetchWithKey` holds the address to the one approved host before anything is sent, and follows no redirect |
| C4 | A device that is nobody's, or a guest's who is let in no longer, is answered | Every route of the catalogue's stands behind `ADevice`; the device's guest is looked up at every ask (`acts.Guests.held`) |
| C5 | A guest's device has the server ask its source without end, under the owner's key | A guest's asks that reach the source are counted (`GuestCatalogueAsks`, given back one every `GuestCatalogueEvery`) |
| C6 | The devices make the server burden its source | A device is answered from the copy; of two that ask for one thing, one asks; `CatalogueAtOnce` asks are under way at once; a source that failed is left alone for `CatalogueAgain` |
| C7 | A word of the source's reaches a screen as more than a word | Every answer is copied member by member through the domain's bounds (`ReadCatalogueTitle`), as it is read from the source and again as it is read back from the copy |
| C8 | Bytes that are no picture are handed to a device as one | A picture is a JPEG, a PNG or a WebP by its own bytes (`domain.PictureType`), held by the adapter and again by the act; the server says its type, and every answer says `nosniff` |
| C9 | A word of the source's becomes an address, or a file's name | A picture is asked for by a size and a file's name that `adapters/tmdb` made itself, and an id of IMDb's by a number it read itself; a file of the copy is named by an IMDb id, a language's two letters, numbers and a shelf's id as the server spells it, and where a thing is kept by the source's own word, by that word's hash |
| C10 | What the source said is kept past its time, or past its key | Everything goes `CatalogueKept` after it was fetched; taking the key out throws the copy away in the same act |
| C11 | A page says which titles a home looked at | The owner's page says how many titles and pictures are kept, and never which |
| C12 | A device learns where the catalogue comes from, or why it failed | An answer names no source and carries no word of its own for a title or a picture; a source that fails is "unavailable" to a device, and why is the owner's |
| C20 | A guest who is not let see the collection learns from a title's page which files a home has | Where there is no catalogue, a title is said from the files to a device that is answered from the collection alone (`acts.Catalogue.held`); to any other there is no catalogue |
| C21 | A server with no key asks somebody after all, or makes up what no file says | What is said is the files' own: a name, a year, the numbers of the episodes there are files of (`domain.HeldTitle`); no source is asked, and a title with no name is not said |
| C13 | A device's word for a shelf goes on as a file's name, or into an address | A shelf is one of the shelves the server names, by its exact id (`domain.ReadCatalogueShelf`): what goes on is the server's own spelling |
| C14 | A shelf is asked for with what is for adults alone | Every list that is not TMDB's own is asked for with `include_adult=false`, in so many words, and so is a search; a line that says it is for adults alone is left out |
| C15 | A genre is asked for by a number that is another genre's | A genre's number is read from the source's own list by the genre's name, at each ask; none is written in the code |
| C16 | A title reaches a device that nothing can be kept or played by | A title of a list is told only by IMDb's id, which is held as one by the adapter and again by the act; one that has none is left out |
| C17 | A list with holes is kept as whole | Where the id of one title of a list could not be asked for, the shelf is not told and not kept |
| C18 | What somebody typed is read off an address, a file, a page or the log | A search is sent in a body; its answer is held in memory, for `CatalogueSearchHeld`, `CatalogueSearchesHeld` of them at the most, and neither is written; no error carries the words |
| C19 | What somebody typed breaks out of its place in the address the source is asked at | `domain.ReadSearchWords` takes one line of a length, and the adapter escapes it into the one member of the address it is |

## The key

The owner pastes TMDB's "API Read Access Token" at the page
"Catalogue", with their password in the same form: with a key the
server asks a second host on the internet by itself, so giving one
widens the server, as naming a folder does. `ReadCatalogueKey` takes
one line of the characters a token is written with, and nothing a header
could be broken with. The source is asked whether it takes the key
before it is kept: a key it refuses is not kept, and one it could not
be asked about is.

Taking the key out narrows, and takes a sign-in. The copy goes with it:
TMDB's terms end the right to what was fetched when the licence ends.

**No variable carries a key.** `ECRAN_CATALOGUE=off` switches the
catalogue off: the server then asks its source nothing, the page has no
form and says so in the variable's name, and a key given before waits.

## Until there is a key

A server with no key, or with the catalogue switched off, asks nobody.
**Of a title its own folders hold, it says what their files say and
nothing else** (`domain.HeldTitle`, through `acts.Collection.Held`): the
name and the year that were read from a file's or a folder's name
([collection.md](collection.md)), and of a series the episodes there are
files of, by their two numbers, in order. No words, no picture, no day
and no name of an episode: nobody was asked for one. A file of several
episodes is each of them, an episode in two files is one, and an episode
there is no file of is not listed. The name is that of the file changed
last that has one, as the collection's row names a title. **A title
whose files give no name is not said**: a title is drawn by its name,
and the server makes none up.

**It is said to a device that is answered from the collection, and to no
other**: a guest who is let see a plugin and not the collection is told
that there is no catalogue, as of a title no file is of, so that a
title's page does not say which files a home has.

**To everything else of the catalogue's it answers "no-catalogue"
(404)**: a title its folders hold nothing of, a series that only a plugin
has among them; every picture; the shelves; the search. An app has one
sentence for that. The rows of its own collection and of its plugins
(`GET /v1/rows`) are another thing, and stand. What a profile has to go
on with, what plays next and what it has finished are said from the
places and from those episodes ([next.md](next.md)).

Once there is a key the source is asked, and the files say nothing in
its place.

## What a device asks

`GET /v1/titles/<imdb id>?kind=…&language=…` is the contract's `title`,
and `GET /v1/pictures/<imdb id>/poster`, `/wide`, `/logo` and
`/<season>/<episode>` a picture's bytes. Both stand behind `ADevice`: a
picture is no address a device opens by itself, and is asked for with
the credential, encrypted, as everything is.

- **A title of any id may be asked of**, also one the server has nothing
  to play of: the apps browse and search more than a home holds.
- **A guest's device is answered as one of the home's**, for as long as
  its guest is let in.
- **The language is the app's**: two small letters, English without
  them. Where the source has no words of a title in it, its English
  ones are told. A copy is kept for each language a device asked in;
  a picture once, but for a title's name as artwork, which is in a
  language.
- **The rating is the source's own**, with one decimal, and is told
  only where `RatingVotesLeast` people voted: under it a number says
  little.

## The shelves

A shelf is a row of the catalogue's to browse: what is popular, new,
best rated or trending, of films or of series, of one genre or of
anime. **The server says which shelves a page has, and an app words and
draws them** (`domain.CataloguePage`): `GET /v1/shelves?page=…` is the
contract's `shelves`, for the pages `home`, `series`, `movies` and
`anime`, and asks nobody. A shelf says what it is (a kind, an order, a
genre in the server's own word, whether it is anime, the year of what is
new), so that an app needs to read nothing out of its id; an app leaves
out a shelf it has no words for, and so a shelf that is added is a
change to the server alone.

`GET /v1/shelves/<id>?language=…` is the contract's `shelf`: its
titles, in its order, each with its ids, its name, its year, what it is
about, its rating and which pictures there are.

- **A shelf is not a row.** A row (`GET /v1/rows`) is the server's own,
  of its collection and of its plugins.
- **The source lists a title by a word of its own, and by no id of
  IMDb's**, and everything a server keeps of a title is by that id. So
  each title of a list is asked for its id, once
  (`acts.Catalogue.imdb`): what was learnt is kept in the copy, and what
  the list said of the title with it, so that its poster costs no ask of
  its own. A shelf that is shown for the first time is so one ask and
  one more for each of its twenty titles, `CatalogueAtOnce` at once;
  after that it is the one ask a day.
- **A title the source has no id of IMDb's for is left out**, and is
  believed to have none for a day.
- **Where one id could not be asked for, the shelf is not told**, and
  not kept: a list with holes would say for a day that the others are
  not on it. The ids that were learnt are kept.
- **A shelf stands a day**, as a title's words: after it a device is
  answered at once with what is kept, and the list is asked for anew
  behind the answer. Nothing is fetched ahead: a shelf is asked for when
  a device first wants it.
- **What is new is of the year the server's clock is in.**
- **Anime is animation whose country of origin is Japan**, as the
  source files both; the best rated of it are of the titles
  `RatingVotesLeast` people voted on.
- **A genre is asked for by the number the source's own list gives its
  name**, read at each ask: a genre that list does not have is a shelf
  that is not there ("not-found"), and is believed not to be for a day.
- **The rating on a shelf is the source's own**, told as a title's is.

## A search

`POST /v1/search` is asked with the contract's `search-ask` (what was
typed, and the app's language) and answers its `search`: the series and
the films the source finds, the first twenty of each.

- **What somebody typed is sent to the source**: the one thing a home
  tells it in words. It goes from the home's address, with the owner's
  key, and says nothing of the device or of who typed. The owner's page
  and [tmdb.md](../server/tmdb.md) say so.
- **It is sent in a body, never in an address**: an address is what a
  proxy in front of a server writes down.
- **The answer is held in memory for an hour, and written nowhere**:
  not to the records, not to the copy, not to the log. The same letters
  typed again within the hour ask the source nothing; two hundred
  answers are held at the most, the oldest going first; taking the key
  out, or throwing the copy away, lets go of all of them.
- **One line of 2 to 100 characters** (`domain.ReadSearchWords`): fewer,
  more, or a second line, is refused and sent to nobody, and is not cut
  to fit, since half of what was typed is another search.
- The ids of what was found are learnt and kept as a shelf's are; a
  title that has none is left out.
- **A guest's searches are counted** with their other asks of the
  source.

## What a press does

What a profile has to go on with, what a title's Play means and what
was watched are read from the profile's places and from what the
catalogue says of a series' episodes ([next.md](next.md)). **The titles
a profile played last are asked for as a title's page is**: from the
copy, from the source where the copy has none, and anew behind the
answer where the words have stood a day, a few at once. A guest's asks
that reach the source are counted with their others.

## The copy

Kept in the folder `catalogue` inside the records' folder, by
`adapters/records.Catalogue` alone: what a title was found as, a title's
words in a language, a picture, a shelf's titles in a language, the id
of IMDb's a title of the source's was learnt to have, a file each. It is a copy and no record:
a file of it that cannot be read is as one that is not there, and the
source is asked again.

- **A title's words, and a shelf, stand a day** (`CatalogueWordsFresh`).
  After it a device is answered at once with what is kept, and the
  source is asked anew behind the answer: a series' new episode is a day
  away at the most.
- **Nothing is kept longer than 90 days from its fetch**
  (`CatalogueKept`), half of the six months TMDB's terms allow. The day
  a file was fetched is in its name, so that how old it is does not hang
  on a disk's clock.
- **The whole takes 2 GB at the most** (`CatalogueMost`): over it, the
  pictures handed out longest ago go first.
- The owner's page has a button that throws all of it away.

## When the source fails

A device is told "unavailable" (503) with when to ask again, and
nothing of why. The owner's page says whether the source refused the
key or did not answer, and when; the log has one line a failure, not one
an ask. For a minute after a failure nobody's asking makes the server
ask again; what is kept is still told.

## The stage

A server built for a stage (`-tags stage`) has a stand-in in the
source's place (`internal/standin.Catalogue`): made-up words, pictures
drawn by the program, a few titles on every shelf, a search that finds
the ones it knows by name, and nobody asked. It says so as it starts. A
release is built without the tag and has no way to be told of another
source: there is no variable for it.

Every series of the stand-in's was shown long ago but one, whose second
season is being shown: an episode yesterday, one today and one tomorrow,
by the machine's own day. An app's tests against a stage have in it an
episode that is new and one that is still to come
([next.md](next.md)), which a catalogue of old series alone cannot
show.

A stage gives a key only to a server that said it stands in. Started
over a server built without the tag it gives none, and is then a server
with no key, which answers from the stage's own folder of files.

## What was run, and what was not

**Nobody asked TMDB's API with a key while this was built**: the
adapter is held to answers in the shapes TMDB's own reference gives,
with made-up values, through a double of the internet. The three sizes a
picture is asked at (`w500`, `w1280`, `w300`) were asked of TMDB's
picture host, which takes no key, with the path its own documentation
uses as an example.

Of the lists and the search, read on the pages of TMDB's reference and
asked of nobody: the addresses, their members and what a line of a list
holds. **Not read, since each is an ask with a key**: the genres' own
list (their names here are the ones the reference's pages use, and a
name that is not on the list is a shelf that is not there), how many
lines a page of a list holds (twenty are taken at the most), and which
titles "animation whose country of origin is Japan" leaves out.

## What stays open

- **A poster is kept once a title, and a list is in a language**: where
  the source has a poster in the app's language, the first device to ask
  decides which one every device is shown for 90 days.
- **A title's name on a shelf is the list's, and on its page the
  title's own**: both are asked for in the app's language, at different
  moments, and a name the source's people changed between them differs
  for a day.
- **A title that gets its id of IMDb's after it was listed** is left out
  for the day it was believed to have none.
