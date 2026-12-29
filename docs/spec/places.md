# Places

Where a person's films and episodes stand: what a place is, who tells
it and who is told, what the server writes of it, and when it goes.

A film left on one device goes on at its minute on another device of the
same home, or of the same guest. For that the server keeps, of each
profile ([profiles.md](profiles.md)), where each film or episode stands.

## What is feared

- **A guest's device is told what the home watched**, or another guest;
  or the owner's pages say what anybody watched.
- **What a device says is kept as it came**: a second outside the film,
  a moment of the future, a title by a name, a word of its own as a
  file's name.
- **What a device says late takes away what another said later.**
- **A guest has the server write without end**: every place told is a
  write.
- **What somebody chose to forget stays named for good.**
- **What is kept of somebody outlives them.**
- **A file that cannot be read is started over**, and what it held is
  lost; or a server put back from an older copy takes newer places away
  from every device.

## A place

A place is how one film, or one episode, stands for one profile.

| | What | Its bounds |
|---|---|---|
| The title | The film, or the series with a season and an episode, **by its id and never by a name** | IMDb's id, as a question about what there is to play names it ([asking.md](asking.md)) |
| How it stands | `left`: it stands at a second of its length, to go on from. `watched`: it was played to its credits. `forgotten`: its people took it out | One of the three |
| Where | The second it stands at, and how long it is | Left: a second above none and inside its length. Watched: no second, and a length if the device knows. Forgotten: neither. The longest a film or an episode is taken to be is 48 hours |
| When | The moment it was so, **by the server's own clock** | A device says how long ago, in whole seconds, ten years at the most |

**Nothing else**: no name of a title, no release it played from, no
device it played on, no address. A place is one line a film, and says
nothing of when it was played before: the plays themselves, each with
its device, are the profile's history ([history.md](history.md)). What a
profile has to go on with, and what it has finished, are read from its
places when they are asked for, and are kept nowhere ([next.md](next.md)).

- **A device says whether a play matters and whether it is finished**,
  and the server judges neither: the device knows the file, where its
  credits begin among it. The server holds what is said to the table
  above, and no more.
- **A device says how long ago, never a moment.** The server writes the
  moment by its own clock, and tells a device how long ago by that same
  clock. So nothing a device says is of the future, and a device whose
  clock is wrong puts no place before another's.
- **The later moment stands.** A place told that is no later than what
  is kept of the same film or episode changes nothing: what a device
  says late, or twice, takes nothing newer away. A play after a
  forgetting stands again, and a forgetting older than a play forgets
  nothing.
- **The newest 500 a profile**, the forgotten among them; the oldest
  go, by when they were so and not by when they were said.

## What a device may do

A device tells and is told the places of a profile of whose it is: one
of the home's for a device of the home's own, one under its guest for a
guest's.

```
POST /v1/profiles/<id>/places             where films and episodes stand, 1 to 20 at once
GET  /v1/profiles/<id>/places?since=<mark>   what changed since a mark
```

- **Whose a device is, is read from its record at every use**, as for a
  profile: a guest's device that names the home's profile is told `not-found`,
  and the first profile of a guest's, which has the same id as the
  home's, is another.
- **Held as everything of a guest's is.** A device of a guest whose last
  day has ended is answered `guest-over`, and one whose guest is gone
  `not-paired`, before anything is read or kept.
- **The title is in the request's body, never in an address**: an
  address names a profile and a mark, and neither says what somebody
  watched.
- **Of a place its own play left, a device says `here`**: it plays the
  film itself. That word makes a line of the profile's history
  ([history.md](history.md)), and changes nothing of the place. It is
  said where it is so and not at all otherwise, never of a place that
  is forgotten, and never by a server.
- **What is told is held before anything is kept.** One place that is
  none, a title that is none, or more than 20 at once, and the whole
  request is `refused` (400) and keeps nothing. 20 is what fits the most
  that is read of what an app sends.
- **A mark is the server's own word.** It is handed to a device with
  its places, and said back to be told what changed since: a look where
  nothing changed is answered with no place. With no mark, or one the
  server does not know, the answer is every place there is and says
  `whole`.
- **Asking changes nothing.**
- **A guest's tells are counted**: 60 in a row, one of which is given
  back every 10 seconds. Past that the device is `busy` (429) with the
  seconds to wait in `Retry-After`, and nothing is written; it tells
  later, the newest of each film or episode, so nothing is lost. What is
  refused is no write and is not counted. The home's own devices are not
  counted, and asking is not.

## A place that is forgotten

Somebody who takes a film out on one device means it gone from the
others. For that the server has to say so to each of them, and so keeps
a line that still names the title: **"forgotten", and when**.

- **A device takes a place out only when it is told "forgotten".** A
  place that is merely not in an answer says nothing.
- **The line is said for 30 days, and then it goes**: from the moment
  its time is over no device is told of it, and the server takes it out
  when it next looks, which is at a start and every hour. A title that
  was forgotten is then named nowhere among the places. **The lines of
  its plays are another thing**, and stay in the profile's history until
  they are forgotten there ([history.md](history.md)).
- **A device that did not ask in those 30 days keeps what it has**,
  until it is taken out there.

## What the server writes

What a person watched is kept beside the records and not in them: it
changes as a play goes, and the records are written whole at every
change ([records](../server/records.md)).

```
<the records' folder>/people/home/<profile>.places.json      one of the home's people
<the records' folder>/people/<guest>/<profile>.places.json   one under a guest
```

- **A file a profile, written whole at every tell that changes
  something**, the records' way: to a new file beside it, forced to the
  disk, then put in the old one's place.
- **A guest's id and a profile's are written in hex.** A profile's id is
  a device's own word, and no word of a device's is a file's name: it
  leads nowhere, and two that differ in their capitals are two files.
- **At most 256 KiB is read of a file, and nothing larger is written.**
- **A file is read strictly**, as the records are: of this version, with
  no member the server does not know, each place inside its bounds, no
  two of one film or episode.
- **A file that cannot be read is not written over.** A device that
  asks is told that it failed, and nothing is changed. At the next tell,
  or the server's next look, the file is moved aside as it is
  (`….places.json.unreadable`, the last one only), the log says so in
  one line that names the file as the disk does, and the profile begins
  again with what its devices tell.
- **In the clear.** Whoever holds the folder can read what everybody
  watched and where they stopped. The page a guest's link opens says so.

## A server that lost something

A server whose folder was put back from an older copy knows less than
its devices. **Absence means nothing**, so no device loses a place by
it; and the mark tells the two apart: a mark of a change the server has
not come to, or of a file that is another one, is one it does not know.
The device is then told everything, and says back what it has that is
later. The same holds for a profile whose file was set aside.

A place that was forgotten after the copy was made is in the copy as it
was, and comes back with it.

## What the owner sees

The page "People" says, beside each profile, **how many films and
episodes it left or watched: a number, and never which.** No page of the
owner's and no line of the log has a title's id.

"Forget" takes a profile with its places ([profiles.md](profiles.md)).

## What a guest is told

The page a guest's link opens says, before anything is typed there: that
the server keeps the names of the profiles made on their devices, and
for each what it watched, where it stopped, a list of what was played,
when and on which of their devices, what is on its list, and the sound
and the subtitles it chose; that its owner's pages show the names and
how many titles and plays, never which; and that the server's own files
hold them unencrypted. An app says it again on the device, and once more
to a guest who was told less by an earlier version.

## When it goes

- **A place is forgotten** by a device of its people: it is said to be
  so for 30 days, and then is nowhere.
- **A profile takes its places along**, with its history, whoever takes it out: a device
  of its home or guest, or the owner. One made again under the same id
  begins with none.
- **A guest who is taken back takes theirs.** The guest, their devices
  and their profiles go in one step of the records, and from it on
  nobody reaches what was kept of them: a device of theirs is nobody's,
  and a guest's id is never made twice. Their folder is taken out right
  after; where the server stopped between the two, its next start takes
  it out.
- **Thirty days after a guest's last day ended**, with their profiles.

## What stays open, and is said

- **Whoever holds a device of the home's reads and changes where the
  home's people stand**, and a guest's device their own. A profile has
  no lock.
- **The owner sees how many titles a guest's profile has**, and whoever
  runs the server can read its files.
- **A copy of the folder is a copy of what everybody watched.**
- **A device that says "now" for an old play is believed.** Its place
  then stands over a later one of the same film, among the devices of
  its own people.
- **The owner's "Forget" of a home's only profile does not reach what
  the devices keep**: the next device to ask says its own again
  ([profiles.md](profiles.md)), and its places with it.
