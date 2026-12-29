# The history

A profile's plays, a line a play: what a line is, who makes it and who
reads it, what the server writes of it, and when it goes.

Somebody who asks what they watched last week, and on which screen, is
answered on any device of theirs. For that the server keeps, of each
profile ([profiles.md](profiles.md)), a list of its plays: beside where
each film stands ([places.md](places.md)), which is one line a film and
says nothing of when it was played before.

## What is feared

- **A guest's device reads what the home played**, or another guest;
  or the owner's pages say what anybody played, when, or on what.
- **A line names a device that did not play it**: a film a device only
  knew of, from before or from elsewhere.
- **A device that is gone stays named** for as long as its lines last.
- **A play that goes on fills the history**, a line for every word of
  it; or has the server write a file twice a minute.
- **What somebody chose to forget is still told.**
- **A history outlives its profile, or its guest.**
- **A file that cannot be read is started over**, and what it held is
  lost.

## A line

A line is one play of one film, or of one episode, by one profile.

| | What | Its bounds |
|---|---|---|
| The title | The film, or the series with a season and an episode, **by its id and never by a name** | IMDb's id, as a place names it |
| How far it went | `left`: the play was left at a second of the length. `watched`: it went to its credits | One of the two, inside the bounds of a place. **A line that says watched goes on saying so**: a play that is wound back from its credits is still the play that reached them |
| When | The moment the play was first heard of, and the moment it was last, **by the server's own clock** | A device is told how long ago it began, in whole seconds, and never a moment |
| On what | The device it played on, **by its id** | The device that said it was playing |
| The line itself | An id of the server's own | 16 small hex digits; said back to have the line forgotten |

**Nothing else**: no name of a title, no release it played from, no
address, no network.

## Who makes a line

**The server makes it, of what the device that plays says.** A device
tells where a film stands as it plays ([places.md](places.md)); of a
place its own play left it says one word more, `here`. That word, and
the credential the request came with, is a line.

- **Only a place that says `here` is a word of a play.** What a device
  knew before the server kept a history, what it was told by the server,
  and what it read from elsewhere are places, and make no line: nothing
  says which device played them, or how often. **So a history begins
  when it is first kept**, and names a device only for a play that
  device said was its own.
- **A play is a line though its place is not the later one.** Two devices
  that play one film at once each have their line; where the film stands
  is the later one's.
- **One play, one line.** The same film or episode on the same device
  goes on in its line while it is heard of within 4 hours of its last
  word: a film paused over a meal is one play. After that it is another
  line. A word that comes late, or twice a moment apart, is of the play
  it is near, and takes nothing later away.
- **Nobody plays what was forgotten**: a place that is `forgotten` and
  says `here` is `refused` (400), with the whole of its request.
- **The newest 2,000 a profile**; the oldest goes.

## What a device may do

A device reads and changes the history of a profile of whose it is: one
of the home's for a device of the home's own, one under its guest for a
guest's.

```
GET    /v1/profiles/<id>/history?before=<mark>   a page of lines, the newest first
DELETE /v1/profiles/<id>/history/<line>          one line forgotten
DELETE /v1/profiles/<id>/history                 all of them
```

- **Whose a device is, is read from its record at every use**, and held
  as everything of a guest's is, as for a place.
- **50 lines a page**, the one that began last first, and a mark for the
  ones before them where there are more. **A mark says where a page
  ended, and not which line was there**: a line that is forgotten in
  between moves nothing, and no page is told twice.
- **A device keeps no copy.** It asks when its page of the history is
  opened. So a line that is forgotten is gone at once, for every device,
  and nothing has to be remembered as forgotten.
- **Of the device a line says its name and what it runs, as they are
  today**, looked up when the line is told: a device that was given
  another name has one name in every line. **Of a device that is no
  longer paired a line says nothing**: nothing is kept of a device that
  is gone. A device's id is in no answer, and a line never says the name
  of a device of anybody else's.
- **A line says whether it played on the device that asks.**
- **The title is in no address**: an address names a profile, a mark and
  a line's id, and none says what somebody watched.
- **Asking changes nothing.**
- **A guest's forgetting is counted with their tells** (60 in a row, one
  given back every 10 seconds, then `busy`): each is a write. What is
  refused is not counted, the home's own devices are not, and asking is
  not.

## Forgetting

- **A line that is forgotten is that play alone.** Where the film stands
  is another thing and stays, and so do its other lines.
- **A place that is forgotten leaves the film's lines.** A film taken
  off "Continue watching" is still named in the history until its lines
  are forgotten there.
- **All of them** takes every line of the profile, and what was set
  aside of its history with them. A play that goes on after it begins a
  line anew.

An app's "Clear history" asks for both: every place forgotten, and every
line.

## What the server writes

```
<the records' folder>/people/home/<profile>.history.json      one of the home's people
<the records' folder>/people/<guest>/<profile>.history.json   one under a guest
```

Beside the profile's places, and the same way: a file a profile,
written whole to a new file, forced to the disk, then put in the old
one's place; a guest's id and a profile's in hex; read strictly (of
this version, no member the server does not know, each line inside its
bounds, no two of one id, the one that began last first).

- **At most 1 MiB is read of a file, and nothing larger is written**:
  2,000 lines fit it, each as long as one may be.
- **A play that goes on is not written for each word.** A device says
  where a play is twice a minute. The file is written when a line
  begins and when a play comes to its credits; what a play moves after
  that is held in memory, and written once the play has said nothing for
  a minute, or after ten minutes of going on, and when the server ends.
  **A server that stops without a word loses, of a play that was going
  on, at most ten minutes of how far it went**; the line itself was
  written when it began.
- **A device that asks is told the history as it is now**, written or
  not.
- **A file that cannot be read is not written over.** A device that asks
  is told that it failed, and nothing is changed. At the next play, the
  next forgetting or the server's next look, the file is moved aside as
  it is (`….history.json.unreadable`, the last one only), the log says
  so in one line that names the file as the disk does, and the history
  begins again.
- **In the clear.** Whoever holds the folder can read what everybody
  played, when, and on which device's id. The page a guest's link opens
  says so.

## What the owner sees

The page "People" says, beside each profile, **how many plays its
history has: a number, and never which, when or on what.** No page of
the owner's and no line of the log has a title's id or a line's.

"Forget" takes a profile with its history ([profiles.md](profiles.md)).

## What a guest is told

The page a guest's link opens says, before anything is typed there:
that the server keeps the names of the profiles made on their devices,
and for each what it watched, where it stopped, a list of what was
played, when and on which of their devices, what is on its list, and the
sound and the subtitles it chose; that its owner's pages show the names
and how many titles and plays, never which; and that the server's own
files hold them unencrypted. An app says it again on the
device, and once more to a guest who was told less by an earlier
version.

## When it goes

- **A line is forgotten** by a device of its people: at once.
- **A profile takes its history along**, whoever takes it out, what a
  play was moving with what is written. One made again under the same
  id begins with none.
- **A guest who is taken back takes theirs**, in the step that takes
  their places ([places.md](places.md)); and thirty days after a guest's
  last day ended it goes with their profiles.
- **A device that is taken back takes nothing along**: its plays stay
  its people's, and say no device.
- **Past 2,000 lines**, the oldest.

Nothing else ends a line: a play stays until it is forgotten.

## What stays open, and is said

- **Whoever holds a device of the home's reads and forgets the plays of
  the home's people**, and a guest's device their own. A profile has no
  lock.
- **The owner sees how many plays a guest's profile has**, and whoever
  runs the server can read its files: what was played, when, and the id
  of the device, which the records name.
- **A copy of the folder is a copy of what everybody played.**
- **A device that says `here` is believed.** A device may say it of what
  it did not play, among the devices of its own people.
- **A server put back from an older copy has the history of that copy.**
  Where films stand is learnt again from the devices
  ([places.md](places.md)); the plays since the copy are not, since no
  device keeps them.
- **A device that could not reach the server while a play went on says
  the play when it next can**, as one word: the line then begins and
  ends at that moment.
