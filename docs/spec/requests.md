# What every request passes

Before a route's own code runs, a request passes the server's limits,
its guards and the route's door. This page is each of them and what it
is there against. What is answered to whom outside the home, and how
the server knows where a request came from, is
[outside.md](outside.md).

## The routes

Everything the server answers is one table in the code
(`web.Server.Routes`): a method, a path, a door. What is not in it is
not found.

| Route | Door | What it is |
|---|---|---|
| `GET /v1/server` | nobody | The contract: what this is, and which versions it speaks |
| `POST /v1/pairing` | any device | The contract: a device asks to be paired |
| `POST /v1/pairing/proof` | any device | The contract: a device proves it holds the code |
| `GET /v1/first-start` | any device, at home alone | The contract: where the server stands with its owner, as its page says it |
| `POST /v1/first-start` | any device, at home alone | The contract: an app asks with the first start's word |
| `POST /v1/first-start/proof` | any device, at home alone | The contract: an app proves it holds the word, and is the first device |
| `GET /v1/device` | a device | The contract: who this device is to the server |
| `POST /v1/versions` | a device | The contract: what there is to play of a title ([asking.md](asking.md)) |
| `POST /v1/skip` | a device | The contract: where a version's parts are |
| `POST /v1/started` | a device | The contract: a version began to play |
| `GET /v1/rows` | a device | The contract: rows for the device's first screen |
| `GET /v1/profiles` | a device | The contract: who watches on the devices of this home, or of this guest ([profiles.md](profiles.md)) |
| `PUT /v1/profiles/{profile}`, `DELETE /v1/profiles/{profile}` | a device | The contract: a profile made or said anew, and one taken out |
| `GET /v1/profiles/{profile}/places` | a device | The contract: what changed of where a profile's films and episodes stand, since a mark ([places.md](places.md)) |
| `POST /v1/profiles/{profile}/places` | a device | The contract: a device says where films and episodes stand |
| `GET /v1/profiles/{profile}/history` | a device | The contract: a profile's plays, a page of lines from the newest ([history.md](history.md)) |
| `DELETE /v1/profiles/{profile}/history` | a device | The contract: every line of a profile's history is forgotten |
| `DELETE /v1/profiles/{profile}/history/{line}` | a device | The contract: one line is forgotten |
| `GET /v1/profiles/{profile}/list` | a device | The contract: what changed of a profile's list, since a mark ([list.md](list.md)) |
| `POST /v1/profiles/{profile}/list` | a device | The contract: a device says what was put on a profile's list, and what was taken off |
| `GET /v1/profiles/{profile}/choices` | a device | The contract: what changed of what a profile chose, since a mark ([choices.md](choices.md)) |
| `POST /v1/profiles/{profile}/choices` | a device | The contract: a device says what somebody chose |
| `GET /v1/profiles/{profile}/continuing` | a device | The contract: what a profile has to go on with, read from its places and the catalogue ([next.md](next.md)); nothing of the server's is changed |
| `POST /v1/profiles/{profile}/next` | a device | The contract: what a title's Play means for a profile, or what follows an episode; the title is in the body; nothing of the server's is changed |
| `GET /v1/profiles/{profile}/watched` | a device | The contract: what a profile has finished |
| `GET /v1/titles/{title}` | a device | The contract: what the catalogue says of a title ([catalogue.md](catalogue.md)) |
| `GET /v1/pictures/{title}/{picture}`, `GET /v1/pictures/{title}/{season}/{episode}` | a device | The contract: a picture of a title's, or of an episode's, as bytes |
| `GET /v1/shelves` | a device | The contract: which shelves a page of an app has; the server asks nobody for it |
| `GET /v1/shelves/{shelf}` | a device | The contract: a shelf's titles, from the copy or from the catalogue's source |
| `POST /v1/search` | a device | The contract: what the catalogue finds for what was typed, which is in the body; nothing of the server's is changed |
| `GET /v1/play/{play}`, `HEAD /v1/play/{play}` | a play | The contract: a version's bytes ([play.md](play.md)) |
| `GET /` | nobody | The page: what it shows depends on the server and on who asks |
| `GET /static/style.css` | nobody | The page's style sheet |
| `POST /claim` | nobody | Makes the owner: the first start's word |
| `POST /sign-in` | nobody | Makes a sign-in: the owner's password |
| `POST /sign-out` | the owner | Ends the sign-in |
| `GET /confirm`, `POST /confirm` | the owner | The password, given again |
| `GET /password`, `POST /password` | the owner, just asked | Another password |
| `GET /devices` | the owner | The devices that are paired |
| `POST /devices/take-back` | the owner | Ends a device |
| `GET /devices/pair`, `POST /devices/pair` | the owner, just asked | The code a device shows, typed |
| `GET /guests` | the owner | The guests ([guests.md](guests.md)) |
| `POST /guests/take-back` | the owner | Ends a guest, with their link and their devices |
| `POST /guests/unlink` | the owner | Ends a guest's link |
| `GET /guests/new`, `POST /guests/new` | the owner, just asked | Somebody let in |
| `GET /guests/{guest}`, `POST /guests/{guest}` | the owner, just asked | What a guest sees, and until when |
| `POST /guests/{guest}/link` | the owner, just asked | A link for one more device of a guest's |
| `GET /people` | the owner | Who is kept: the home's profiles, and those under each guest |
| `POST /people/forget` | the owner | A profile forgotten |
| `GET /plugins` | the owner | The plugins named, and which are on ([plugins.md](plugins.md)) |
| `POST /plugins/take-out` | the owner | Ends a plugin |
| `GET /plugins/on`, `POST /plugins/on` | the owner, just asked | A named plugin, asked what it is, turned on |
| `GET /plugins/file`, `POST /plugins/file` | the owner | A file plugin pasted, and shown with the hosts it names ([file-plugins.md](file-plugins.md)) |
| `POST /plugins/file/approve` | the owner | A file plugin kept: the form carries the password |
| `POST /plugins/file/try` | the owner | A file plugin asked now |
| `POST /plugins/file/take-out` | the owner | Ends a file plugin |
| `GET /collection` | the owner | The collection's folders and the files without an id ([collection.md](collection.md)) |
| `POST /collection/read` | the owner | The folders read again |
| `POST /collection/match` | the owner | An id typed for a file or a series' folder |
| `POST /collection/forget` | the owner | An id typed, forgotten |
| `GET /collection/folders/add` | the owner, just asked | The machine's folders, a step at a time, to find one |
| `POST /collection/folders/add` | the owner | A folder named for the collection: the form carries the password |
| `POST /collection/folders/remove` | the owner | A folder taken out of the collection |
| `GET /server` | the owner | What the server is called, how it is found, where its records are ([finding.md](finding.md)) |
| `GET /catalogue` | the owner | The page: the catalogue's key, whether its source answers, how much is kept |
| `POST /catalogue/key` | the owner | A key given for the catalogue's source: the form carries the password |
| `POST /catalogue/key/take-out` | the owner | The key taken out, and the copy thrown away with it |
| `POST /catalogue/throw-away` | the owner | The copy thrown away |
| `POST /server/name` | the owner | A name given to the server: the form carries the password |
| `GET /invite/{invitation}`, `POST /invite/{invitation}` | a link | The page a guest's link opens, and the code typed there |

## The doors

- **Nobody**: no credential is asked for. Behind this door stand only
  what tells a caller where it has arrived, and the two acts of the
  page that make a credential, each with a length, a life and a count:
  the word ([first-start.md](first-start.md)) and the password
  ([owner.md](owner.md)).
- **The owner**: a sign-in that still stands.

  These two doors' pages, and the one below, are **answered at home
  alone**, unless the operator said from where else: from anywhere
  else they are refused (`403`) before a cookie, a password or a word
  is read ([outside.md](outside.md)). What the server is
  (`GET /v1/server`) and the style sheet are answered everywhere.
  A first start from an app, below, is at home alone as they are.
- **The owner, just asked**: a sign-in in which the password was given
  within the last ten minutes. Three acts that widen the server stand
  behind the owner's door instead, and take the password in their own
  form: a file plugin approved, a folder of the collection named, the
  server given a name ([owner.md](owner.md)).
- **A link**: whoever opens the link a guest was sent
  ([guests.md](guests.md)). The secret in the address is what is looked
  up, at both routes; it lets a code be typed for one device of that
  guest's, and nothing else. Over plain HTTP it is refused (`403`) before
  it is looked up.
- **Any device**: an app that has no credential yet. Behind this door
  stand only the two steps of a pairing ([pairing.md](pairing.md)),
  the third act that makes a credential: 4 KiB a message, nothing kept
  of a device that asks, and a code the owner typed that stands for a
  minute and answers four. **And a first start from an app**
  ([first-start.md](first-start.md), "From an app"): what the server's
  page says of its owner, and the same two steps over the first start's
  word, within its ten tries and ten minutes, at home alone, for one
  device and no owner.
- **A device**: a device that was paired, by the credential in its
  `Authorization` header ([devices.md](devices.md)). Without it the
  answer is `401` and the word `not-paired`. Over plain HTTP the answer
  is `403` and the word `not-encrypted`, and the credential is not looked
  at ([encryption.md](encryption.md)).
- **A play**: whoever hands back a version's reference in the address
  ([play.md](play.md)). No credential is asked for: the reference, which
  the server sealed for one device, is what is looked up, at every
  request, and it plays that one version and nothing else. Over plain
  HTTP it is refused as a device's question is.

**The last three doors are an app's, the others the page's, and
nothing crosses.** On an app's route no cookie is read, so a browser
that is signed in as the owner is nobody there; on the page's routes
no `Authorization` header is read, so a device's credential opens
nothing of the owner's.

Without a sign-in, a `GET` is sent to the page's front (`303`) and
anything else is refused (`403`). With a sign-in in which the password
was not just given, a `GET` behind the third door is sent to the page
that asks for it again, and anything else is refused.

## A GET changes nothing

No route with `GET` writes a record, makes or ends a sign-in, or counts
a try. A link, an image's address or a browser that fetches a page
ahead of time can therefore do nothing to the server.

One thing is left behind by a device's request, whatever its method:
the day it was made, noted in the device's record when it is not the
day already there ([devices.md](devices.md)). Such a request carries
the device's credential in a header, which no link and no page of
another site can send.

## A change is taken only from the server's own page

On the page's routes, every request that is not a `GET` is refused
unless a page of this server's sent it:

1. Where the browser says where the request came from
   (`Sec-Fetch-Site`), it must say `same-origin`. A page on another
   site, a sibling site, and an address typed by hand are all refused.
2. Where it does not, the `Origin` it names must be the server's own:
   the same scheme, name and port the request came to.
3. A request that carries neither is refused.

This is what stands against a page elsewhere, open in the owner's
browser, that sends the server a form. It covers the two open acts
too: no other site can sign a browser in to a server, or spend the
first start's tries.

The `SameSite=Strict` cookie stands behind it and is not relied on
alone.

## An app's route is held by what it carries

An app is no page: it names no origin, and the rule above would turn
every app away. An app's route is held instead by the device's
credential; for the two steps of a pairing, by the pairing's own
bounds; for a first start from an app, by the first start's; for a
play, by the reference in its address.

A page in the owner's browser still cannot use these routes:

- **What an app sends is read only when it says it is JSON**
  (`application/json`; `415` otherwise). A browser lets a page send
  that to another site only after asking the server whether it may,
  and the server answers no such asking: it sends no header that
  allows another origin anything.
- **A device's credential is in no browser.** The owner's cookie is
  not read on these routes.
- **A play changes nothing and opens one version.** A page elsewhere
  knows no reference: the server hands them to devices alone. And what a
  play answers, another site's page may not read
  (`Cross-Origin-Resource-Policy: same-origin`, below).

## The Host is held

A request is answered only when its `Host` is an address, `localhost`,
or a name the operator gave in `ECRAN_ORIGINS`. Anything else is
refused (`403`).

It is what stands against a page that points a name of its own at the
server's address: to the browser such a page and the server are then
one origin, and without this check the page could read what the server
answers.

**Under a name given with `https://`, only what the operator's proxy
passed on is answered**, and what the server encrypted itself: the name
says that a request came encrypted, and anybody can say a name. And a
request that says a proxy passed it on, from an address that is no
proxy's of the server's, is refused whole. Both are in
[outside.md](outside.md).

## The policy every answer carries

| Header | Value | Against |
|---|---|---|
| `Content-Security-Policy` | `default-src 'none'; style-src 'self'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'` | Any script at all, anything loaded from elsewhere, a form sent elsewhere, the page inside another's frame |
| `X-Content-Type-Options` | `nosniff` | A browser taking an answer for another kind than it says |
| `X-Frame-Options` | `DENY` | The page inside a frame, for a browser that does not read the policy |
| `Referrer-Policy` | `same-origin` | The server's addresses told to other sites. (Not `no-referrer`: a browser then names no origin on the server's own forms.) |
| `Cross-Origin-Opener-Policy`, `Cross-Origin-Resource-Policy` | `same-origin` | Another site's page holding on to, or loading, the server's |
| `Cache-Control` | `no-store` | A page of the owner's kept by the browser or by a proxy |

The pages are forms drawn by the server, with no script, so the policy
forbids every script and breaks nothing. What they draw (the mark, the
word, the icons) is in the page's own text, so nothing is fetched but
the one style sheet ([pages.md](pages.md)). What somebody sent is drawn
as text.

## The limits

Go's HTTP server gives a connection no end unless it is told to.

| Limit | Value | Against |
|---|---|---|
| A connection's first byte, a handshake, and a request's head each arrive within | 5 seconds | A client that sends a byte a minute |
| A whole request arrives within | 15 seconds | The same, in the body |
| An answer is taken within | 30 seconds | A client that does not read |
| A connection is kept between requests for | 2 minutes | Connections held open |
| A request's head is at the most | 16 KiB (`431` beyond) | A head without an end |
| A form is at the most | 16 KiB (`413` beyond) | A body without an end |
| The form a file plugin's text arrives in is at the most | 1.5 MiB and a form's 16 KiB, on the two routes that take one and no other, read only for a sign-in ([file-plugins.md](file-plugins.md)) | The same, where a text of 256 KiB arrives up to six times as large |
| What an app sends is at the most | 4 KiB (`413` beyond) | The same |
| A question a plugin answers may take | a minute: the plugin's 50 seconds and a margin, past the limits above | Go ending the connection, or the request, under a plugin's answer |
| A file plugin that its owner tries may take | 150 seconds: its minute, as long again for its turn, and a margin, past the limits above; the try itself is ended ten seconds before | Go ending the connection under a file's answer, and a try that waits without end |
| A play's head may take | 70 seconds: the plugin's minute and a margin, past the limits above | The same, under a plugin that holds a play's head |
| A play's bytes may be untaken for | a minute, from each write on: a play that flows has no end | A device that stops reading holding a connection, and the plugin's side with it |

A form is read only when it says it is one
(`application/x-www-form-urlencoded`; `415` otherwise).

## A failure

Under `/v1` a failure is the contract's: `{"error": {"word": "…"}}`,
with `not-found` for what is no route, `refused` for a request the
server does not take as it came, `not-paired` for a request without a
device's credential, `not-encrypted` for a device's request over plain
HTTP, `guest-over` for a guest's whose last day has ended,
`unavailable` when the plugins asked did not answer, `ended` for a version's reference past its day, `not-yet` and
`busy` for a play, or a guest's question, change or tell, that may be asked
again after the seconds `Retry-After` names ([play.md](play.md),
[guests.md](guests.md)), `taken` and `full` for a profile whose name
another has, or that is one more than there may be
([profiles.md](profiles.md)), and `failed` when something
inside the server went wrong. Elsewhere it is a line of
plain text.

## What Go's own server would write

Go's HTTP server, under the routes, writes lines of its own: a
handshake that failed, a request it failed inside of, a connection it
could not take. Left alone it writes them to the program's output, past
the server's log, **with the caller's address in them**. The log holds
no address ([records.md](../server/records.md), "The log"), and nobody
outside is to make it grow. So the server is handed where those lines
go (`web.NewHTTPServer`), and each is read before it is written:

| Go's line | What the log writes |
|---|---|
| A handshake that did not end | **Nothing.** It is no failure of the server's: a device that left before it was answered, as an app does when a page it asked for is replaced; a caller that speaks no TLS the server takes; somebody who connects and says no more. Whoever reaches the port makes as many as they like |
| A request the server failed inside of | "a request failed inside the server:", what failed and where in the code, **without who asked** |
| A line known to name nobody (the listener could take no connection, an answer's head written twice) | As Go wrote it |
| Any other line | That a line was not passed on: one that Go writes tomorrow may name a caller |

**What this leaves open, and is said**: a device that cannot reach its
server because the two do not agree on a handshake leaves no line at
the server. The app says why on the device.

