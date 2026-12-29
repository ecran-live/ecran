# What the server asks the project's site

One thing: whether a newer version of the server is out. It is one of
the two things a server asks anybody on the internet by itself; the
other, once its owner gave it a key, is what a film or a series is
([tmdb.md](tmdb.md)). This page is
what is sent, to whom, and what they see of a home. Why it is built so
is in [releases.md](../spec/releases.md).

(What a file plugin fetches is asked on that file's word, from the
hosts its owner approved: [file-plugins.md](../spec/file-plugins.md). A
service plugin is the operator's own program and no outside service.)

## What is asked, and when

One request: `GET https://ecran.live/releases/newest.txt`.

- A little after the server starts, then once a day.
- After an answer it could not hold, or none: again within the hour.

## What is sent

| | |
|---|---|
| The address | `https://ecran.live/releases/newest.txt`, the same from every server |
| `User-Agent` | `Ecran-server (https://ecran.live)`: that an Ecran server asks |
| `Accept` | `application/json, */*;q=0.1`, as every fetch of the server's says |

And nothing else: no version of the server, no name, no id of the
server or of a device, no cookie, nothing of the collection, of a
plugin or of what is watched. A connection is made for each ask and
closed after it.

## What the site sees

What every site sees of whoever asks it: **the address the home asks
from, and when**. The site is the project's, at `ecran.live`, and whoever
serves it for the project sees the same. From that, and from nothing the
server says, they can tell that at that address a server of Ecran's is
running, and since each start asks a minute later, roughly when it was
started.

## What comes back

A list of the newest release's files and its signature, at most 16
KiB. The server holds the signature to the keys it was built with and
only then reads the list; it compares the list's version with its own
and says on its page, "This server", when a newer one is out. It
fetches nothing the list names and installs nothing.

## Asking nobody

- Start the server with `ECRAN_UPDATES=off`
  ([configuration.md](configuration.md)). Its page then says that it
  does not ask, and nothing tells its owner of a newer version: the
  project's releases are where to look.
- A server built from the repository, which is no release, asks
  nobody whatever it is told: it has no version to compare.
