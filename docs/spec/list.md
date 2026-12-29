# A list

The films and series somebody put aside to watch, which the apps call
"My List": what a line of it is, who tells it and who is told, what the
server writes of it, and when it goes.

A title put on the list on one device is on the list on another device of
the same home, or of the same guest. For that the server keeps, of each
profile ([profiles.md](profiles.md)), which titles are on its list.

## What is feared

- **A guest's device is told what is on the home's list**, or another
  guest's; or the owner's pages say what anybody put on theirs.
- **What a device says is kept as it came**: an episode, a title by a
  name, a moment of the future, a word of its own as a file's name.
- **What a device says late takes away what another did later**: a title
  taken off comes back, or one put on again goes.
- **A guest has the server write without end**: every line told is a
  write.
- **A title somebody took off stays named for good.**
- **A list grows without end.**
- **What is kept of somebody outlives them.**
- **A file that cannot be read is started over**, and what it held is
  lost.

## A line

A list is lines, one a title.

| | What | Its bounds |
|---|---|---|
| The title | A film or a series, whole, **by its id and never by a name** | IMDb's id, as a question about what there is to play names it ([asking.md](asking.md)); no season and no episode |
| What it says | `on`: the title is on the list. `off`: somebody took it off | One of the two |
| When | The moment it was so, **by the server's own clock** | A device says how long ago, in whole seconds, ten years at the most |

**Nothing else**: no name of a title, no picture, no device. A device
that is told a line asks the catalogue what the title is, and keeps the
name and the pictures itself.

- **A device says how long ago, never a moment**, as it does of a place
  ([places.md](places.md)): the server writes the moment by its own
  clock, so nothing a device says is of the future, and a device whose
  clock is wrong puts no line before another's.
- **The later moment stands.** A line told that is no later than what is
  kept of the same title changes nothing: what a device says late, or
  twice, takes nothing newer away. A title put on again after it was
  taken off is on, and a taking off older than the putting on takes
  nothing off.
- **The one put on last is first.** The order of a list is that of its
  lines' moments, the same on every device.
- **100 titles a list.** One more, and the title put on longest ago goes:
  by when it was put on, not by when it was said. A device keeps the same
  100 by the same rule, so the two agree without a word.
- **300 lines in all**, those of titles taken off among them; past that
  the oldest of those go, and never a title that is on.

## What a device may do

A device tells and is told the list of a profile of whose it is: one of
the home's for a device of the home's own, one under its guest for a
guest's.

```
POST /v1/profiles/<id>/list              what was put on and taken off, 1 to 20 lines at once
GET  /v1/profiles/<id>/list?since=<mark>    what changed since a mark
```

- **Whose a device is, is read from its record at every use**, and
  **a guest's device is held as everything of a guest's is**: `guest-over`
  after their last day, `not-paired` once the guest is gone, before
  anything is read or kept. A profile that is none of whose the device
  is, is `not-found`.
- **The title is in the request's body, never in an address.**
- **What is told is held before anything is kept.** One line that is
  none, a title that is none, an episode, or more than 20 at once, and
  the whole request is `refused` (400) and keeps nothing.
- **A mark is the server's own word**, as a mark of places is: handed to
  a device with its lines, and said back to be told what changed since.
  With no mark, or one the server does not know, the answer is every
  line there is and says `whole`; the device then says back what it has
  that is later.
- **Asking changes nothing.**
- **A guest's lines are counted with their tells of places**: 60 in a
  row for all of it together, one of which is given back every 10
  seconds. Past that the device is `busy` (429) with the seconds to wait
  in `Retry-After`, and nothing is written; it tells later. What is
  refused is no write and is not counted. The home's own devices are not
  counted, and asking is not.

## A title that was taken off

Somebody who takes a title off on one device means it gone from the
others. For that the server has to say so to each of them, and so keeps
a line that still names the title: **"off", and when**.

- **A device takes a title off only when it is told "off".** A title
  that is merely not in an answer says nothing.
- **The line is said for 30 days, and then it goes**: from the moment
  its time is over no device is told of it, and the server takes it out
  when it next looks, which is at a start and every hour. The title is
  then named nowhere in the list.
- **A device that did not ask in those 30 days keeps what it has**,
  until it is taken off there.

## What a device had before

A device that kept a list before the server kept one says it once, each
title as put on at the moment the device first read its list with a
moment for each, a second apart, in the order the list had. **Two
devices' lists under one profile become their union.** A title taken off
on one device before another said its own for the first time comes back
from that other: neither had a moment to say which was later.

## What the server writes

```
<the records' folder>/people/home/<profile>.list.json      one of the home's people
<the records' folder>/people/<guest>/<profile>.list.json   one under a guest
```

- **A file a profile, beside its places and written the same way**: whole
  at every tell that changes something, to a new file beside it, forced
  to the disk, then put in the old one's place. A list changes rarely.
- **A guest's id and a profile's are written in hex**, since no word of
  a device's is a file's name.
- **At most 64 KiB is read of a file, and nothing larger is written**:
  the most lines there may be, each as long as one may be, take less.
- **A file is read strictly**: of this version, with no member the
  server does not know, each line inside its bounds, no two of one
  title, no more on it than a list has.
- **A file that cannot be read is not written over.** A device that asks
  is told that it failed, and nothing is changed. At the next tell, or
  the server's next look, the file is moved aside as it is
  (`….list.json.unreadable`, the last one only), the log says so in one
  line that names the file as the disk does, and the list begins again
  with what its devices tell.
- **In the clear.** Whoever holds the folder can read what everybody put
  on their list. The page a guest's link opens says so.

## What the owner sees

The page "People" says, beside each profile, **how many titles are on
its list: a number, and never which.** No page of the owner's and no
line of the log has a title's id.

"Forget" takes a profile with its list ([profiles.md](profiles.md)).

## When it goes

- **A title is taken off** by a device of its people: it is said to be
  so for 30 days, and then is nowhere.
- **A profile takes its list along**, whoever takes it out, in the same
  hold as its places. One made again under the same id begins with none.
- **A guest who is taken back takes theirs**, and thirty days after a
  guest's last day ended it goes by itself, with their profiles.

## What stays open, and is said

- **Whoever holds a device of the home's reads and changes the lists of
  the home's people**, and a guest's device their own. A profile has no
  lock.
- **The owner sees how many titles are on a guest's list**, and whoever
  runs the server can read its files.
- **A copy of the folder is a copy of what everybody put on their list.**
- **"Clear" of what was watched does not clear a list**: a title is
  taken off one by one.
- **A server put back from an older copy** learns from its devices what
  was put on since, as it does of places; a title taken off since the
  copy was made, and whose device does not say so again, is on again.
