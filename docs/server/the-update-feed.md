# What the server asks the update feed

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

The update feed is one host of the project's, `updates.ecran.live`,
with two files:

| | |
|---|---|
| `GET https://updates.ecran.live/stable.txt` | The newest stable release's list. Every server that asks, asks this. |
| `GET https://updates.ecran.live/beta.txt` | The newest beta's list. Asked too by a server whose owner chose the channel "Beta", and by one that runs a beta whatever its owner chose. |

- A little after the server starts, then once a day.
- After an ask that learnt nothing: again within the hour.
- When its owner presses "Ask now" on the page "This server", and when
  they change the channel: at once, and never more often than once a
  minute.
- Not at all while its owner chose "Off" there.

## What is sent

| | |
|---|---|
| The address | One of the two above, the same from every server that asks it |
| `User-Agent` | `Ecran-server (https://ecran.live)`: that an Ecran server asks |
| `Accept` | `application/json, */*;q=0.1`, as every fetch of the server's says |

And nothing else: no version of the server, no name, no id of the
server or of a device, no cookie, nothing of the collection, of a
plugin or of what is watched, and nothing of what its owner chose to be
told of. A connection is made for each ask and closed after it.

## What the feed sees

What every host sees of whoever asks it: **the address the home asks
from, and when**. And one thing more, from which of its two files is
asked: **whether the server there asks for the betas too**, which is so
where its owner follows them or it runs one. The feed is the
project's, and is served for it by Cloudflare, where its two files are
kept: Cloudflare sees the same. From
that, and from nothing the server says, they can tell that at that
address a server of Ecran's is running, and since each start asks a
minute later, roughly when it was started.

## What comes back

A list of a release's files and its signature, at most 16 KiB. The
server holds the signature to the keys it was built with and only then
reads the list. A list is taken only at the address of its own kind: a
beta's at the stable releases' address is refused, and the other way
round. The server compares the list's version with its own, and the
list's lowest safe version with its own, and says on its page, "This
server", what its owner chose to be told of. It fetches nothing the
list names and installs nothing.

Where the feed says that it has no release of a kind yet, that is no
failure, and the server asks again in a day.

## Asking nobody

- Choose "Off" under "Check for updates" on the page "This server". The
  server then asks the feed nothing, and nothing tells its owner of a
  newer version or of a security fix: the project's releases are where
  to look.
- Start the server with `ECRAN_UPDATES=off`
  ([configuration.md](configuration.md)). Its page then says that it
  does not ask, and has nothing to choose.
- A server built from the repository, which is no release, asks
  nobody whatever it is told: it has no version to compare.
