# Choices

What somebody chose once and means on every device of theirs: what a
choice is, who tells it and who is told, what the server writes of it,
and when it goes.

The subtitles chosen on one device are on, on another device of the same
home, or of the same guest, at its next play. For that the server keeps,
of each profile ([profiles.md](profiles.md)), what it chose.

## What is feared

- **A guest's device is told what the home chose**, or another guest; or
  the owner's pages say what anybody chose for which title.
- **What a device says is kept as it came**: a size there is none of, a
  language that is a path, a moment of the future.
- **Text a file's maker wrote is kept and handed on as if it were the
  server's**: a track's own name, at any length and with anything in it,
  on a page or in the log.
- **One choice undoes another**: a size chosen on one device takes away
  the language chosen on another; or what is said late undoes what was
  chosen later.
- **What somebody cleared comes back** from a device that had not heard.
- **A guest has the server write without end.**
- **What is kept of somebody outlives them.**

## What is kept

Four things follow a person, and nothing else does.

| | What | Its bounds |
|---|---|---|
| Which subtitles are on by themselves | Those of a language, or none: what a film or a series plays with where nothing was chosen for it | Two or three small letters, with no region; or "off" |
| How the subtitles are drawn | A size, and whether a dark box is behind the words | `small`, `medium` or `large`; yes or no |
| Whether intros are gone past by themselves | Yes or no | |
| The tracks chosen a title | For a film, or for a series and so each of its episodes: the sound, the subtitles, or both | The title by IMDb's id; a track by its words, below |

**Each of the first three has a moment of its own**, and the tracks one a
title: a size chosen on one device does not undo a language chosen on
another, though the device that chose the size still had the old
language.

What does not follow a person stays a device's: how the page of a list
was left, the sound's level, what a television is asked to match, and
everything a device keeps of no profile.

- **A device says how long ago, never a moment**, and **the later moment
  stands**, as of a place ([places.md](places.md)).
- **The tracks of 300 titles a profile**, the ones chosen for last; the
  oldest go.

## A track, in words

A track is said in words that find its like in another file of the same
series, and on another device: never a track's number, which is one
file's.

| | What | Its bounds |
|---|---|---|
| Its language | As a file's tag is brought to one spelling: `en`, `pt-br` | Two or three small letters, and at most three parts more of one to eight small letters and digits |
| Its own name | As the file says it: "Commentary", "Signs & Songs". It tells two tracks of one language apart | 1 to 64 characters, none of them a control character |
| Sound: its channels | How many | 1 to 64 |
| Subtitles: forced, and with the sounds | Said where it is so | |
| Subtitles: off | The subtitles were chosen away for this title | Then nothing else is said of them |

**A track's own name is somebody else's text.** Whoever made the file
wrote it. The server holds it to a length and to characters that are
drawn, keeps it as it came, and hands it to the devices of the same home
or guest, which match it against the names of their own files' tracks.
**The server draws it nowhere**: no page of the owner's has it, no line
of the log, and no failure's own text. A name that does not fit is
`refused`, and a device says such a track by its other words.

## What a device may do

A device tells and is told the choices of a profile of whose it is.

```
POST /v1/profiles/<id>/choices              what was chosen: any of the four, the tracks of 1 to 4 titles at once
GET  /v1/profiles/<id>/choices?since=<mark>    what changed since a mark
```

- **Whose a device is, is read from its record at every use**, and a
  guest's device is held as everything of a guest's is. A profile that is
  none of whose the device is, is `not-found`.
- **The title is in the request's body, never in an address.**
- **What is told is held before anything is kept.** One choice that is
  none, a title that is none, nothing said at all, or the tracks of more
  than 4 titles at once, and the whole request is `refused` (400) and
  keeps nothing. 4 is what fits the most that is read of what an app
  sends, each track with two names as long as one may be.
- **A mark is the server's own word**, as a mark of places is. With no
  mark, or one the server does not know, the answer is everything there
  is and says `whole`; the device then says back what it has that is
  later.
- **What is absent says nothing.** A choice a device is not told of
  stands as the device has it.
- **Asking changes nothing.**
- **A guest's choices are counted with their tells of places**: 60 in a
  row for all of it together, one given back every 10 seconds; past that
  `busy` (429) with `Retry-After`. The home's own devices are not
  counted, and asking is not.

## What was cleared

Somebody who clears what was watched in an app's settings clears the
tracks chosen for their titles with it, on every device. **One word says
so, and it names no title**: "cleared", and when.

- **Every track chosen up to that moment goes**, at the server at once
  and on each device when it next looks.
- **A track that is told as chosen up to that moment is not kept**,
  whoever says it and when: a device that had not heard brings nothing
  back.
- **A track chosen after it stands.** A device says that it cleared
  before it says what was chosen since.
- **The other three are not cleared by it**: they are changed, never
  forgotten.

So a title for which tracks were chosen is named among the choices for as
long as they stand, and nowhere after.

## What a device had before

A device that kept choices before the server kept any says them once:
the tracks with the moments it kept for them, and of the other three what
somebody chose away from what an app begins with, as chosen at that
moment. Where two devices chose differently, the one that said so later
stands.

## What the server writes

```
<the records' folder>/people/home/<profile>.choices.json      one of the home's people
<the records' folder>/people/<guest>/<profile>.choices.json   one under a guest
```

- **A file a profile, beside its places and written the same way.**
  Choices change rarely.
- **At most 512 KiB is read of a file, and nothing larger is written**:
  what the tracks of 300 titles take, each with two names as long as one
  may be.
- **A file is read strictly**, a track's own name held as it was when it
  was told: of this version, with no member the server does not know,
  each choice inside its bounds, no two of one title, none chosen before
  its people cleared theirs.
- **A file that cannot be read is not written over**: set aside as it is
  (`….choices.json.unreadable`), by a tell or the server's own look and
  never by a question, and the profile begins again with what its devices
  tell. What the file said is in no failure's text.
- **In the clear.** Whoever holds the folder can read what everybody
  chose, for which titles.

## What the owner sees

**Nothing of what was chosen**: no page of the owner's says a language, a
size or a track, and none says for how many titles tracks were chosen.
"People" says that choices are kept. "Forget" takes a profile with what
it chose ([profiles.md](profiles.md)).

## When it goes

- **The tracks are cleared** by a device of their people.
- **A profile takes its choices along**, whoever takes it out, in the
  same hold as its places.
- **A guest who is taken back takes theirs**, and thirty days after a
  guest's last day ended they go by themselves, with their profiles.

## What stays open, and is said

- **Whoever holds a device of the home's reads and changes what the
  home's people chose**, and a guest's device their own.
- **A track's own name is kept in the clear**, with the title it was
  chosen for. Whoever runs the server can read it in the file.
- **A device that is told a track's name has it from the server, and the
  server from another device**: it is matched against the names of the
  device's own files' tracks, and what it matches none of does nothing.
- **A track chosen in the very second its people cleared theirs is
  cleared**, where both are said at once: the clearing is said first.
- **The three single choices are never taken out, only changed**: a
  profile that chose a size has one kept until it goes.
