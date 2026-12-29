# A guest

How somebody the owner lets in plays from the server, what they see of
it, and how it ends.

## What is feared

- **A guest reaches what they were not given**: another plugin's
  versions, the collection, the owner's pages.
- **A guest spends what is the household's**: every list of theirs has a
  plugin search, and perhaps fetch, somewhere on the household's account.
- **A guest holds plays, or a plugin's attention, without end**, and the
  household's own devices go without.
- **An invitation in other hands**: read on its way, guessed, used twice,
  or used after it was taken back.
- **A guest who is not let in any longer plays on.**
- **What the server keeps of a guest outlives them, or is kept without
  their being told.**

## A guest

A guest is a person, not a device: **a name the owner gives them, what
they see, a last day, and the devices that were paired for them.** Each
of those is a device like any other ([devices.md](devices.md)), with a
credential of its own, and the guest's id in its record. At most 32
guests; their devices count among the server's 64.

**A guest's household has profiles of its own, under the guest**: the
people who watch on the guest's devices, as those devices name them, at
most six ([profiles.md](profiles.md)). A guest's devices are shown those
and never the home's, and the home's devices never a guest's. The
owner's page names them. **Where their films and episodes stand is kept
as the home's is** ([places.md](places.md)), **and so are the history of
their plays** ([history.md](history.md)), **their lists**
([list.md](list.md)) **and what they chose** ([choices.md](choices.md)):
told to their own devices alone, and to the owner as a number, or not at
all. **Of the catalogue a guest's device may ask what a device of the
home's may** ([catalogue.md](catalogue.md)): what any title is, and its
pictures, for as long as the guest is let in; and how often a guest's
asking makes the server ask its source is counted, since the source is
asked with the owner's key.

```
 the owner, at the page          the server                     the guest
 ──────────────────────          ──────────                     ─────────
 a name, what they see,
 a last day
   (the password just given) ──▶ keeps the guest
 "Make a link" ────────────────▶ keeps a hash of its secret
   ◀── the link, shown once
 sends it, by any way there is ───────────────────────────────▶ opens it: which server
                                                                this is, and where
                                                                their device is given that
                                                                address, and shows a code
                                 the code stands: one minute ◀─ types it on the page
                                 the device proves it holds it
                                 in one step: the device kept,
                                 the link used up
                                                                the device lists and plays
 "Take back" ──────────────────▶ the guest, their link, their
                                 devices and their plays end
```

**What they see is chosen by name**: the collection, and each plugin that
is on. What is not named is not seen. A plugin that is turned on later is
no guest's until the owner says so, and neither is one that was taken out
and turned on again. **A file plugin that is kept is seen by its name as
well** ([file-plugins.md](file-plugins.md)), and no name is ever a file's
and a service plugin's at once: a guest let see the one is never shown the
other in its place.

**It is looked up at every use**, in the record as it is at that moment:
which plugins are asked for their list, which rows they are shown, and
whether a version's reference still plays. A reference to what was since
taken from them is `ended`. Nothing on the screen says what they do not
see.

## Letting somebody in

Letting a guest in, changing what they see or until when, and making a
link all widen the server: each is done only in a sign-in in which the
password was given within the last ten minutes ([owner.md](owner.md)).
Taking back narrows it, and wants a sign-in.

### By a link

**The link pairs one device of one guest's, and is nothing else.** It is
no credential: what opens the server is the pairing, made as any other
([pairing.md](pairing.md)), with the code typed by the guest in the
owner's place.

- **A secret of 256 random bits**, in the link's address. The server keeps
  its SHA-256 and shows the link once. It is the one secret of the
  server's that is written in an address, because a link is one; it is
  over once it was used.
- **Over HTTPS alone**, and so under a name the operator gave with
  `https://` in `ECRAN_ORIGINS`. Over plain HTTP whoever listens on the
  network reads it and may use it first: there the page is refused, and
  without such a name no link is made.
- **It stands for seven days**, and no longer than its guest. Another link
  for the same guest takes its place; the owner may take it back.
- **It is used up by the device that is paired**, in the same step that
  keeps the device: looked at first and marked used after, one link would
  pair two that come at once. Opening it uses nothing up (a messenger
  opens a link to show what it leads to), and neither does a code that was
  mistyped.
- **Ten codes** may be typed on its page; then it is over.
- **A link that is over is said to be, and not why**: used, taken back,
  left too long or made up are one answer, and not found (`404`).

Its page names the server (by the name its owner or `ECRAN_NAME` gave it) and the address, so that whoever
opens it sees where it leads before anything is typed. **It says what
the server keeps of a guest, and what its owner sees of it**: the names
of the profiles made on their devices, and for each what it watched,
where it stopped, a list of what was played, when and on which of their
devices, what is on its list, and the sound and the subtitles it chose;
the owner's pages the names and how many titles and plays, never
which; the server's own files all of it, unencrypted. It does not name
the guest, and leads to no other page: it is the one page of the server's
that is answered outside the home ([outside.md](outside.md)).

**The code typed there is first of all for a device beside whoever typed
it**: of its four answers, two at the most go to askers on other networks
([pairing.md](pairing.md)).

### By the owner

At home the owner types the code themself, on the page that pairs a
device, and chooses there whose device it is. There is no default: not
said, the code is refused, since a guest's device taken for the owner's
would see everything, without an end. No link is needed, and
nothing crosses the network that could be used by another.

### One code at a time

A device that asks to be paired does not say which code it shows, so one
typed code stands at a time. **The owner's takes the place of any other. A
guest's takes nobody's**: while another stands they are asked to try again
in a minute.

## What a guest's question costs

| | At most |
|---|---|
| Versions playing at once | 2, over all of a guest's devices |
| Lists of versions | 30 in a row; one is given back every 20 seconds |
| Questions waiting at once | 4, over all of a guest's devices |

Past the first, a play is `busy` as any device's is ([play.md](play.md)).
Past the others the question is `busy` (`429`), with the seconds to wait in
`Retry-After`, and no plugin is asked. The last is there because a plugin
takes sixteen questions at once from everybody together. What a guest
asked lately is held in memory alone.

**A guest's list starts no download**: the plugin is told that it may not
start one to answer ([plugins.md](plugins.md)). **What a guest plays may be
fetched**: they asked for that one version, and without it they could play
only what is there already.

A plugin is not told that a device is a guest's, nor their name.

## How it ends

- **On the last day**, at four the next morning by the clock of the
  machine the server runs on, so that a film begun that evening is not cut
  at midnight. Then every question of their devices, and a play, is
  answered `guest-over` (`403`), and a film that plays is cut. **The
  devices stay paired**: the owner may give them another day, and they play
  again with nothing typed. The last day is at most a year ahead.
- **When the owner takes them back.** The guest, their link, every
  device of theirs and every profile under them go in one step, and their
  plays are cut at once. A device is then nobody's (`not-paired`). What
  is kept beside the records, of where their films stand, of what they
  played, of their lists and of what they chose, is reached by nobody
  from that step on, and is taken out right after
  ([places.md](places.md), [history.md](history.md), [list.md](list.md),
  [choices.md](choices.md)).
- **What is kept of a guest goes by itself 30 days after their last day
  ended** ([profiles.md](profiles.md)): their profiles, where their
  films and episodes stand, and the history of their plays. Until then a
  guest who is given another day finds what they left. Their devices
  stay paired past it.
- **In part**: a plugin or the collection taken from them cuts what they
  play of it at once, and a last day that is moved nearer cuts what they
  play, which goes on by itself if it still may.

A device whose record names a guest there is none of is refused, never
taken for the owner's; a records file that holds one is not read.

## What stays open, and is said

- **Whoever has the link may use it.** It is sent by whatever way the
  owner chooses, and the server cannot see who opens it. The owner's pages
  name each device that was paired by one.
- **A link's address is in the log of a proxy that writes one**, and opens
  its page until it is used.
- **A guest may show others what they play**, or leave the device with
  them. The owner takes back what they gave.
- **A plugin does as it is told, or does not**: that it starts no download
  is its own to keep.
