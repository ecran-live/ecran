# What a device asks

What a paired device asks about what there is to play, and how the
server answers it from its own collection ([collection.md](collection.md))
and from the plugins its owner turned on ([plugins.md](plugins.md)). Every route here stands behind the door "a
device" ([requests.md](requests.md)): a device's credential, JSON
only, no cookie read. The shapes are the contract's
([`packages/contract`](../../packages/contract/README.md)). A guest's
device is answered from what the guest sees and nothing else, and so many
times ([guests.md](guests.md)).

## What is feared

- **A device that asks to be sent somewhere it should not go**, or to
  have a plugin told what it chooses: a path, a title, another device's
  version.
- **A plugin's answer that reaches a device as more than text**, or
  that holds a device's question without end.
- **A record of what somebody watched**, kept by the server.

## A title

A question names a film, or a series and one of its episodes, by the
ids it is known by:

```json
{"kind": "movie", "ids": {"imdb": "tt0063350"}}
{"kind": "series", "ids": {"imdb": "tt0108778"}, "season": 10, "episode": 1}
```

- **Version 1 knows IMDb's id**: `tt` and seven to ten digits, the one
  id the catalogue the apps read and the server share. An id of another
  kind is a member the contract may gain; a question that names only an
  id the server does not know is refused.
- **Season and episode are the catalogue's numbering.** Season 0 holds
  the specials; a series that numbers its seasons by the year is asked
  so.
- **A title goes in the body of a request, never in its address**: what
  a proxy writes down holds nothing of what somebody looked for.

## What there is to play: `POST /v1/versions`

The server answers with the collection's files of the title first, then
asks every plugin that is on for `versions` at once and answers with
what each gave, in the order their operator named the plugins. A plugin
is given 50 seconds, so the device waits a minute.

- **`partial`** is true where a plugin that was asked did not answer.
  Where none did and the collection holds nothing of the title, the
  answer is the word `unavailable`. Where no plugin is on and the
  collection holds nothing of it, the answer is an empty list.
- **Each version carries its reference**, `play`, which the server
  sealed for the device that asked (below).
- **Nothing of the answer is kept.** Asked again, the plugins are asked
  again: a plugin may do something when it is asked (start a download,
  note that somebody is there), and an answer the server kept would do
  none of it.

## A version's reference

A version is named, from then on, by its reference: what the server
sealed for it, which the device hands back whole.

- **It is sealed under a key of the server's own** (XChaCha20-Poly1305,
  a nonce of its own each time): which plugin, the path on the plugin
  the version plays from, the title, which device, and when it ends. A
  file of the collection is named by `collection` where a plugin would
  be, and by an id of the server's own for the file: no path.
  The device can read nothing in it and change nothing: a reference
  changed by one byte opens to nothing.
- **It is the device's it was handed to.** Another device's is refused.
- **It stands for a day.** After that, and once its plugin is taken
  out (or its file went from the collection, or no folder is named
  any longer, or a guest no longer sees where it is from), it is the word `ended`: the device asks what there is to
  play again.
- **A device can hand back only what it was handed.** So a plugin is
  told no path, no title and no version a device made up.
- **A version is played from an address that carries its reference**,
  `/v1/play/<reference>`, so that a player that can send no header can
  play it too ([play.md](play.md)).

The key the references are sealed under is drawn from the server's
secret, which is made when the first plugin is turned on, or when the
server starts with a folder of the collection named, and kept in the
records ([records.md](../server/records.md)).

## Where a version's parts are: `POST /v1/skip`

Asked of one version, by its reference. The plugin the version is of is
asked, and no other; one that is not on for `skip` knows nothing, and
the answer says nothing is in the file. Nothing is known of a file of
the collection.

- **Seconds from the file's beginning.** An intro and a recap have an
  end; credits may go on to the file's end.
- **`own`** says the times were found in this very file. Otherwise they
  are the episode's, from elsewhere, and another cut of it may be off:
  an app does not skip by itself on them.
- **`pending`** names what is still being looked for: the device asks
  again later. A part in neither list is not in the file.

## A version began to play: `POST /v1/started`

Told of one version, by its reference, once its file began to play.
**The plugin the version is of is told, and no other**: no plugin is
told of a play it had no part in, nor of a file of the collection. The answer is `204`. **The server
keeps nothing of it**: no log of plays, no history, no count.

## Rows for the first screen: `GET /v1/rows`

The collection's row comes first, `collection/new`: its titles, the one
with the newest file first. Then every plugin that is on for `rows` is
asked at once. A row's id is its plugin's name, a slash and the
plugin's own id (`media/new`), so two plugins' rows never share one,
nor the collection's. `partial` is as for versions.

**Then come the rows the file plugins last answered**
([file-plugins.md](file-plugins.md)), each under its file's name in the
same way. No file is asked for a device's question: a file is asked on
the server's own clock and at its owner's word, and a device is answered
from what is held. A file that failed, or was not asked yet, makes
nothing `partial`.

**A row holds no address.** A title is its ids, and its name and year
as words to draw while the app's catalogue is asked for the rest; an
app takes pictures from its catalogue.

## What a device is told when it is not answered

A word of the contract's, never the plugin's own text:

| Word | Status | What it means |
|---|---|---|
| `unavailable` | 503 | A plugin was asked and none answered in time or as it should, and the collection holds nothing of it. The owner's page and the log say which, and why. |
| `ended` | 410 | The reference's day is over, its plugin was taken out, or its file went from the collection. Ask what there is to play again. |
| `refused` | 400, 403 | The question is not one the server takes: a title that is not one, a reference that is not this device's. |
| `not-paired` | 401 | No credential, or one that is no device's. |
| `busy` | 429 | A guest asked more than a guest may ([guests.md](guests.md)). `Retry-After` names the seconds. |
| `guest-over` | 403 | The device is a guest's whose last day has ended. It stays paired. |

A play has a word more, `not-yet` ([play.md](play.md)).
