# What a press does

What a profile has to go on with, what a title's Play means for it, what
follows an episode, and what it has finished: who says each, from what,
and what the server does not say.

Somebody who left a film on one device finds it first on another, and a
series goes on with the same episode whichever screen its Play is
pressed on. For that the rules are the server's, written once: an app
asks, draws the answer and words it, and works none of it out.

## What is feared

- **Two devices of one person show another row**, each by rules of its
  own, or by a copy that is behind.
- **A guest's device is told what the home has to go on with**, or
  another guest's; or the owner's pages, the log or an address say what
  anybody watches.
- **A film that was finished is offered to go on with; a series is
  offered an episode that was not shown yet**; a title is both to go on
  with and watched.
- **A server with no catalogue guesses an order of episodes** of a
  series it holds no file of; or tells a guest who is not let see the
  collection which episodes a home has.
- **A catalogue that fails takes away the films somebody left.**
- **Asking writes something**, or has the catalogue's source asked for
  what the server has; a guest's device spends the owner's key without
  end.
- **The server judges a play**, or picks which version of a thing plays.

## What is read, and nothing kept

Two things the server has already:

- **Where the profile's films and episodes stand**
  ([places.md](places.md)): of each film and of each series **its last
  play alone says where its viewer is** (`Standings.Latest`). A place
  that was forgotten is no play.
- **What the catalogue says of a series' episodes**
  ([catalogue.md](catalogue.md)): their order, and the day each was
  first shown. An episode with no day is taken as shown. A day is one
  where the server is.

**Nothing is kept for it and nothing is written**: an answer is worked
out when it is asked for, by `domain/next.go`, which is pure, the moment
handed in. Asking changes nothing.

**Two things stay the device's.** Whether a play is far enough in to
matter, or near enough its end to count as watched, is said by the
device that played it, which knows the file: the server reads "left" and
"watched" as they were told. And which version of a thing plays when
nobody chose is the device's to pick.

## What a device may ask

Of a profile of whose it is: one of the home's for a device of the
home's own, one under its guest for a guest's.

```
GET  /v1/profiles/<id>/continuing?language=…   what there is to go on with
POST /v1/profiles/<id>/next                    what a title's Play means, or what follows an episode
GET  /v1/profiles/<id>/watched?language=…      what was finished
```

- **Whose a device is, is read from its record at every use**, and held
  as everything of a guest's is, as for a place: a guest's device that
  names the home's profile is told `not-found`, and the first profile of
  a guest's, which has the same id as the home's, is another.
- **A title somebody watches is in a body or in an answer, never in an
  address**: an address names a profile, and is what a proxy in front of
  a server writes down.
- **The answer is numbers and one word of why**, with a name and which
  pictures there are where a line is drawn by them. The sentences
  ("S2 · E3 · 19 min left", "Next: S2 · E4") are an app's, in its
  language.

## What there is to go on with

Twelve lines at the most (`ContinuingMost`), of the thirty films and
series played last (`ContinuingLooked`): each may cost an ask of the
catalogue, and that bounds it.

| The title's last play | Its line |
|---|---|
| A film or an episode that was left | `left`: it goes on at its second |
| An episode played to its credits, and the one after it was shown by today | `next`: the one after it |
| The same, and the one after was first shown after the day the last was finished | `new`: the one after it, **and it leads the lines** |
| An episode played to its credits, with none after it, or none shown yet | None: the series is finished so far |
| A film played to its credits | None: it is finished |
| A special played to its credits | None: the specials lead nowhere |

- **The order is the server's**: the new ones first, the one shown last
  first; then by the play that was last.
- **The episode after** is the next of its season, else the first of
  the season after, in the catalogue's numbering; nothing leads into
  the specials.
- **A line has a name, a year and which pictures there are**, in the
  language asked for, so that a row is drawn from one answer.
- **Of a title the catalogue says nothing of, or could not be asked of
  in time, a line that was left is still told**, without a name and
  with no picture: a film somebody left is not taken away by a source
  that fails. A line that would follow an episode is not told then: it
  cannot be known.
- **An app asks whenever the page that shows it is shown, and after a
  play was left and told.** Until the answer comes it shows the lines
  as the server last said them, and works out none itself.

## What plays next

Asked with a title in the body. The answer says why, and for a series
which episode; it has no member at all where nothing plays.

| Asked of | The profile's last play of it | The answer |
|---|---|---|
| A film | It was left | `left`, with its second |
| | It was played to its credits | `again` |
| | None | `first` |
| A series | An episode that was left | `left`: that episode, with its second |
| | An episode played to its credits, and one after it was shown | `next`: the one after it |
| | An episode played to its credits, and none after it was shown | `again`: the first episode |
| | None, or an episode the catalogue does not list | `first`: the first episode |
| A series, with `after` an episode | Not looked at | `next`: the one after that episode, once its day has come; else nothing |

- **The first episode** is the first of the first season that is no
  season of specials; of a series that has specials alone, the first of
  those. A series the catalogue lists no episode of has nothing to play.
- **What follows an episode is the catalogue's order**, whoever asks:
  a player asks as an episode's credits come.
- **A series the catalogue knows nothing of is `not-found`**, and one it
  cannot be asked of now `unavailable`: the server names no episode it
  did not read.

## What was watched

The films played to their credits, and the series whose last play was
an episode played to its credits, which the catalogue lists, and after
which it lists nothing that was shown by today. The one finished last
first; the hundred finished last at the most (`WatchedMost`).

- **A title is here or among what there is to go on with, never both**:
  a film begun again is to go on with, and so is a series with an
  episode left in the middle or with one shown since.
- **A special is nobody's last episode.**
- **A series the catalogue says nothing of is left out**: whether it is
  finished cannot be known. A film is told, without a name where the
  catalogue has none.

## A server with no catalogue

A server whose owner gave it no key, or whose catalogue is switched off,
asks nobody. **In the catalogue's place it reads what its own folders
hold** ([catalogue.md](catalogue.md), "Until there is a key"): of a
series there are files of, the episodes there are files of, in their
order. The rules are the same ones, read over that:

- **What follows an episode is the next there is a file of**: after the
  third comes the fifth where there is no fourth, and after the last
  file's nothing. No file says a day, so every episode is taken as shown
  and none is `new`.
- **A series is watched once the last episode there is a file of was
  played to its credits**, and is to go on with again when a file is
  added after it.
- **What the places alone say is said whatever the catalogue is**: a film
  or an episode that was left goes on, a finished film is watched, and a
  film's Play is what its place says. A line of a title no file is of
  has no name.
- **Of a series the folders hold nothing of, no order is guessed**: no
  line follows an episode of it, it is not among what was finished, and
  its Play, and what follows an episode of it, are answered
  `no-catalogue` (404). A series that only a plugin has is such a one: a
  plugin lists no episodes.
- **A guest who is not let see the collection is answered as if there
  were no file**: what follows an episode would say which files a home
  has.

## A guest's asks

**Counted where one reaches the catalogue's source, and not otherwise**:
from the same count as a guest's other asks of the catalogue
([catalogue.md](catalogue.md)). An answer read from what the server
keeps costs no write and no fetch, and is not counted, as asking for
places is not. Past the count a guest's device is `busy` (429, with
`Retry-After`), and the source is not asked for it.

## What the owner sees

Nothing new. The page "People" says how many films and episodes a
profile left or watched ([places.md](places.md)): a number, and never
which. No page of the owner's and no line of the log has a title's id.

## What stays open, and is said

- **The catalogue's source is asked about the titles a profile played
  last**, by their ids, where the server's copy of their words is not
  there or has stood a day ([tmdb.md](../server/tmdb.md)). It was asked
  about them when they were looked at; it is told nothing of a play.
- **A new episode is offered when its day has come**, whether the server
  has anything to play of it yet or not.
- **A device that says "watched" early is believed**, as every place is:
  the next episode is then offered on every device of its people.
- **Whoever holds a device of the home's reads what the home's people
  have to go on with**, and a guest's device their own. A profile has no
  lock.
- **A series whose catalogue numbers its episodes otherwise than the
  file that was played** has a place the catalogue does not list: its
  Play is then the first episode.
- **On a server with no catalogue, a file that is taken away changes
  what follows**: the episode after it is then the next file's, and a
  series whose last-played episode has no file any more has its first
  episode as its Play.
