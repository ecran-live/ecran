# The collection

What the server plays by itself: the films and episodes in the folders
it is given, by its owner at the page or by whoever starts it. How a
folder is named, how a file is known, when the folders are read, what
is kept of them, what a device is told, how a file is played, and what
the owner does on the page.

```
 the folders named                 the server                                    a device
 ─────────────────                 ──────────                                    ────────
 "Add a folder", at the page; or
 ECRAN_COLLECTION=/srv/films:/srv/series
   Night of the Living Dead  ────▶ reads them at the start, every hour,
     (1968) [imdbid-tt0063350]/    and at the owner's word; writes nothing there
       ….mkv                       each video file: the film or the episode it is,
   Friends (1994)/                 by its name, an NFO beside it, or the owner
     tvshow.nfo                    holds what it found in memory
     Season 01/
       Friends - S01E02.mkv                                       ◀── POST /v1/versions
                                   its files of that title first, then the plugins' ──▶
                                                                  ◀── GET /v1/rows
                                   "collection/new" first, then the plugins' rows  ──▶
                                   opens the file inside its folder ◀── GET /v1/play/<reference>
                                   sends it as what its first bytes say it is      ──▶
```

## What is feared

A folder's files are the operator's own, but their names and their
contents are somebody else's: a film downloaded, a folder shared, a
file a guest could drop on a share.

- **A name drawn as markup**, or one that forges a line: a file called
  `<script>….mkv`.
- **A path that leaves the folder**: a `..`, a link that points
  elsewhere on the machine, a name that is a whole path.
- **A file that is no regular file**: a FIFO named as a film, which an
  open would wait on for good; a device.
- **A tree without end**: folders nested without end, millions of files.
- **A file dressed as a film**: a list of addresses, a page or a script
  named `.mkv`.
- **An NFO file that is not what it seems**: XML that names entities,
  nests without end, or is larger than any NFO.
- **An unplugged drive taken for a collection whose files all went.**
- **A folder named by somebody who is not the owner**, or the machine's
  folders shown to them: a browser left signed in, a sign-in's token
  that was copied, a form sent from another site.
- **The server's own records named as a folder of films.**

## The folders

The folders are named in one of two places, at most 16 of them:

- **By the owner, at the page**: "Collection", "Add a folder". They are
  kept ([records](../server/records.md)), and are the collection's at
  every start from then on.
- **By whoever starts the server, in `ECRAN_COLLECTION`**
  ([configuration](../server/configuration.md)): whole paths. **Where
  the variable is set, it rules**: the folders are the variable's
  alone, the page says so in the variable's name and has no form, and
  what the owner named there before stays kept, unread, until the
  server is started without it. A folder of the variable's need not be
  there when the server starts: a drive may be mounted later.

**The server only reads them.** It writes nothing into a folder, makes
nothing there, and moves nothing.

### A folder named at the page

Naming a folder widens the server: every device that sees the
collection is shown what the folder holds.

- **The form carries the password**, and the act takes no other word
  for it: not the sign-in, and not a password given a moment before
  ([owner.md](owner.md)). A wrong one is counted as every wrong
  password is.
- **A folder is a whole path, and is there.** It begins at the
  machine's root or a drive, is one line of text of at most 512 bytes,
  and is a folder the server can open at that moment. A `~` for the
  home folder is a shell's word and is not read, and the page says so.
  A path is made plain before it is kept: `/films/../series` is
  `/series`.
- **Not the folder the server keeps its records in, nor one inside
  it**, by whatever link or spelling leads there. A folder that holds
  the records' folder may be named: only a file named as a video is
  read, and nothing of the records is one.
- **Not a folder that is one already, holds one or stands in one**, by
  whatever link or spelling: its files would be listed twice.
- **It is read at once**, with the others, beside the page's answer:
  no start is needed. The server's secret is made then, where no
  plugin had it made ([asking.md](asking.md)).
- **Removing one takes a sign-in and no more**: it narrows the server.
  Its films are told to no device from that moment and a reference to
  one answers `ended`; nothing in the folder is touched. The ids typed
  for its files stay until they are forgotten.

### The list of the machine's folders

To find the folder, the owner is shown the folders of the machine the
server runs on, a step at a time. The list begins at the home of the
account the server runs as, at the drives (each folder of `/Volumes`
on macOS; `/media`, `/run/media` and `/mnt` on Linux; each drive's
letter on Windows) and at the root of the machine's folders.

- **Shown only in a sign-in in which the password was given within the
  last ten minutes** ([owner.md](owner.md)): the names of a machine's
  folders say much about whose it is. Without it the page asks for the
  password. The form to add a folder carries its own, and is there
  without the list.
- **Folders' names, never a file's.** Only the folder walked into is
  read, and of it only which of its entries are folders.
- **Nothing hidden, and no link.** A name that begins with a dot is
  passed over, as the collection's own read passes it. A link is
  neither listed nor followed, so the list is the machine's folders as
  they stand, and has no loop. The path of either can be typed.
- **A folder's name is somebody else's text**, and is drawn as text.
  One that is not text, or is longer than 255 characters, is passed
  over, and the page says how many were. The folder walked into
  travels in the address as a query, written so that a browser takes
  it as it stands.
- **Within bounds**: at most 500 folders of one folder are listed, and
  at most 20,000 of its entries are read to find them; the page says
  how many more there are.
- **What is no folder is said to be none**: a file, a FIFO (which is
  opened without waiting), a folder the system does not let the server
  into.

## How a file is known

A device asks about a title by the id its catalogue knows it by, IMDb's
([asking.md](asking.md)). A file is known by that id, and by nothing
else:

- **In its name, or a folder's**, in any of the spellings the media
  servers and the tools that name files write: `[imdbid-tt0063350]`,
  `{imdb-tt0063350}`, `[imdb=tt0063350]`, `(imdbid=tt0063350)`, or the
  id alone, `tt0063350`, standing as a word of its own.
- **In an NFO file beside it**, in Kodi's form, which those tools write:
  `<uniqueid type="imdb">`, `<imdbid>`, an `<id>` that is one, or a
  file that holds an address of IMDb's. A film's is the NFO of its own
  name or its folder's `movie.nfo`; a series' is its folder's
  `tvshow.nfo`.
- **Typed by the owner**, at the page, for a file that carries none:
  once for a film, once for a series and all its episodes.

**The server asks nobody on the internet what a file is.** (What a title is, once a file has its id, is the catalogue's to say: [catalogue.md](catalogue.md).) A file that carries no id
is listed on the owner's page under the name and the year read from it,
with a link to IMDb's search, which the owner's own browser opens.

- **An episode is `S01E02` or `1x02` in its file's name**, and nothing
  else, under a folder that carries its series' id: the nearest one
  above it whose name or `tvshow.nfo` gives one, up to the named folder
  itself. A file of several episodes is `S01E02-E03`. Season 0 holds the
  specials. Another numbering (an episode's number alone, a date) is
  not read: such a file waits for its name to be changed.
- **A film's id is in its own file's name or NFO**, or in its own
  folder's name or `movie.nfo`, never in a folder above that: a folder
  of many films names none of them.
- **A name that could be read two ways is read as nothing**: two
  different ids, two different episodes. A file read as nothing waits
  for the owner; one read wrong would play the wrong film.
- **Several files of one title are its versions**, the tallest picture
  first. A version's picture height and range are the release's words
  in its name (`2160p`, `1080p`, `4K`; `HDR10`, `HDR10+`, `DV`, `HLG`);
  its languages are not known.

### What is passed over

- Anything hidden (a name that begins with a dot), a system's own
  folders (`@eaDir`, `#recycle`, `$RECYCLE.BIN`, `lost+found`, …) and a
  film's extras (`Extras`, `Featurettes`, `Trailers`, `Samples`, …).
- A sample or a trailer: `sample.mkv`, `Film-sample.mkv`,
  `Film.trailer.mp4`.
- A file whose name does not end as a video's (`.mkv`, `.webm`, `.mp4`,
  `.m4v`, `.mov`, `.avi`, `.ts`, `.m2ts`, `.mts`).
- **A link, a FIFO, a device, a socket**: only a regular file is taken,
  and a link is not followed, to a file or into a folder.
- A file whose path is not text (a control character, a character that
  only steers the text, a name that is not UTF-8): neither drawn nor
  told. The page says how many there were.

### NFO files

An NFO is read to its IMDb id and no further: at most 64 KiB, at most
32 elements deep. Go's XML reader expands no entity a file declares, so
an entity is neither fetched nor multiplied, and an id given only by an
entity is none.

## When the folders are read

- **At the start**, beside the server's first answers: until that read
  ends, the collection is empty.
- **Every hour**, unless whoever runs the server says otherwise
  (`ECRAN_COLLECTION_EVERY_S`, or `off`).
- **When the owner adds a folder**, at once.
- **At the owner's word**, at the page.

They are read, not watched: a watch sees nothing of a folder on another
machine's share. One read runs at a time.

**What a read finds is held in memory and kept nowhere**: it is made
again at every start, from the folders. Only the folders the owner
named and the ids the owner typed are kept
([records](../server/records.md)).

### A file that went, and a folder that cannot be read

- **A file that went** is no longer listed after the next read, and a
  reference to it answers `ended` from the moment it is gone.
- **A folder that cannot be read whole**, is not there, or holds nothing
  keeps what the last read found, and the page says why. An unplugged
  drive leaves its mount point empty, and that is no folder whose films
  all went. A folder emptied on purpose keeps its last findings until the
  server starts again.
- **A folder past the bounds** is read to them and no further, and the
  page says so: 16 folders deep, 200,000 files, 2,000,000 entries.

## What a device is told

- **`versions`**: the collection's files of the title asked, before any
  plugin's versions, each with its reference ([asking.md](asking.md)).
  A version's label is its file's name without its ending; its file's
  name and size, its picture's height and range are told where known.
  Where every plugin fails, the collection's versions are still told,
  and the answer says it is partial; where the collection holds nothing
  of it either, the device is told `unavailable`.
- **`rows`**: the collection's row first, `collection/new`, "My
  collection": its titles, the one with the newest file first, at most
  100. A file without an id is in no row.
- **`title`, and what a press does, where the server has no catalogue to
  ask**: the name and the year read from the files' names, and of a
  series the episodes there are files of
  ([catalogue.md](catalogue.md), "Until there is a key";
  [next.md](next.md)). Nothing else of a file is in it: no path, no
  folder, no release word. With a key the catalogue is asked instead.
- **`skip`**: nothing is known of a file of the collection.
- **`started`**: no plugin is told of a play of the collection, and
  nothing is kept of it.

**A version's reference names the collection and the file by an id of
the server's own**, sealed as every reference is: no path is in it. It
is looked up at every use: the file must be one the last read found.
`collection` is the collection's name where a plugin's would be, and no
plugin may be named so ([plugins.md](plugins.md)).

## How a file is played

As a plugin's version is ([play.md](play.md)): the same address, the
same reference looked up at every request, the same count (two plays a
device), the same cut at a taking back, the same words. What differs:

- **The file is opened through its folder alone**: no path, no link and
  no name leads out of it. It is opened without waiting, and only a
  regular file is taken, so that a FIFO put in a film's place is found
  to be one rather than waited on.
- **Its first 4 KiB say what it is**, read at every play before a byte
  is sent: Matroska and WebM by their header and its kind, MP4 and
  QuickTime by their `ftyp` box, AVI by `RIFF`, MPEG-TS by its sync byte
  every 188 bytes (192 for Blu-ray's). That is the play's type. Anything
  else is no film, whatever its name says, and is `unavailable`.
- **The whole, or one range**, answered by the server itself: `200`,
  `206` with its range, `416` past the end. The size is the file's when
  it is opened.

## The owner's page

"Collection", for the owner signed in:

- each folder, when it was last read, its films, series and episodes,
  or why it could not be read, and how many files were passed over for
  a name that is not text; beside each, "Remove";
- "Add a folder", which leads to the list of the machine's folders and
  the form; or, where `ECRAN_COLLECTION` is set, that the folders were
  named when the server was started, by which variable, and how many
  named at the page wait;
- every file without an id, at most 500, under the name and the year
  read from it, with a field for its IMDb id or its address on IMDb, and
  a link to IMDb's search; a series once, for all its episodes;
- "Read the folders again";
- the ids typed, each with "Forget".

An id is typed only for a file or a series' folder the last read found,
and only of its kind: an id typed for a series' folder names no film
that later comes to stand at that path. Typing an id asks for no
password again: it changes which title a file is listed under, and
reaches nothing beyond the folder.

## What stays open, and is said

- **Whoever has the owner's password can have the server read any
  folder its account can read**, and what is named as a video there
  then plays to the devices. The account the server runs as is the
  bound: one that reads the films and little else reads little else.
- **The names of the machine's folders cross the home's network in the
  clear** where the page is opened over plain HTTP from another machine,
  as the password does: only where the operator let the pages through
  ([encryption.md](encryption.md), "The operator may let them
  through").
- **Where a system asks its person before a program reads a folder**,
  as macOS does for some, the question comes up on the server's own
  machine. Until it is answered the page waits, and may be cut; a
  folder the system keeps the server out of is said to be none.
- **An empty folder is not told from a drive that is not mounted**: the
  page says that it holds nothing and that the two look the same, and,
  where the folder held films before, that they stand.
- **A file is not read past its first 4 KiB.** One whose head is a
  film's and whose rest is not is sent; what a file does to a player is
  the player's to hold.
- **A file growing under its final name** (a download that writes no
  partial name) is played as far as it was when opened.
- **A read of a file on a share that stops answering** can hold that
  play, since a read from a disk cannot be ended from outside.
- **A folder emptied on purpose** keeps its films listed until the
  server starts again.
- **An episode numbered otherwise than its catalogue** (a broadcaster's
  cut, anime's absolute numbers) is listed under the numbers in its name.
- **A hard link to a file elsewhere on the same disk** is that file:
  no path leads out, but the file was put there by whoever could.
