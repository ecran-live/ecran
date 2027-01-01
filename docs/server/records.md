# What the server keeps

Everything the server keeps is in the folder `ECRAN_DATA_DIR` names.
It sends nothing anywhere but to the plugins its operator named, on the
same machine or the home's network, and to that network its own name
and address ([finding.md](../spec/finding.md)). **Of the internet it asks
what a file plugin its owner approved wants fetched, from the hosts the
owner was shown** ([file-plugins.md](../spec/file-plugins.md)), telling
such a host an address and nothing of the server, a device or a person;
**and two things by itself**: of the project's update feed, whether a
newer version is out ([the-update-feed.md](the-update-feed.md)), and, once
its owner gave it a key, of TMDB what a film or a series is
([tmdb.md](tmdb.md)). With no file plugin kept, `ECRAN_UPDATES=off` or
"Off" chosen at the page, and no key, it asks nothing on the internet.
It reads the collection's folders and writes nothing into them.

## The folder

| File | What it is |
|---|---|
| `records.json` | The records, whole. Absent until the server has an owner. |
| `lock` | Empty. The server holds a lock on it while it runs, so that a second server on the same folder refuses to start. |
| `records.json.new-…` | There only during a write, or after one that the power cut short. The server takes it away at its next start; the records are never in it alone. |
| `catalogue/` | The copy of what the catalogue's source said: `found/`, what a title was found as; `titles/`, a title's words, a file a language; `pictures/`; `shelves/`, a shelf's titles, a file a language; `ids/`, the IMDb id a title of the source's was learnt to have. A file's name is an IMDb id, a language's two letters, a picture's word or an episode's numbers, a shelf's id as the server spells it, or the hash of the source's own word for a title, and the day it was fetched. **What somebody typed into a search is in none of them**: a search's answer is held in memory. A copy and no record: all of it may be deleted, and the source is asked again. Absent until a device asks of a title on a server whose owner gave it a key. |
| `people/` | What is kept of the people who watch: a folder for the home (`home`) and one for each guest, and in it up to four files a profile: `<profile>.places.json`, where its films and episodes stand; `<profile>.history.json`, its plays; `<profile>.list.json`, the titles on its list; `<profile>.choices.json`, what it chose. A guest's id and a profile's are written in hex. Absent until a device tells one of them. |
| `updates/` | Only on a server that something installs a newer version for, which is one the app on Windows started, or the app on a Mac where it can put a newer one in its own place: the setup, or on a Mac the image, of the newer version that the server fetched, one file at the most, under the release's own name for it; and while one comes, a file `coming.new-file`. It is no record: all of it may be thrown away, and the server fetches it again ([releases.md](../spec/releases.md), "A newer version, fetched"). |

`records.json` is written whole at every change: to a new file beside
it, forced to the disk, then put in the old one's place. At any moment
the file is the records before a change or the records after it. The
records are few, and the server keeps no log, so nothing in the folder
grows past its most: **the server reads at most 4 MiB of records at a
start, and writes nothing larger**. A change that would make them so is
refused, and the records stay as they were.

A file that cannot be read as records (cut short, of another version,
with a member the server does not know) **is a refusal to start**, and
is left as it is: the server does not start afresh over it.

**What a person watched is not in the records**: it changes as a play
goes, and the records are written whole at every change. It is files of
a profile's own under `people/`, each written the same way (a new file,
forced to the disk, put in the old one's place): where its films stand,
**of which at most 256 KiB is read and nothing larger written**; the
history of its plays, **of which at most 1 MiB is**; its list, **64
KiB**; and what it chose, **512 KiB**. A file there that cannot be read
does not stop the server: it is moved aside as it is
(`<profile>.places.json.unreadable`, and so for each of the four, the
last one only), the log says so, and that profile begins again: its
places, its list and its choices with what its devices tell
([places.md](../spec/places.md), [list.md](../spec/list.md),
[choices.md](../spec/choices.md)), its history with its next play
([history.md](../spec/history.md)).

## The records

| Record | What is kept | Why | Until |
|---|---|---|---|
| The owner | The password's Argon2id hash with its salt and parameters, never the password. The moment the server was made theirs. | To know the owner's password when it is typed, and that the server has an owner. | The owner is taken out by hand ([running.md](running.md), "Make it yours"). The hash is replaced when the password changes. |
| The server's key | A private key (ECDSA, P-256), and the moment it was made. It is made when the first device is paired. | Every paired device is handed its public half, to know the server by. | For as long as the records are kept. Taken out by hand, every device has to be paired again. |
| A device, one for each that is paired | The name the device gave itself and the word for what it runs. An id, and the SHA-256 of its secret, never the secret. The moment it was paired. **The day it was last used, and no more than the day.** The id of the guest whose it is, if it is one's. | To know a device's credential when it is sent; for the owner to tell the devices apart, and one that is used from one that was forgotten. | The owner takes the device, or its guest, back, on the page. |
| A guest, one for each | The name the owner gave them and an id. What they see: the collection or not, and plugins by name. The moment they were let in, and the moment their last day ends. Of a link nobody used yet, the SHA-256 of its secret, never the secret, and the moment it was made. | To hold a guest's devices to what they were given, and to know a link when it is opened. | The owner takes the guest back, on the page. One whose last day has ended stays until then: they may be given another. The link's goes when a device is paired by it, when the owner takes it back or makes another; past its seven days it stands for nothing. At most 32. |
| A plugin that is on, one for each | Its name, as the operator named it; the kinds it is asked; the moment it was turned on. **Not its address and not its key**, which the operator's variables and file hold. | To ask a plugin only what it said it answers when the owner turned it on. | The owner takes it out, on the page. |
| The server's secret | 32 random bytes, and the moment they were made. It is made when the first plugin is turned on, or when the collection has its first folder: at a start with one named, or when the owner names one. | Versions' references are sealed under a key drawn from it, and devices' marks for each plugin are made under another. | For as long as the records are kept. Taken out by hand, every reference ends and every plugin sees new marks. |
| A file plugin, one for each that is kept | Its text, whole, and the SHA-256 of it. Its name, its version and the hosts it may be fetched for, as its head said them when the owner approved it. The moment it was approved. | To run the text its owner approved and no other, and to fetch for it from the hosts its owner was shown and no other ([file-plugins.md](../spec/file-plugins.md)). | The owner takes it out, on the page; a new text approved under its name takes its place. At most 8, each of at most 256 KiB. |
| An id typed for the collection, one for each | The folder as named, the path below it of a film's file or a series' folder, whether it is a film or a series, its IMDb id, and the moment it was typed. | A file that carries no id in its name or an NFO is known by the one the owner typed ([collection.md](../spec/collection.md)). | The owner forgets it, on the page. At most 2,000. One for a file that went stays until it is forgotten. |
| A folder of the collection, one for each that the owner named at the page | Its whole path on the server's machine, and the moment it was named. Nothing of what it holds. | To read it at every start, with no variable to name it ([collection.md](../spec/collection.md)). | The owner removes it, on the page. At most 16. While `ECRAN_COLLECTION` is set they stay kept and are not read. |
| The server's name | The name the owner gave it at the page, and the moment. | To be called so at every start ([finding.md](../spec/finding.md)). | The owner gives it another. While `ECRAN_NAME` is set it stays kept and is not used. |
| What the owner chose of the updates | What to be told of (every release, security fixes only, nothing) and the channel (stable, beta), and the moment it was chosen; and, on a server that something installs a newer version for, whether that version's file is fetched by itself, and whether it is installed by itself, which is written only where the owner switched it on. Absent until the owner chooses. | To ask the update feed, and to tell, as its owner chose at every start ([releases.md](../spec/releases.md)). | The owner chooses otherwise. While `ECRAN_UPDATES=off` is set it stays kept and is not used. |
| The newest release the update feed gave, one of each kind | Of the newest stable release's list and of the newest beta's that the server held: its version, its day and the lowest safe version it said. **Of its files one line at the most**: the name, the size and the SHA-256 of the file that is installed on the server's machine, where something installs one. Nothing else of an answer. | A server that starts again tells its owner what it told before, before it asks anybody, and takes no older list in a held one's place. | The feed gives a newer one. |
| The version the server had installed by itself | Only where the owner switched on "Install a newer version by itself", and the server then said the word to install: that version, and the moment. One at the most. Nothing of a play or a device: that no device had played for 30 minutes is known from a count in memory, which is not kept. | An install ends the server: the one that starts after it says on its page that it was installed by itself, and when; and where the install left the old server running, that version is not tried by itself again ([releases.md](../spec/releases.md), "A newer version, installed by itself"). | The server says the word by itself of a newer version. |
| The catalogue's key | The key the owner got from TMDB and pasted at the page "Catalogue", whole, and the moment it was given. **It is a secret of the owner's: whoever reads the records' file reads it.** | The server asks TMDB what a film or a series is, with it ([tmdb.md](tmdb.md)). | The owner takes it out at the page, or gives another in its place. |
| A profile, one for each of the home's people and for each under a guest | The id its device made, its name, the number of its colour and the name of its picture, as a device said them; the id of the guest it is under, if it is under one; the moment it was first kept. Nothing of what anybody watched: that is beside the records (below). | A profile made on one device is on every device of the same home, or of the same guest ([profiles.md](../spec/profiles.md)). | A device of that home or guest takes it out, or the owner forgets it, on the page. A guest who is taken back takes theirs along; 30 days after a guest's last day ended theirs go by themselves. At most 6 a home, and 6 under each guest. |

The file's `version` moves when a record changes what it means or
goes. A record that is added does not move it: a server refuses a file
with a member it does not know, so an older server does not start on a
newer server's records.

## What is kept of what a person watched

Beside the records, files of a profile's own ([places.md](../spec/places.md)):

| What | What is kept | Why | Until |
|---|---|---|---|
| A place, one for each film or episode a profile left, watched or forgot | The film's IMDb id, or the series' with a season and an episode. Whether it was left, watched or forgotten; where it was left, in seconds, and how long it is. The moment it was so, by the server's clock. **No name of a title, no file or release it played from, no device, no address.** | A film left on one device goes on at its minute on another device of the same home, or of the same guest. | A device of its people forgets it: the line then says "forgotten" for 30 days, so that their other devices hear of it, and goes. Its profile is taken out, or its guest taken back; 30 days after a guest's last day ended. Past 500 a profile, the oldest. |
| A line of a history, one for each play of a profile | The film's IMDb id, or the series' with a season and an episode. How far the play went: where it was left, in seconds, and how long it is, or that it was watched. The moment the play was first heard of and the moment it was last, by the server's clock. **The id of the device it played on**, and an id of the line's own. **No name of a title or of a device, no file or release it played from, no address.** | Somebody who asks what they played, when and on which screen, is answered on any device of theirs ([history.md](../spec/history.md)). | A device of its people forgets it, or all of them: at once. Its profile is taken out, or its guest taken back; 30 days after a guest's last day ended. Past 2,000 a profile, the oldest. A device that is taken back takes nothing: its lines then say no device. |
| A line of a list, one for each title a profile put on its list, or took off it in the last 30 days | The film's or the series' IMDb id, whether it is on the list or was taken off, and the moment it was so, by the server's clock. **No name of a title, no picture, no device.** | A title put on the list on one device is on the list on another device of the same home, or of the same guest ([list.md](../spec/list.md)). | A device of its people takes it off: the line then says "off" for 30 days, so that their other devices hear of it, and goes. Its profile is taken out, or its guest taken back; 30 days after a guest's last day ended. Past 100 titles on a list, the one put on longest ago. |
| What a profile chose | Which subtitles are on by themselves (a language, or none), how they are drawn (a size, a box), whether intros are gone past by themselves, each with the moment it was chosen. For each of at most 300 films and series, the sound and the subtitles chosen for it: the title's IMDb id, and each track's language, channels and **its own name as the file says it, which whoever made the file wrote**: at most 64 characters, none a control character. When its people last cleared what they chose for their titles. **No device.** | The subtitles chosen on one device are on, on another device of the same home, or of the same guest ([choices.md](../spec/choices.md)). | The tracks: its people clear what they watched, at once, on every device; past 300 titles, the ones chosen for longest ago. The rest is changed, never taken out. Its profile is taken out, or its guest taken back; 30 days after a guest's last day ended. |

**It is kept in the clear**: whoever holds the folder reads it. The
owner's pages say how many films and episodes a profile has there, how
many plays and how many titles on its list, and never which, when or on
what; of what a profile chose they say nothing.

**A line is made of what the device that plays tells**, and of nothing
else: what a device knew before the server kept a history is a place,
and no line. A play that goes on is held in memory and written when it
stands, so a server that stops without a word loses of it at most ten
minutes of how far it went.

## What is held in memory alone

Gone when the server stops, and never written:

| What | What is held | Until |
|---|---|---|
| A sign-in | A hash of the browser's token, when it was made, last used, and when the password was last given in it. Not the browser's address or name. | Signed out; 30 days; 7 days unused; the password changes in another sign-in; the server stops. |
| Wrong passwords | How many in a row, and until when the next try waits. | The right password; the server stops. |
| The first start | A hash of its word, when it opened, how many wrong words were heard. | The server has an owner; the server stops. |
| A code that was typed | The code, whose device it pairs, the hash of the link on whose page it was typed, and for each of the at most four askers it answered, the two messages of the proof and the key the two would share. Nothing of an asker's address or name. | One minute; a device is paired by it (the code itself goes then); another code is typed; the server stops. What came of it (paired, and which device; or nothing) is held ten minutes more, for the page to say. |

**Nothing is held of a file that was pasted and not approved**: the page
that shows it carries its text, and the approval sends it again.

**Nothing is held of the machine's folders as they are listed to the
owner**: each step of the list is read as it is asked for, and
forgotten.

**Nothing is held of a device that asks to be paired** while no code
stands: it is answered and forgotten. Nor of whoever asks on the
network which servers there are.

| What | What is held | Until |
|---|---|---|
| What went wrong with a plugin | The last time it was asked and did not answer, and why, in the server's words. | It answers again; the server stops. |
| What a guest asked lately | How many of their questions wait for an answer, how many lists they asked for that are not given back yet, and when that was counted. Not what they asked about. | The owner takes them back; the server stops. |
| What a guest changed lately | How many changes to their profiles their devices made that are not given back yet, and when that was counted. Not which. | The guest is gone when the server next looks, once an hour; the server stops. |
| What a guest told lately | How many times their devices told where films and episodes stand that are not given back yet, and when that was counted. Not which, and not of what. | The guest is taken back, or gone when the server next looks; the server stops. |
| Codes typed on a link's page | The link's hash, and how many. | A device is paired by it; the server stops. |
| A play while it flows | Its reference as the device sent it, which device (and guest) and which plugin it is of (or the collection), how many connections it has open, when the last one closed. Not the title, not the range. | Five seconds after its last connection closed; its device is taken back or its plugin taken out; the server stops. |
| What came of asking a file plugin | The rows it last answered, and when. Of the last ask that failed: when, why in the server's own words, and what the file itself said, at most 4 KiB of it. How many asks failed in a row, and when it is asked next. | Another text is approved under its name; it is taken out; the server stops. |
| What the collection's folders hold | Each video file's path below its folder, its size and when it last changed; the film or the episode it is, the name and year read from it, its release's words for its picture. For each folder: when it was last read whole, and why the last read failed. | The next read of that folder finds otherwise; the server stops. A folder that cannot be read keeps what the read before found. |
| How the server stands on the home's network | Each of the machine's networks of a home's by its name there, the machine's addresses on it, whether what the server says of itself last went out there, and if not, which of three reasons. The name it is announced under. | The announcer next does anything; the server stops. |
| What came of asking the update feed | When the feed was last asked and when an ask last ended with nothing amiss; the versions of the lists the last ask was given; why the last ask learnt nothing, in the server's own words. Nothing else of an answer. (The newest list of each kind is in the records, above.) | The next ask; the server stops, and asks again a minute after it starts ([releases.md](../spec/releases.md)). |

## What is kept of what a device asks: nothing

What a device **tells** of where a film stands is kept (above). What it
**asks** is not:

**What there is to play is never kept**: asked again, the plugins are
asked again. **That a version began to play is told to its plugin and
kept nowhere**: of a play the server keeps what the device that plays
tells it and no more: where the film stands for the profile that played
it, and, where the device says the play is its own, a line of that
profile's history. **Rows are not kept**: a service plugin's are asked for again at
each question, and a file plugin's are held in memory from one ask of the
file to the next (above). **Nothing is kept of a fetch for a file plugin**: not the address, not
the answer. A version's reference is sealed and handed
to the device; the server keeps no copy of it. **A play is kept
nowhere**: the plays flowing are counted in memory, and a play's
address is not written into the log ([play.md](../spec/play.md)). The owner's first page says
which devices play at the moment it is asked, from that count, and what it said is kept nowhere
either ([devices.md](../spec/devices.md)). What a plugin does with
what it is told is the plugin's ([plugins.md](../spec/plugins.md)).

## The log

The server writes to its own output, and keeps no file of it. (On a
Mac the app that starts the server keeps what it wrote since its last
start, without the first start's word and to 1 MiB at the most, in
`~/Library/Logs/Ecran Server/server.log`, and the records are in
`~/Library/Application Support/Ecran Server/records`:
[on-a-mac.md](../spec/on-a-mac.md). As the package's service on Linux
its output is the service's journal, which the system keeps for whoever
runs the machine, and the records are in `/var/lib/ecran-server`; in a
container, the engine's log and a volume at `/records`:
[on-linux.md](../spec/on-linux.md). On Windows the app that starts the
server keeps what it wrote as the Mac's does, in
`%LOCALAPPDATA%\Ecran Server\server.log`, and the records are in
`%LOCALAPPDATA%\Ecran Server\records`:
[on-windows.md](../spec/on-windows.md).) It
writes: that it started and where it listens; the plugins and the
collection's folders it was named; that file plugins are switched off,
where they are, and that it does not ask for a newer version, where
that is switched off; that a newer version is out, once, and that it
could not learn whether one is, once a reason; the first start's word, once; a line when something
inside it failed, a folder of the collection that could not be read
among them, and a file plugin that failed, by its name and in the
server's own words. Of the collection's files it writes nothing, and
nothing a file plugin said, fetched or answered. **It does not write a
request, an address, a password, a code, a device's name or credential,
or a word that somebody sent**, nor a guest's name or link, **nor a
title anybody watched, put on a list or chose a track for, nor a track's
name**: a file of places, of a history, of a list or of choices that
could not be read is named as the disk names it, in hex, and nothing it
said is. **Nor does Go's own HTTP server write past this**: what it
would say by itself of a caller is read first, a connection that ended
before it was encrypted is written nowhere, and a request the server
failed inside of is a line without who asked
([requests.md](../spec/requests.md), "What Go's own server would write").

## A copy

A copy of the folder is a copy of the server's owner: whoever holds
`records.json` holds the password's hash, and can try passwords
against it at their own speed. It is a copy of the server itself too:
whoever holds the server's key can be this server to its devices, and
whoever holds its secret can seal references and make marks as it does.
It is no copy of a device: of a device's secret only a hash is kept. It
holds no plugin's key. It holds the paths, below the collection's
folders, of the files the owner typed an id for, and the text of every
file plugin that is kept. **It holds the name of every profile, the
home's people's and those under each guest, and under `people/` what
each of them left, watched or forgot in the last 30 days, where they
stopped, every play of theirs that was not forgotten (what, when, and
the id of the device, whose name is in the records), what is on their
list and what they chose, with the names of the tracks they chose.**
Keep a copy as the folder is kept.

To move the server, stop it and copy `records.json` and the folder
`people` to the new folder. A server put back from an older copy learns
from its devices what it lost of where films stand, of their lists and
of what they chose ([places.md](../spec/places.md)); its people's
histories are those of the copy, since no device keeps one.
