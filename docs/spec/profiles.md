# Profiles

Who watches from a server: what a profile is to it, who is shown which,
who may change one, and when it goes.

## What is feared

- **A guest's device is shown the people of the home, or of another
  guest**, or writes among them.
- **What a device says is kept as it came**: a name of any length, a
  word that is drawn as more than text on the owner's page, an id that is
  a path.
- **A guest has the server write without end**: every change to a
  profile is a write of the records.
- **What is kept of a guest outlives the guest.**
- **A guest is not told** that the server keeps something of them, and
  that its owner sees it.

## A profile

A profile is somebody who watches: **one of the home's people, or one
under a guest.** A device makes it, and the server keeps it for every
device of the same home, or of the same guest: a profile made on one
device is on the others.

The server keeps of a profile:

| | What | Its bounds |
|---|---|---|
| An id | What the profile is known by among those of the same home or guest. **A device made it**: the first profile of every device has the id `everyone`, so that it is one on all of them, and any other a random one. It is no secret | 1 to 36 letters, digits, dashes and underscores |
| A name | What its people call it | One line of at most 40 characters, with no space at either end and nothing in it that is not drawn. An app keeps a name to 20 as a person counts them: a letter with its marks, or a picture made of several parts, is more than one to the server |
| A colour | Which of an app's colours its picture has, by its number | 0 to 5 |
| A picture | Which of an app's pictures it has, by that picture's name, or none | A small letter, then at most 31 small letters, digits and dashes |
| When | The moment it was first kept | |

**Nothing else of who they are.** Where a profile's films and episodes
stand is kept beside it, a file a profile ([places.md](places.md)), and
the history of its plays, another ([history.md](history.md)); its list
([list.md](list.md)) and what it chose ([choices.md](choices.md)), two
more. The server does not know whose face a picture's name
is, and keeps no picture. A profile has no password and no lock: a
profile is somebody's place on a screen that several people use, and
any device of a home may choose any of the home's.

- **Six a home, and six under each guest.** One more is refused (`full`,
  409).
- **No two of one name** among those of the same home or guest,
  capitals not told apart: a device that says a profile under a name
  that is there is told so (`taken`, 409), asks which there are, and goes
  on with that one. Two of one name are one person: a home has no two
  people called the same, and what two devices each called "Ana" is Ana.
- **Under whose it is, and nobody else's.** The same id under the home
  and under a guest are two profiles: every guest's first profile is
  `everyone` too.

## What a device may do

A device is shown the profiles of whose it is and makes, changes and
removes among those: the home's for a device of the home's own, those
under its guest for a guest's ([guests.md](guests.md)).

```
GET    /v1/profiles             the profiles of whose the device is
PUT    /v1/profiles/<id>        this one, made or said anew
DELETE /v1/profiles/<id>        this one, taken out
```

- **Whose a device is, is read from its record at every use**, and never
  from what it says: no request names a guest. A guest's device that
  names an id of the home's makes, or takes out, one of its own.
- **Held as everything of a guest's is.** A device of a guest whose last
  day has ended is answered `guest-over`, and one whose guest is gone
  `not-paired`, before anything is read or changed.
- **What is said is held to the table above before it is kept**, and the
  id it carries is the one in its address. What is not a profile is
  `refused` (400), and nothing of it is kept.
- **Said twice it is kept once**, and taking out what is not there is no
  failure: a device that did not hear the answer says it again.
- **A profile that is taken out goes from every device** of that home or
  guest, when each next asks who there is, with what that device
  remembered for it, and with what the server kept of where its films
  stand. A device keeps a copy to draw at once; the server's
  answer is what is so.
- **A server that has nobody is told a device's own.** The first device
  to ask says its profiles, and so does one that meets a server for the
  first time: one whose id the server has is that profile, one whose
  name it has is that person, any other is made. A home is never without
  somebody, and what a device kept before the server kept profiles is
  not lost to it.
- **A guest's changes are counted**: 30 in a row, one of which is given
  back every 20 seconds. Past that the device is `busy` (429) with the
  seconds to wait in `Retry-After`, and nothing is written. What is
  refused as no profile is no write and is not counted. The home's own
  devices are not counted. What a guest changed lately is held in memory
  alone.

`GET /v1/device` says of a device that it is a guest's (`guest`), and
says nothing of it for a device of the home's own, so that an app can
say to a guest what the server keeps of them.

## What the owner sees

The owner's page "People" names who is kept: the home's profiles, then
those under each guest, each with the day it was first kept, how many
films and episodes it left or watched, how many plays its history has,
how many titles are on its list, and "Forget". **It names them as
their devices named them, says how many, and never which**; of what a
profile chose it says nothing.

- **A name is a device's own word.** The page draws it as text, and it
  decides nothing.
- **Forgetting narrows what the server keeps**, and wants a sign-in. It
  takes one profile out under whose it is, with where its films and
  episodes stand, with its history, with its list and with what it
  chose; the devices it was on lose it
  at their next look, with what each remembered for it. Once the last
  one is forgotten, the next device to ask says its own again.
- **To the signed-in owner alone, at home alone**, as every page of the
  owner's ([outside.md](outside.md)).

## What a guest is told

The page a guest's link opens says, before anything is typed there, that
the server keeps the names of the profiles made on their devices, and
for each what it watched, where it stopped, a list of what was played,
when and on which of their devices, what is on its list, and the sound
and the subtitles it chose; that its owner's pages show the names and
how many titles and plays, never which; and that the server's own files
hold them unencrypted. An app says it again on the device,
once it is paired. **The sentence grows with what is kept**: a guest who
was told less is told again.

## When it goes

- **A profile is taken out** by a device of its home or guest, or
  forgotten by the owner.
- **A guest who is taken back takes their profiles with them**, in the
  same step of the records that takes the guest and their devices; what
  is kept beside the records, of where their films stand, of their
  plays, of their lists and of what they chose, is reached by nobody
  from that step on, and taken out right after ([places.md](places.md),
  [history.md](history.md), [list.md](list.md),
  [choices.md](choices.md)).
- **Thirty days after a guest's last day ended, what is kept of them
  goes by itself.** Until then it stays: the owner may give the guest
  another day, and they find what they left. Their devices stay paired
  past it, and a guest given another day later begins with nothing kept.
  The server looks for what has stayed its time when it starts and every
  hour after; the owner's page does not list it from the moment its time
  is over, whether it was taken out yet or not.

## What stays open, and is said

- **Whoever holds a device of the home's may change and remove the
  home's profiles**, and a guest's device their own. A profile is a place
  on a shared screen, not an account.
- **The owner sees the names a guest's household gave its profiles, and
  how many titles each has a place kept of, how many plays its history
  has and how many titles are on its list.** The link's page says so.
- **A copy of the records holds every profile's name**, and a copy of
  the folder what each watched ([records](../server/records.md)).
