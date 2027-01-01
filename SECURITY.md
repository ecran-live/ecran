# Security

## Reporting a vulnerability

Report it in private, through GitHub:
[Report a vulnerability](https://github.com/ecran-live/ecran/security/advisories/new),
which is also the button of that name under the repository's Security
tab. Do not open a public issue for it: an issue is read by everybody
before a fix exists.

That form is the way that is preferred: the report, the questions and
the fix stay in one place. Whoever cannot use it may write to
<security@ecran.live>, which the maintainer reads. There is no other
private channel.

A report that can be acted on says:

- the commit you tested, and every setting you changed from its
  default;
- what you ran and what happened: the steps, the requests the server
  was sent, the file or the answers the app was given, and what each
  did with them, as they were, not what the code suggests would
  happen;
- where the attack starts from (somebody on the same network, a page
  open in the owner's browser, a server the app is pointed at, a file
  it is given to play) and what it gains that this position does not
  already give.

Test only on devices and servers of your own.

A tool may help to find a fault. Reproduce the fault yourself before
you report it: the output of a scanner or of a language model, with no
effect shown on a running build, is closed without an answer.

## What is supported

The releases so far are betas, and no app is in a store. The `main`
branch is the one supported version: a report is tested against it and
a fix lands there, and is in the release after. Where a fix mends a
fault of security in a release, that release's servers are told so by
the one that follows it ([docs/spec/releases.md](docs/spec/releases.md),
"The lowest safe version").

## What is here

The beginning of the server (the first start, the owner's sign-in,
pairing a device by a code, a guest let in by a link, the service
plugins it asks what there is to play, a version's bytes passed on from them, the folders it
is given played by itself, its announcement on the home's
network, the file plugins its owner pastes and approves, each run in a
box and fetched for by the server, what it keeps of who watches, the
catalogue it asks TMDB for with its owner's key, and a page for all of
it), the apps for Apple TV, for a Mac and for iPhone and iPad, each of
which finds a server there, is paired with it, shows its library and
plays from it, and the brand.

## How the server is meant to be run

What the server stands against is judged from here.

- **By one person, on a machine of their own, for their home.**
  Whoever can read the server's output, or the folder it keeps its
  records in, is its operator: the first start's word is written to
  the one and the owner's record is in the other
  ([docs/server/records.md](docs/server/records.md)).
- **On a home's network, by its address**, where a paired device speaks
  to it encrypted, held to the key it was handed
  ([docs/spec/encryption.md](docs/spec/encryption.md)), and a browser
  on the server's own machine opens its pages over plain HTTP, a
  browser on another machine only where the operator said so
  (`ECRAN_PLAIN_PAGES`); **from anywhere else, behind a proxy
  of the operator's that holds a certificate**, by a name given to it in
  `ECRAN_ORIGINS`, the proxy named to it in `ECRAN_PROXY`
  ([docs/server/running.md](docs/server/running.md)). From outside the
  home it answers an app and a guest's link, and not its owner's pages
  ([docs/spec/outside.md](docs/spec/outside.md)).
- **As a service, under an account of its own; in a container, on the
  machine's own network.** The package for Linux runs it so. On a
  network of a container's engine the server may be shown the engine's
  address for whoever asks, and cannot hold its owner's pages to the
  home ([docs/spec/on-linux.md](docs/spec/on-linux.md)).
- **The collection's folders are named by the owner, with the
  password, or by the operator**; either may name any folder the
  account the server runs as can read, so that account is the bound.
  The names and the contents of the files in them are not trusted
  ([docs/spec/collection.md](docs/spec/collection.md)).
- **A service plugin is the operator's own program**, named by them,
  turned on by the owner, and not confined: what it does on its machine
  is the operator's ([docs/spec/plugins.md](docs/spec/plugins.md)).
  What the server tells it, and takes from it, is the server's.
- **A file plugin is somebody else's code, and is trusted with
  nothing.** Its owner pastes it at the page, at home, is shown the
  hosts it names, and approves it with the password. The server then
  runs it in a box, and asks those hosts, from the home's address, for
  what the file names ([docs/spec/file-plugins.md](docs/spec/file-plugins.md)).
  What the file shows on the home's devices, and what its hosts answer,
  are the file's and the hosts'. `ECRAN_FILE_PLUGINS=off` and the
  server takes none.
- **It tells the home's network that it is there**, by a name, an
  address and a port, and nothing more; `ECRAN_ANNOUNCE=off` turns that
  off ([docs/spec/finding.md](docs/spec/finding.md)).
- **A server that is a release asks the project's update feed, once a
  day, whether a newer version is out**, says nothing of itself as it
  asks, believes only a list signed by a key it was built with, and
  installs nothing; its owner turns that off at the page, and
  `ECRAN_UPDATES=off` as it starts
  ([docs/spec/releases.md](docs/spec/releases.md)). **Where the app
  that started it can install a newer version, which is on Windows, it
  fetches that version's setup from the same feed**, keeps it only
  where its size and its hash are those of a line of that signed list,
  and the app installs it on its owner's word: the list's signature is
  what stands between the feed and what is installed.
- **A server whose owner gave it a key asks TMDB what a film or a
  series is**, and for its pictures: the second thing, and the last,
  that the server asks the internet by itself. The key is the owner's
  own, given on their password, sent to TMDB alone and drawn on no page;
  TMDB sees the address the home asks from and which titles are looked
  at there, and nothing of a device or a person. With no key, or with
  `ECRAN_CATALOGUE=off`, TMDB is asked nothing
  ([docs/server/tmdb.md](docs/server/tmdb.md),
  [docs/spec/catalogue.md](docs/spec/catalogue.md)).
- **Everybody else is not trusted**: another machine on the network,
  a page open in the owner's browser, anybody who reaches the server
  from outside. What stands against each, and why, is
  [docs/spec](docs/spec), a subject a file.

## What is a vulnerability

- Becoming the server's owner without the first start's word, or
  after it has one.
- Doing, without the owner's sign-in, anything but what
  [docs/spec/requests.md](docs/spec/requests.md) lists as open; or,
  with a sign-in in which the password was not just given, what asks
  for it again.
- A page on another site, open in the owner's browser, making the
  server do anything, or reading what it answers.
- From outside the home's network: a page of the owner's answered, a
  try at the password or at the first start's word heard, or anything
  believed of where a request came from that the operator's named proxy
  did not say; from anywhere, the server's version told without a
  sign-in.
- Somebody outside the home making the owner at home wait for their
  sign-in; or, from one network, taking every answer of a code that
  was typed on another.
- A device paired without the owner, or a guest at a link that stands,
  typing the code it shows, or, at a server with no owner yet, without
  the first start's word; a second device paired by that word; or
  anything learned from a pairing, by listening to it or by standing
  in it, that lets codes be tried faster than one a pairing.
- With a device's credential, anything but what a device may do; or
  anything at all with the credential of a device that was taken back.
- A guest shown, or playing, what the owner did not give them, or anything
  once they were taken back or their last day has ended; a guest's
  question that tells a plugin it may start a download; a guest asking or
  playing more than [docs/spec/guests.md](docs/spec/guests.md) says.
- A guest's link that pairs two devices, or one once it is used, taken
  back or past its days; one taken, or made, for plain HTTP; its secret in
  the records or the log.
- A release, or a list of one, taken for the project's without a
  signature by one of the project's keys that holds; a signature made
  for another use, or of other bytes, held; the server telling its
  owner of a version on any other word; the server fetching or
  installing anything a list names; a beta's list taken where the
  newest stable release's is asked for; anything of the server told to
  the update feed but that a server asks.
- The server reaching anything but a plugin's address on this machine
  or the home's network, or sending a plugin's key anywhere else; a
  plugin turned on, or its kinds widened, without the owner's password
  given a moment ago; a plugin named from the page.
- A plugin told more than its side of the contract says: a device's
  credential or name, anything of the owner's, a mark another plugin
  could match; or told of a play of another plugin's version.
- What a plugin answers reaching a device or the owner's page as
  anything but text and the contract's members: an address, markup
  that is drawn as markup, a line that forges another; or an answer
  that holds a device's question, or the server, past its time and
  size.
- A device's credential or a play's reference taken over plain HTTP at
  the server's own address; a connection on which the server does not show
  its key, or a certificate that carries another.
- A device naming a version it was not handed, or a plugin being told
  a path, a title or a version a device made up.
- A file of the collection's folders reaching a device or the page as
  anything but its bytes and text: a name drawn as markup, a file sent
  as anything but what its first bytes say; the server reading, through
  a folder, anything outside it (a `..`, a link, a name), opening what
  is no regular file, held by a FIFO, writing into a folder, or asking
  anything on the internet about a file; a folder or an NFO that holds
  the server past the bounds the docs give.
- A folder named for the collection, or the server given a name,
  without the owner's password in that very form; the folders of the
  server's machine listed to anybody but the owner, in a sign-in in
  which the password was given within the last ten minutes; a file's
  name, a hidden folder or what a link leads to in that list; the
  folder the records are kept in named as one of films.
- A version's bytes played with anything but its reference, or with a
  reference whose device was taken back, whose plugin was taken out or
  whose day is over; a play going on once its device was taken back or
  its plugin taken out; a device playing more versions at once than
  [docs/spec/play.md](docs/spec/play.md) says.
- What a plugin answers to a play reaching a device as more than the
  server's short list: a redirect followed or sent on, a cookie, a
  header of the plugin's, a status or a type outside the sets, an end
  short of the length that looks whole.
- A title somebody asked about, or that a play began, kept by the
  server or written into its log.
- A way to try passwords, the first start's word or a pairing's code
  faster than the docs say.
- The password, a sign-in's token, the first start's word, a
  pairing's code or a device's credential in an address, in what the
  server writes to its log, or kept anywhere but as the docs say; a
  play's address in what the server writes to its log.
- A request that makes the server stop, or hold memory or a connection
  without end; or a packet to the port it is found by (5353) that does.
- The server's announcement sent to anything but the home's network's
  own group address, answering a question from outside its subnet, more
  often than [docs/spec/finding.md](docs/spec/finding.md) says, or
  saying more than a name, an address and a port.
- A file's text in its box ([docs/spec/file-plugins.md](docs/spec/file-plugins.md))
  reaching a file, a variable, a descriptor or the network of the
  machine; going on past its time or holding more than its memory;
  taking the server down, or leaving anything for the file after it;
  what was fetched for it being run; or the server taking a box's
  child at its word.
- A file plugin kept or run without its owner's password, given with
  that very approval; kept as another text than the one whose hosts
  were shown, or fetched for from a host that was not; taken, asked or
  shown where they are switched off; its rows shown to a guest the
  owner did not let see it.
- The server fetching, for a file, anything but an `https://` address
  of a host the file was approved for, on port 443: an address of this
  machine, of the home's network or of one set aside, in any way it can
  be written and by any name that leads there; through a proxy, or by a
  redirect it followed. Or a fetch that holds the server past its time
  and its size, or tells a file, the page or the log more of what went
  wrong than the docs' sentences: an address that was dialled, the
  machine's resolver, a host's own bytes.
- What a file answers, or says as it fails, reaching a device, the page
  or the log as anything but rows' members and text.
- The Apple TV app giving what opens its server (a device's
  credential), or a token it keeps, to anything but the server or the
  service it belongs to: to a server at a home's address that does not
  show the key it was paired by, or over plain HTTP, first of all.
- A file the app is given to play making the player fetch an address
  the file names, or read something else on the device.
- A device's credential or a token reaching the app's log.
- A key, a token or a private address in this repository or its
  history.

## What is not

- **What the server's operator can do.** Whoever reads its output or
  writes its records' folder owns it by design.
- **What a service plugin does on its own machine**, or with what it is
  told. It is the operator's program, and the page says it cannot be
  confined before the owner turns it on.
- **What an approved file plugin shows, and what its hosts learn.** The
  owner approved a text and its hosts: the rows are the file's own, and
  each host sees the address the home reaches the internet from, and
  when it is asked. The page says both before the password is given.
- **A file plugin that keeps a processor busy for its minute**, four at
  once, every six hours. The docs say so.
- **A plugin's questions and key read off the home's network**, where
  the operator put the plugin on another machine. The docs say to keep
  it on the server's machine or a container's network.
- **A guest's link used by whoever it was passed on to.** It pairs one
  device, the owner's page names it, and the docs say so.
- **The owner's password read off the network over plain HTTP, where
  the operator let the server's pages through** (`ECRAN_PLAIN_PAGES`).
  A browser holds to no key of the server's, so the server shows its
  pages in plain HTTP to its own machine alone unless it is told
  otherwise; told so, every page says that it crosses the network
  unencrypted.
- **What a flood costs.** The server fails no paired device under one
  machine's worth of requests, and gives no caller less than another:
  the processor a flood asks for is the proxy's or the router's to
  refuse.
- **A proxy the operator did not name, that hides itself**: one that
  sends no header of a proxy's and rewrites the `Host` is a caller on
  its own machine to the server. The docs say what a proxy must send.
- **A play's address read off a proxy's log.** It plays that one version until its day ends or its
  device is taken back, by design: every player can fetch an address,
  and not every player can send a header. The docs say how to keep it
  out of a proxy's log.
- **A version that is not what its plugin says it is.** The server
  passes a version's bytes on and does not look at them. What the bytes
  do to the app's player is the app's, above.
- **Somebody on the home's network announcing a server of their own**,
  or having this one take another name or none. The list an app shows
  proves nothing; the pairing does, and the docs say so.
- **A pairing delayed** by somebody who floods the server at the
  moment a code is typed: the code is typed again, and the docs say
  so.
- **The owner typing a code that somebody else gave them.** The page
  says to type only a code read on a screen of one's own, and names
  the device that was paired.
- **The owner made to wait** by somebody who sends wrong passwords:
  the wait is a minute at the most, and the docs say so.
- **A fault in software the app or the server is built on** (mpv,
  FFmpeg, Go and the other pieces of
  [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)). Report it to that
  project. How Ecran drives that software is Ecran's.
- **A known flaw in a dependency** that Ecran does not reach. Where it
  does, show the path.
- **An attack that starts on the device itself**: a jailbroken Apple
  TV, or a Mac that holds the developer's signing keys.

## What to expect

Ecran has one maintainer. A report is read and answered where it was
made, in its advisory or by mail; no time for that is promised, and a
fix takes the time it takes. Please set no deadline. A question in the
same place is welcome when it has been quiet for long.

There is no bounty.

When the fix is on `main` an advisory is published, with credit to
whoever reported it if they want it. Please publish nothing about the
fault before then.
