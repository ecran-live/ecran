# Service plugins

What a service plugin is to the server: who names one, who turns it on,
where it may be, what it is told and what is taken from it.

A service plugin is a program that whoever runs the server runs beside
it, on the same machine or the home's network. The server asks it what
there is to play, where a version's parts are, and the rows of a
device's first screen ([asking.md](asking.md)), tells it when a
version began to play, and asks it for a version's bytes at the path it
gave the version ([play.md](play.md)). **It never asks the server
anything.** Its side
of the contract is a document of its own,
[`packages/contract/plugin-openapi.json`](../../packages/contract/plugin-openapi.json).

A plugin is no outside service: it is the operator's own program on
their own machine, and the server asks nothing on the internet for it or
about it. The files the server plays by itself are its collection's
([collection.md](collection.md)), and need no plugin. The light kind of
plugin, one file of JavaScript that the server runs in a box and fetches
for, is the file plugin ([file-plugins.md](file-plugins.md)).

## What is feared

- **A plugin that is not what it seems.** It is a program on the
  operator's machine, and nothing the server does confines it.
- **Something that is not the server asking a plugin**, to be answered
  what the server would be, or to use the plugin to reach what it can.
- **The server made to reach elsewhere**: a plugin's address, or what
  a name looks up to, pointing at another machine, a router's page, a
  cloud's own address for its metadata.
- **What a plugin answers**: markup, a line's end that forges another
  line, an address for a device to go to, an answer without end, one
  that never comes.

## Who names a plugin, and who turns it on

```
 whoever runs the server                the server                  the owner, at the page
 ───────────────────────                ──────────                  ──────────────────────
 ECRAN_PLUGINS=media=http://…:7000
 the key, in a file both read  ───────▶ reads both when it starts
                                        asks it nothing yet
                                                                    "Plugins", "Turn a plugin on":
                                        GET /v1/plugin  ──────────▶  the password given a moment ago
                                        ◀── its name, its kinds      reads what it says it is,
                                                                     and the sentence below
                                        keeps: on, and these kinds ◀ "Turn it on"
```

- **Whoever runs the server names it**: its name, its address and the
  key the two share, in two variables
  ([configuration.md](../server/configuration.md)). Nothing at the page
  points the server at an address: a sign-in in other hands can turn on
  only what the operator named. **No plugin may be named `collection`**:
  that is the collection's name in a version's reference, in the count
  of plays and before its row's id ([collection.md](collection.md)).
- **The owner turns it on**, in a sign-in in which the password was
  given within the last ten minutes ([owner.md](owner.md)): a plugin
  widens the server. The page says first:

  > **A plugin is a program on your machine. It can do what any
  > program there can, and it is told every title this server's people
  > open.**

- **It is asked only the kinds it said it answers when it was turned
  on.** One it says later is shown on the page and not asked until the
  owner turns it on again.
- **It is not turned on under the name of a file plugin that is kept**
  ([file-plugins.md](file-plugins.md)): a guest is let see a plugin by
  its name, and one let see the file would see this program in its
  place. The owner takes the file out first.
- **The owner takes it out** with a sign-in alone: that narrows the
  server. It is asked nothing from then on, and the versions it gave
  end.
- A plugin that is on and is no longer named is asked nothing, and the
  page lists it for the owner to take out.

## Where a plugin may be

**On this machine, or on a network that is the home's own or a
container's**: the loopback (`127.0.0.0/8`, `::1`) or a private address
(`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `fc00::/7`). Not the
internet, not a link's own addresses (`169.254.0.0/16`, where a cloud
answers with its machines' secrets), not the range that carriers and
overlay networks share (`100.64.0.0/10`), not "any address".

- **This is held to the address the server is about to connect to**,
  after a name was looked up, at every connection. A name whose answer
  changes between two questions takes the server nowhere else.
- **No proxy**, whatever the environment says: a proxy would be sent
  the question and the key. A plugin is reached directly.
- **No redirect is followed.** A redirect is no answer: Go's client
  would send the key again, to another port of the same host.
- The address is `http://`, a host and a port, and nothing else.

A container named in the same Compose file is a private address to the
server, so a plugin in a container of its own is reached by its name.
**The server cannot tell such a container from another machine of the
home's network**: both are private addresses. Over the home's network
the question and the key travel in plain HTTP; on the machine, or on a
container's network, they do not leave it.

## The key

- **Whoever runs the server makes it**, one a plugin: 32 visible
  characters or more, at random (`openssl rand -hex 32`).
- **It is in a file that both read**, and nowhere else: the server
  reads the file named as the plugin in the folder `ECRAN_PLUGIN_KEYS`
  names, when it starts. A Docker secret is such a file. It is not kept
  in the records, not shown on the page and not written into the log.
- **The server sends it with every question**, in the header
  `Authorization: Bearer <key>`, and to the plugin's address alone.
- **The plugin answers nothing without it**, compares it in the same
  time whatever was sent, and listens where nothing but the server
  reaches it: the loopback, or a container's network with no port
  published. Those three are the plugin's to do, and its side of the
  contract says so.

## What a plugin is told

The question, and of the device that asks:

| What | Why |
|---|---|
| **A mark for the device, made for this plugin alone** | So that a plugin can tell its devices apart. The same device is always the same mark to one plugin; two plugins' marks for one device cannot be matched; the mark gives nothing of the device's id back. It is an HMAC-SHA-256 of the plugin's name and the device's id under a key of the server's own, 128 bits of it. |
| The address the device's request came from | The connection's own; of what the operator's proxy passed on, the one the proxy says it came from, and the proxy's own where it says none ([outside.md](outside.md)). |
| The word for what the device runs | `tvos`, as the device gave it when it was paired. |
| Whether it may start a download to answer | Always so for the owner's devices, never for a guest's. That it is a guest's is not said ([guests.md](guests.md)). |

**Never** the device's credential or its name, the owner's sign-in or
anything of the owner's, or a word of another plugin's. A request
carries no cookie and no header but its own: the key, what it accepts,
what it sends, and `Ecran-server/<version>`. A question tells the
device's mark, address and player in its body; a play, which has no
body, in headers of the contract's own (`Ecran-Device-Mark`,
`Ecran-Device-Address`, `Ecran-Device-Player`), with the range the
device asked for.

A device taken back and paired again is a new device to every plugin.

## What is taken from a plugin

An answer is read **within a time and a size**, and copied **member by
member** into the server's own types, each held to its bounds:

| Kind | Time | Size |
|---|---|---|
| What it is (`GET /v1/plugin`) | 5 s | 16 KiB |
| `versions` | 50 s | 1 MiB, 100 versions |
| `skip` | 10 s | 16 KiB |
| `started` | 10 s | its status alone |
| `rows` | 15 s | 1 MiB, 20 rows of 100 titles |
| A play | its head within a minute, then a minute between two of its bytes; no end while they flow | the length it names, which it must name |
| A connection | 2 s | a head of 16 KiB |

- **A status of 200 and JSON, or no answer.** `started` takes 204 or
  200. A play takes 200, 206 or 416 and a type of a few, and says what
  went wrong with four more ([play.md](play.md)). Anything else (another status, a redirect, a type that is not
  JSON, an answer cut short or larger than its size, one that is not
  of its kind) is no answer.
- **What names something is taken as it is or not at all**: an id, a
  path, a kind, a file's name, a language's tag. **What is drawn is cut**
  at its length, with an ellipsis: a label, a name.
- **An item with a line's end, a control character or a character that
  only steers the text** (a change of direction, a joiner of no width)
  is left out, and so is one whose ids or path are not what they should
  be. The rest of the answer stands.
- **A member the server did not ask for is not copied**, so it goes
  nowhere: an address, a picture, a header, anything.
- **A path names a place on the plugin itself**: it begins with one
  slash and can name no other host. The server seals it into the
  version's reference ([asking.md](asking.md)) and never shows it to a
  device.
- **No row holds an address**: a title is its ids, its name and its
  year. An app takes pictures from its catalogue, by the ids.
- **At most 16 questions at once** to a plugin. Past that, a question
  is not asked, and the device is told `unavailable` at once: a plugin
  that holds its answers cannot gather the server's requests behind it.
  **A play is no question**: it holds a connection for hours, so plays
  have connections of their own, held by the same rules, and are
  counted by device instead ([play.md](play.md)).

What a device is told when a plugin was slow, wrong or gone is a word of
the contract's, never the plugin's text ([asking.md](asking.md)). The
owner's page says which plugin and why, in the server's words, until
the plugin answers again, and so does the log.

## What stays open, and is said

- **A plugin is not confined.** It runs as whoever the operator runs it
  as, sees every title this server's people open, and can do on its
  machine what any program there can. The page says so before it is
  turned on, and only the operator can name one.
- **Whoever can read the key's file can be the server to the plugin.**
  It is the operator's file; keep it to the two accounts.
- **A plugin on another machine of the home's network** is asked in
  plain HTTP: whoever is on that network reads the questions and the
  key.
- **A plugin that answers wrong things in the right shape** (a version
  that is not what its label says) is not found out by the server.
