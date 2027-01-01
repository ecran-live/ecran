# A play

What a version's bytes are to the server: where a device fetches them,
what is taken from the plugin and what is sent on, how long a play may
wait, how many there are at once, and how one ends.

A version is found by asking what there is to play
([asking.md](asking.md)): each comes with its reference, `play`, which
the server sealed for the device that asked. A play is that reference
handed back for the version's bytes. What follows is of a plugin's
version; a file of the collection is played at the same address, held
and counted the same way, from its folder by the server itself
([collection.md](collection.md), "How a file is played").

```
 a device                          the server                                 the plugin
 ────────                          ──────────                                 ──────────
 GET /v1/play/<reference> ───────▶ opens the reference: its device paired,
   Range: bytes=1000-              its day not over, its plugin on
                                   counts it: two plays at once a device
                                   GET <the version's path> ────────────────▶ its bytes
                                     the key, the range, the device's mark      (may hold its head
                                   takes 200, 206 or 416, a length,              for a while)
                                   a type of a few, and nothing else       ◀── 206 …
   ◀── 206, its own short list ─── passes the bytes on as they come
   ◀── the bytes ────────────────
```

## What is feared

- **A play's address in other hands**: copied out of a log, a proxy, a
  player's history.
- **A plugin's answer that sends a device elsewhere**, has its bytes
  taken for a page or a script, sets a cookie under the server's name,
  or plays a list of addresses.
- **A connection without end**: a plugin that holds its answer, a
  device that stops reading, connections without number.
- **A play that goes on** after its device or its guest was taken back, or
  its plugin taken out.

## Where a version plays from: `GET /v1/play/{play}`

- **The address carries the version's reference, and no credential.**
  Every player can fetch an address; not every player can send a header
  (a television's own player, a browser's `<video>`, a receiver a phone
  casts to). The reference is the server's own, sealed for one device,
  one version and one day; it is not the device's credential
  ([devices.md](devices.md)), which is never in an address.
- **It is looked up at every request**: its device still paired, its
  day not over, its plugin named and on. Whoever holds it can play that
  one version, and nothing else: it asks nothing and changes nothing.
- **No cookie and no credential is read on this route.** A sign-in
  opens nothing here, and a page elsewhere can do with the address no
  more than a link can.
- **One range of bytes, or the whole**: `bytes=0-`, `bytes=100-199`,
  `bytes=-500`, or no `Range` at all. Anything else is refused (`400`)
  and the plugin is not asked.
- **`HEAD`** answers what `GET` would, without the bytes; the plugin is
  asked the same way.

## What a play is, and two at once

- **A play is one version of a device with bytes flowing**: its
  reference with a connection open, or one that closed in the last five
  seconds, since a player asks for one range after another.
- **A device plays two versions at once, and a guest two over all of
  their devices** ([guests.md](guests.md)), each on at most eight
  connections at once (a player asks for ranges on several; an app
  probes one that seems stuck from another).
- **A third, while two flow, is told `busy`** (`429`, `Retry-After: 5`).
  A play with nothing flowing gives its place, so that an app that tries
  another version, or fetches the next episode while the one before
  plays from what it kept, gets in.
- Two references to one version, from two questions, are two plays.
- **The count is held in memory, and nothing of a play is kept**
  ([records](../server/records.md)). The owner's first page reads it to
  say which devices play at that moment, and from where
  ([devices.md](devices.md)). It also says since when no play has
  flowed, of no device: what a server that installs a newer version by
  itself waits 30 minutes of ([releases.md](releases.md)).

## How long

- **The plugin's head is waited for a minute.** A plugin may hold it
  while it fetches the bytes from elsewhere.
- **Once bytes flow, a minute of nothing ends the connection**: a minute
  in which the plugin sends nothing, or the device takes nothing. A play
  that flows has no end; the server's own 30 seconds for an answer
  ([requests.md](requests.md)) do not bind it.
- A player paused long enough to stop reading is let go after a minute,
  and asks for the rest with a range when it plays again.

## What is taken from the plugin, and what is sent on

| The plugin answers | The device is sent |
|---|---|
| `200`, with a length | `200`, the length |
| `206`, with `Content-Range: bytes 100-199/1000` whose span is its length | `206`, the range, the length |
| `416`, with `Content-Range: bytes */1000` | `416`, the size |
| A `Content-Type` of the set below | That type, and nothing written after it |
| Anything else: another status, a redirect, no length, a length that is not its range's, bytes compressed, a type outside the set | The word `unavailable` |

- **The set**: `video/mp4`, `video/x-matroska`, `video/webm`,
  `video/quicktime`, `video/mp2t`, `video/x-msvideo`,
  `application/octet-stream`. **No playlist**: a list of addresses is no
  type of the set, and a version is one file with ranges.
- **Beside them**: `Accept-Ranges: bytes`, and the policy every answer
  carries ([requests.md](requests.md)), `X-Content-Type-Options:
  nosniff` among it, so that a browser takes the bytes for nothing but
  what they are said to be.
- **Nothing else of the plugin's answer**: no cookie, no address to go
  to, no policy of its own, no name, no tag. **A redirect is neither
  followed nor sent on**: a version's bytes come from the plugin that
  gave it, or not at all.
- **A plugin is asked for a play on connections of its own**, held to
  this machine or the home's network as a question is
  ([plugins.md](plugins.md)). Plays are not counted among the sixteen
  questions a plugin is asked at once: a plugin with plays flowing is
  still asked what there is to play.

## A failure

**Before the first byte, a word of the contract's**, never the plugin's
text:

| Word | Status | When |
|---|---|---|
| `refused` | 400 | A `Range` that is not one range of bytes. |
| `refused` | 403 | A reference changed, made up, or no device's (its device was taken back); or the plugin refuses the play (its `403`). |
| `ended` | 410 | The reference's day is over; its plugin was taken out; the plugin says the version is gone (its `404` or `410`); the collection's file went. The device asks what there is to play again. |
| `guest-over` | 403 | The device is a guest's whose last day has ended ([guests.md](guests.md)). |
| `busy` | 429 | The device, or the guest, has two plays flowing. `Retry-After: 5`. |
| `not-yet` | 503 | The plugin does not have the bytes yet (its `503`). `Retry-After: 5`. |
| `unavailable` | 503 | The plugin did not answer within a minute, or not as a play must; the collection's file is no film by its first bytes. `Retry-After: 5`. |

**Once bytes have begun, only the connection's end is left.** When the
plugin ends short or stops, the server ends the device's connection
short of the length it named: a player sees an answer cut short, never
one that looks whole, and an app asks for the rest with a range. The
owner's page and the log say which plugin and why.

## How a play ends

- **The device leaves**: the plugin's side ends at once.
- **The owner takes the device or its guest back, or the plugin out**:
  its plays are cut at once, every connection of them. A request after is
  refused, or ended. A play is looked up again once it is counted, so that
  one begun in the same moment is not missed.
- **A guest's last day ends**, or what they play is taken from them: the
  same ([guests.md](guests.md)).
- **The reference's day ends while a range flows**: that range runs to
  its end, and the next is `ended`.

## What a plugin is told of a play

The version's path, which the plugin gave itself; the key; the range;
and what every question tells of the device, in headers of the
contract's own: `Ecran-Device-Mark`, `Ecran-Device-Address`,
`Ecran-Device-Player` ([plugins.md](plugins.md)). Nothing else.

## What it costs

A play passes through a second program on the same machine. It is held
to these, measured from outside the server's own process, against the
stand-in plugin asked directly:

| What | Within |
|---|---|
| A list asked of the server, against the plugin asked directly, at the app | 2 ms (median), 10 ms (95th) |
| A seek's first byte, a new connection each, eight films playing | 3 ms |
| The server's processor for a film read at 12 MB/s | 2% of a core |
| An answer held 30 s before its first byte, or mid-file; a device that stops reading for 30 s | As the plugin asked directly |
| 500 devices leaving mid-range | Nothing left open |

```bash
cd apps/server/core
go test -tags budget -run TestBudgets -v -timeout 15m ./cmd/ecran-server
```

It builds both programs, makes the owner, pairs four devices and plays
eight films; it takes some two minutes and fails a row that is over.
The device's side is encrypted, as a device's is
([encryption.md](encryption.md)); the plugin asked directly is not.

## What stays open, and is said

- **Whoever reads a play's address can play that one version** until
  its day ends or its device is taken back. A proxy that writes the
  addresses it passes into its log holds such addresses: keep its log
  as the server's records are kept, or have it leave the path out
  ([running](../server/running.md)).
- **The bytes are not looked at.** A file that is not what its label
  says is not found out by the server; what a file does to a player is
  the player's to hold (an app has its player read the file and nothing
  it names).
- **A type is taken at the plugin's word**, from the set.
