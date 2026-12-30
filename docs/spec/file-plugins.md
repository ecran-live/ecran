# File plugins: the box, the head, the fetch and a file's life

What a file plugin is to the server, where its text is run, what it says it
is, how the server fetches what it wants fetched, and how a file comes to be
kept, asked and shown: what is feared of it, what holds it, and what stays
open.

A file plugin is one JavaScript file that gives rows for an app's first
screen. Somebody else wrote it: a person, or an assistant on a person's
word. It is the light kind of plugin, beside the service plugin
([plugins.md](plugins.md)), which is a program its operator runs.

Its owner pastes it at the server's page, is shown what it says it is and
the hosts it wants to fetch from, and approves it with the password. Where
an assistant is to write it, the same page has the text to give the
assistant, and the words to paste back when the file does not work. From
then on the server runs it in a box and asks it for its rows, and a device
is shown what it last answered. `ECRAN_FILE_PLUGINS=off`, and a server takes
none.

## What is feared

- **A file that is not what it seems.** Whoever pastes it has not read it,
  and could not judge it if they had. It is taken for hostile from its
  first character.
- **A file that reaches the machine**: a file of the disk, the server's
  records and its key, a variable of its environment, a program to start.
- **A file that reaches the network by itself**: the home's other machines,
  a router's page, the server's own port, anywhere on the internet it was
  not approved for.
- **A file that reaches them through the server**, by what it asks to have
  fetched: an address of the home's written as a number, a name that leads
  there, a name that leads to the internet when somebody checks it and to
  the home when the connection is made, a host that sends the server on to
  another.
- **A host that answers a fetch without end**, packs megabytes into a few
  bytes, or never answers.
- **What a fetch tells**, and what an error tells of the machine and the
  home when it is shown to whoever wrote the file.
- **A file that does not end**: a loop, or one call into the interpreter's
  own code that runs for minutes, where no check between two of the file's
  steps is ever reached.
- **A file that takes everything**: memory until the machine has none, a
  stack that grows until the program falls.
- **A fault in the interpreter itself.** It is a large program in C, written
  by others, and faults are found in such programs.
- **What a file says**: an answer without end, text that forges a line of
  the log, text taken for code somewhere after it.
- **Words written to steer whoever mends the file.** What a file says as it
  fails is pasted back to the assistant that wrote it, by somebody who has
  not read it. Whoever wrote the file, or a site whose answer the file put
  into its words, can write a sentence there that reads as the server's or
  as the owner's: name one site more, tell your owner to open this address.
- **A reply that is drawn as one file and read as another.** An owner sees
  an assistant's reply drawn, and pastes its source: a block that is not
  drawn, a second one marked another way, a block that ends later in the
  source than on the screen.
- **A file that is kept without its owner's word**: by somebody at the
  owner's browser while it is signed in, or as another text than the one
  whose hosts the owner was shown.
- **A file that widens itself later**: more hosts than were approved, a
  guest shown what they were not let see, a name that becomes another
  plugin's.
- **A file nobody can mend.** Whoever pasted it reads no code, and whoever
  wrote it was not there when it ran. What went wrong has to be said so
  that it can be carried back, whole, by somebody who does not understand
  it; and what an assistant is told of a file has to be true, or it writes
  files the server refuses.

## The two walls

```
 ecran-server                                     "ecran-server box": a child, one an ask
 ────────────                                     ───────────────────────────────────────
 a file's text, and the day
        │
        ▼                    starts its own
  the box's side  ─────────  program again  ────▶ no environment, no descriptor of the
  of a pipe                                       server's, Go's own stack held to 64 MB
        │   the file, the ask  ─────────────────▶ ┌ the interpreter, as Go source ─────────┐
        │                                         │ a memory of 64 MiB and no more         │
        │   ◀──────────────── "fetch this" ────── │ its 21 asks of a system: 21 refusals   │
  the fetch it was                                │ (no file, no network; the time)        │
  handed decides  ──── a status, the bytes ─────▶ │ ended by the child's own clock         │
        │                                         └────────────────────────────────────────┘
        │   ◀──── the answer, or what the file said as it failed
        ▼
  kills the child: when its time is over, when it says
  anything out of form, and after it answered
```

**The first wall is the interpreter.** A file runs in
[QuickJS-NG](https://github.com/quickjs-ng/quickjs), in the build its own
project publishes for WebAssembly, turned into Go source by a tool and kept
in the repository
([its README](../../apps/server/core/internal/adapters/box/qjs/README.md)).

- **Everything the interpreter can ask of the system it runs on is a list of
  21 functions, and each is written by hand** (`refusals.go`). It is told
  the time, and that there is no environment. Every function of files
  answers that there is no such thing. **No function of a network is among
  the 21.** The list is the same on every system the server is built for,
  and can be read in one screen.
- **Its memory has a most, 64 MiB**, which is the made code's own: past it
  the interpreter is told there is no more, and the file gets an error.
- **It is Go code, with Go's checks.** The interpreter's C became Go that
  reads and writes one slice of bytes, the box's memory, with every index
  checked. A fault in the interpreter that writes where it should not
  writes into the box's own memory, and nowhere else.
- **A file has no function of the server's to call.** It is handed
  `host.fetch`, which is JavaScript inside the box and puts an address in a
  list. The child reads the list, asks the server, and writes what came back
  into the box's memory as text. **What was fetched is never run.**
- Of the interpreter, the language's own objects are there and nothing
  else: no `fetch` of its own, no `require`, no `process`, no timers, no
  module that reaches a system, and no module loader, so `import` loads
  nothing that is not the file itself.

**The second wall is a process.** Each ask runs in a child: the server's own
program, started again with the word `box`.

- **A child is given nothing of the server's**: no variable of the
  environment (it reads none: the word makes the program a child before
  anything else is looked at), no descriptor but a pipe to read and a pipe
  to write, and what it would write as it falls goes nowhere. Go closes in
  a child what the server opened. What the server was itself started with
  is not Go's: a file, a pipe or a socket that whoever started it left open
  there is marked before each child, and is closed in it too.
- **A child is asked once.** It is killed after it answered, and the next
  ask has a child nobody was in: nothing a file left is there for the next.
- **It pays for the file.** The memory a file fills is the child's and is
  given back when the child ends. A fault that takes the child's process
  down takes one ask with it, and no play.
- **Go's own stack is held to 64 MB in a child.** The interpreter stops a
  file that recurses by a check of its own. It is Go code, so a fault that
  passed that check would recurse on Go's stack, which by itself grows to a
  gigabyte before Go ends the program.

## Two clocks

| | What it does | As the server runs it |
|---|---|---|
| The child's own | The made code looks at every loop and every call whether its time is over, and stops where it stands: in the file's code, or deep in the interpreter's own. The child says so. | a minute for one ask, its fetches in it |
| The server's | The child is killed, whatever it is doing or saying. It stands behind the first, for a child that did not keep its own. | five seconds after |

Each is tested with the other out of reach.

## What a file is, to the box

A file is a module of JavaScript that exports a function named `rows`,
which is called with what the file is told and with `host`. It begins with
its head, which the box passes over as the comments it is:

```js
// ==ecran-plugin==
// {
//   "name": "winners",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["lists.example.org"]
// }
// ==/ecran-plugin==
export async function rows(ask, host) {
  const answer = await host.fetch("https://lists.example.org/winners?year=" + ask.date.slice(0, 4));
  const titles = (await answer.json()).map((film) => ({ kind: "movie", ids: { imdb: film.imdb } }));
  return { rows: [{ id: "winners", name: "Festival winners", titles }] };
}
```

- **It is read first, and none of it is run by being read.** Text that is
  no JavaScript is said then, with its line. The box's own script then asks
  for the file as the language does (`import`), which runs what the file
  does at its top, and calls its `rows`.
- **A file written as a script is refused in words.** One that leaves a
  function named `rows` and exports nothing is told that it exports none,
  and what it has to say. A module is what an assistant writes unasked:
  `export`, and an `await` at the top, are errors in a script.
- **What a file imports is not there**: no module is, but the file itself.
  An `import` of anything else is an error as the file is read.
- **A file is told the day, and nothing else**: `ask.date`, as the world's
  day and not the home's. Nothing of a device, a person, a title somebody
  opened, or the server.
- **`host.fetch(address)`** gives a promise of `{ status, ok, text(),
  json() }`, or fails with the server's words for why the address was not
  fetched. The box decides nothing about an address: it hands it to the
  function it was given, and that function fetches or refuses.
- **Its answer is what `rows` returns, written as JSON.** The box reads
  nothing of it but its length: it is somebody else's text until something
  reads it within bounds.

## The bounds

| | | Held by |
|---|---|---|
| A box's memory | 64 MiB | the made code |
| Go's own stack, in a child | 64 MB | the child, as it starts |
| Boxes at once | 4; a file past that waits its turn | the server |
| Fetches in one ask | 8 | the child, which tells the file so; and the server, which ends a child that wants a ninth |
| An address to fetch | 8 KiB | the child and the server, the same way |
| A fetched answer, as it is handed to a file | 2 MiB; what is past it is cut | the server |
| A file's answer | 1 MiB | the child, which tells the file so; and the server |
| What is kept of what a file said as it failed | 4 KiB | the child and the server |
| One frame of the pipe | 4 MiB, refused before it is read | each side, of the other |
| A file's text | 256 KiB, as it is taken; and what a frame holds | the server, before it reads the head; and again before a child is started |
| The form a file's text arrives in | 1.5 MiB and a form's 16 KiB | the server, before the form is read |
| The owner's wait for a file that is tried | 140 seconds | the server |
| File plugins kept | 8 | the server, as one is approved; and again as the records are read |
| A file's head | 4 KiB | the server, as it reads it |
| What is listed of what an answer had left out | 24 lines, and one that says there is more | the server, as it reads the answer |
| The hosts a file is approved for | 4 | the server, as it reads the head |
| One fetch | 20 seconds; a head of 16 KiB | the server |

A bound that both hold is held twice on purpose: the child is the file's
by the time it answers, so the server takes nothing on a child's word.

## The pipe

What crosses between the server and a child is frames: a kind, a length,
that many bytes. The server sends the file, the ask, and an answer or a
refusal for each fetch; the child sends an address it wants fetched, and
at the end one of three: the answer, what the file said as it failed, or
that its clock ended it. **A frame of another kind, one too long, an
answer over its bound, a ninth fetch, or silence: each is the box broken**,
and the child is killed at once.

## What comes of an ask

| | What it is |
|---|---|
| An answer | the file's own text, at most 1 MiB |
| The file failed and said why | an error it threw, with the line where; or the box's sentence for an answer it could not take. Its words are kept apart from the error itself, so that they are in no line of a log unless somebody puts them there. |
| Its time was over | by either clock |
| The box broke | the child fell, or said what is not a box's to say. Nothing of it is kept. |

## The head

A file says what it is in its first lines: what it is called, which it is,
the kinds it answers and the hosts it wants to fetch from. The server reads
that before it keeps the file, and runs nothing of the file to read it.

```js
// ==ecran-plugin==
// {
//   "name": "winners",
//   "version": "1",
//   "kinds": ["rows"],
//   "hosts": ["lists.example.org"]
// }
// ==/ecran-plugin==
```

**The hosts are a request.** They are what the owner is shown before the
file is kept, and the fetch holds the file to them: a file that names one
host and asks for another is refused at the fetch, whatever its head says.
So what matters of the head is that the hosts an owner is shown are the
hosts the server read, and that there is one way to read them.

- **The first line is `// ==ecran-plugin==`, exactly, and nothing stands
  before it**: no empty line, no other comment, no mark of a byte order.
  A reader that looks for the line anywhere finds one that the file's own
  code wrote into a text.
- **Every line after it begins with `//`**, up to a line that is
  `// ==/ecran-plugin==`, exactly. What stands after the two strokes, and
  one space, is the head's text.
- **Every byte of it is plain ASCII**: a visible character or a space. The
  interpreter ends a comment at four characters, and a reader of lines at
  one of them; the other three are not ASCII, and JSON takes two of them
  inside a text. With one in the head, what a reader takes for a comment
  the interpreter would run. Neither is a character that changes the
  direction a line is drawn in, by which a host's name could be shown as
  another.
- **No backslash stands in it.** JSON reads a name written with an escape
  as the name it stands for, so one head could be written in many ways,
  and whoever looks through a file for a host would not find it. Nothing a
  head may say needs one.
- **It ends within 4 KiB**, and neither of its two lines stands in the file
  again.
- **Its text is one object of JSON, read strictly**: the four members and
  no other, each once, each name as it is written. A looser reader takes
  the last of two members of one name, or one by another case, and what an
  owner was shown would then depend on who read it.
- **Each member is held**: a name as a service plugin has one, and never
  the collection's; a version of at most 32 visible characters; the kinds
  `["rows"]`, since a file answers nothing else; at most 4 hosts, each the
  name of a host on the internet in small letters, once. A host in
  numbers, one with a scheme, a port or a path, and one that stands for
  many names are each refused.
- **What is wrong is said in a sentence that says what a head is**, to be
  pasted back to whoever wrote the file. Nothing of the reader's own error
  is in it.

Its schema and examples are the contract's
([file-plugin.json](../../packages/contract/schemas/file-plugin.json)), and
the server's reader is held to them.

## The fetch

A box has no network. What a file wants fetched it asks the server for, and
the server asks the internet, on the word of a file somebody else wrote. So
the word is held twice. (What the server asks there by itself, whether a
newer version of it is out and what a film or a series is, goes through
the same holds: [releases.md](releases.md), [catalogue.md](catalogue.md).)

```
 the address a file asked for
        │   held as it is written: https://, a host the file was approved for
        │   by its exact name, no user, no port but 443.
        │   For one that is refused nothing is looked up, and nobody is asked.
        ▼
 the name, looked up as it is written
        │   every address it has is held as the connection to it is made:
        │   one of the internet's, on port 443, or refused.
        ▼
 one GET, over a connection of its own
        │   no proxy, no redirect followed, nothing kept for the next;
        │   20 seconds, a head of 16 KiB, an answer of 2 MiB as it was sent.
        ▼
 a status and the bytes, or one sentence of the server's own
```

**The address, as it is written.**

- **`https://` alone.** Nothing is fetched in the clear.
- **A host the file was approved for, by its exact name**: no name under
  it, none that ends in it, no address in numbers. A name is held as ASCII
  before it is made small, so a letter from elsewhere that turns into an
  ASCII one is not that name. A name with a dot after it is refused.
- **No user in the address.** Go would send one as a header.
- **No port but 443**, said or not.
- What stands after a `?` is visible ASCII; what stands after a `#` is sent
  to nobody.

**Where the name leads.** A name says nothing of where it leads, and may
lead somewhere else the next time it is asked. So nothing is checked before
the request: every address the name has is held at the moment a connection
to it is about to be made, and one that is refused is passed over.

- **What is the internet's is a list of the server's own**, written from
  IANA's two registries of special-purpose addresses. Of IPv4: everything
  but the blocks the registry says are not reachable from everywhere, and
  multicast. Of IPv6: the block `2000::/3` alone, less the registry's
  blocks inside it. So this machine, a private network, a link's own
  addresses (a cloud's metadata is among them), the range that carriers and
  overlay networks share, "this network", the blocks for documentation and
  benchmarking, and what is reserved are each refused, in both families.
- **It is not what Go calls private.** Go's own words for an address leave
  out the shared range, "this network", documentation, benchmarking, what
  is reserved, and every prefix that carries an IPv4 address inside an IPv6
  one.
- **An IPv4 address inside an IPv6 one is refused in each way it is
  written**: the mapped form reaches the hold as the IPv4 address it is,
  and is held as that; 6to4, Teredo and a translator's prefix are refused
  as the blocks they are.
- **An address with a zone is a link's own.**
- **The port is held there again**, and so is the way to connect.
- **The name is looked up as it is written.** A resolver that finds nothing
  for a name asks again under the machine's own search suffix, and a file's
  host would then be asked of the home's name server as a name of the
  home's. A dot after the name, where it is handed on to be looked up,
  stops that; the name the host is sent, and the one its certificate is
  held to, stay as written.

**The request.**

- **`GET`, and nothing a file chose but the address.** A file sets no
  header and sends no body.
- **No proxy, whatever the environment says.** With one, the address held
  would be the proxy's, and somebody else would look the name up.
- **A redirect is the answer, and is not followed.** The file is handed its
  status. Following it would connect again, tell the second host the first
  address, and take a file where it was not approved for.
- **A connection each fetch.** One that is kept is not held again when it
  is used again.
- **The host is held to its name** by a certificate that the system's
  authorities vouch for. Where a system has none (a container's image
  that holds the server alone), the authorities are a list the server
  is built with, the Go team's copy of those Mozilla trusts, used there
  and nowhere else ([on-linux.md](on-linux.md), "The authorities,
  without a system").
- **What a host is told**: the address, `User-Agent: Ecran-plugin/1
  (https://ecran.live)`, and that JSON is liked. Not the server's version,
  and nothing of the file, a device or a person. The host sees the address
  the home reaches the internet from, as every host does.

**The answer.**

- **A status and bytes.** No header of the host's is handed to a file.
- **2 MiB, as it was sent.** A longer one is refused, by its length where
  the host says it, and otherwise after 2 MiB were read and no more. **A
  packed answer is not asked for, and one packed anyway is refused**: a few
  bytes can unpack into more than any bound, so nothing is unpacked.
- **20 seconds for the whole of it**, inside the minute a file has; a
  handshake and a head each have a time of their own.
- **An answer that ends before it is whole is none**: the file is handed
  nothing of it.

**What a file is told when a fetch was not made** is one of these, and
nothing else. An error of Go's names the address that was dialled, the
address of the machine's own resolver, the names a certificate is for, and
bytes the host sent. A file is told why its fetch failed, and may say so to
whoever reads what it says: so none of that is in a sentence.

| | |
|---|---|
| The address is not one a file may ask for | not `https://`, a user, another port, a host that is no name |
| The host is not one the file was approved for | |
| The host's address is not one of the internet's | every address its name has was refused |
| The host's name was not found | |
| The host's certificate is not trusted for its name | |
| The host could not be reached, or did not answer as a web server does | |
| The host did not answer whole in time | |
| The host packed its answer | |
| The host's answer is too large | |
| The host's answer ended before it was whole | |

## A file's life

```
 a text, pasted
      │   held to what a text is; its head read; nothing of it run
      ▼
 shown to the owner: its name, its version, each host it wants to fetch from,
      │   and the file of that name it would take the place of
      ▼
 approved, with the password, given with the approval itself
      │   the text that was shown, by its hash, or nothing
      ▼
 kept: the text, its hash, the hosts as they were approved
      │
      ├──▶ asked for its rows, in a box: at the owner's word, a little after
      │    each start, and every six hours; sooner after a failure
      │         │   what it wants fetched: from the hosts that are kept
      │         ▼
      │    what it last answered, held in memory ──▶ a device's rows
      │
      └──▶ taken out: asked no more, shown to nobody, its text kept no longer
```

- **Nothing of a file is run before its owner approved it.** A pasted text
  is held to what a text is (UTF-8, no zero, at most 256 KiB), and its head
  is read as text. A line's end is kept as a line feed, in each of the
  three ways one is written: a browser sends every one of them as two
  characters, whatever was pasted, and to the language they are one. So one
  file is one text, whichever browser pasted it and sends it back to be
  approved.
- **A pasted reply's one block of code is the file.** An assistant answers
  with the file between two lines of three backticks, and a sentence
  around them. A text that does not begin as a file does is looked through
  for such a block, and its inside is the file: that alone is shown,
  hashed and kept, and its head is read as strictly as any file's. The
  block ends at the next line of at least as many backticks as opened it,
  as the form says, so a file that holds a line of three stands inside
  four. **A second block is refused, and so is a block that does not
  end**: which part is the file is nobody's to guess, and a reply that was
  cut short is half a file. A text that begins with the head's first line
  is the file, whole, whatever stands in it.
- **A reply that could be drawn as another file is refused.** What draws a
  reply knows more marks than two lines of backticks. So outside the one
  block no line marks a block in another way (three tildes; backticks set
  in from the line's start, or in a quotation), and nothing opens a part
  that is not drawn (`<!--`); and inside it no line is backticks set in
  from the line's start, which ends the block on the screen and not in the
  source. Each is said in a sentence of its own.
- **A file copied as a screen drew it is said as that.** A terminal draws
  a reply with every line set in and its long lines cut, and without the
  lines of backticks; a block inside a list is written set in. Where a
  text holds no block and the head's first line stands in it with spaces
  around it, the file may be right and the copy is not: the sentence says
  to paste the file itself, and no line is put together or moved to make
  it one. It is refused as it was before, in other words.
- **Approving takes the password, given with the approval itself**,
  whatever was given a moment before. An approval widens the server more
  than anything else its owner does: somebody else's code will run, and the
  hosts it names will be asked from the home's address. A wrong password
  there is counted as every wrong password is.
- **What is approved is the text that was shown.** The server holds nothing
  between the showing and the approval: the approval carries the text again,
  with the hash of the text that was shown. The text is read again, and one
  whose hash is another is refused.
- **A file is fetched for from the hosts that are kept**, which are the
  hosts its owner was shown. Its head is not read again for them.
- **At most 8 are kept.** A new text under a kept name takes the old one's
  place, by an approval of its own, and begins with nothing: what the old
  text answered is not shown as the new one's.
- **A file's name is no service plugin's.** A file that says the name of a
  plugin the operator names, or of one that is on, is refused as it is
  pasted. Where a service plugin is named later under a kept file's name,
  the file is neither asked nor shown, **and the plugin is not turned on
  until the file is taken out**: a guest is let see a plugin by its name,
  and one let see the file would see the program in its place.
- **When a file is asked**: at its owner's word; half a minute after each
  start; six hours after each answer. After a failure it is asked again
  after a quarter of an hour, then twice as long each time, up to six
  hours. One ask of a file runs at a time; the files whose time has come are
  asked together, four boxes at once.
- **A device's question asks no file.** It is answered from what each file
  last answered, which is held in memory: after the collection's row and the
  service plugins', each row's id told after its file's name.
- **A file's answer is a plugin's rows**
  ([plugin-rows.json](../../packages/contract/schemas/plugin-rows.json)),
  and is read as a service plugin's are: member by member, each through the
  same bounds, what is not asked for going nowhere. **Whether there is
  something to play of a title is not taken from a file**: a service plugin
  plays what it lists, and a file plays nothing. What is no such object,
  one without its rows, and one whose every row was left out are no answer;
  a list of no rows is an answer.
- **What was left out of an answer is said to its owner**: a row whose id
  or name is none, a row whose id another has, a title without an IMDb id
  or of no kind, a name or a year that is none, and what is past the most
  rows or titles. Each is a line of the server's own, with numbers and
  nothing of the file's in it: which row, counted from the first, how many
  titles, and what the thing has to be. A service plugin's operator reads
  their plugin's own log; a file's owner has the page alone.
- **One answer is read at a time.** An answer is read whole before it is
  held to its bounds, and a megabyte of it takes the server some hundred
  megabytes while it is read, outside every box.
- **A failure keeps the last good answer.** What went wrong is held as one
  sentence of the server's own, and beside it what the file itself said,
  for its owner alone. The log is told the sentence, and never the file's
  words.
- **A guest is shown a file's rows only where the owner let them see that
  file**, by its name, as a service plugin is ([guests.md](guests.md)). A
  file that is taken out is out of what every guest sees.
- **An ask that whoever asked stopped waiting for says nothing of the
  file**: a browser that left, a turn that did not come in time, the
  server's own end. It is no failure of the file's, and nothing is held of
  it.
- **Taking a file out takes a sign-in and no more**: it narrows the server.

## At the page

```
 "Plugins"                      the file plugins that are kept, each with what came of asking it
    │  "Add a file plugin"
    ▼
 what a file is; the text to    "Copy all of this to an assistant, write what you want after
 give an assistant; and a box    its last line, and paste its reply into the box"
    │  "Read it"                nothing of what is pasted is run by reading it
    ▼
 "Approve this file plugin?"    its name and version, as the file says them;
    │                           "This file wants to ask these sites", each by its name;
    │                           "each of them will see your home's address on the internet";
    │                           the file it takes the place of; the file, as it will be kept
    │  the password, "Approve it"
    ▼
 "Plugins"                      "Try it": the file is asked now, for up to its minute;
                                its rows, and what was left out of them; or what went wrong.
                                One text to paste back to whoever wrote it; "Take out"
```

- **The pages are the owner's, and are answered at home alone**
  ([outside.md](outside.md)), to a sign-in. Each is a plain form: the
  origin's guard and the content policy hold them as they hold every page
  ([requests.md](requests.md)).
- **The approval's form carries the password**, and the act takes no other
  word for it: not the sign-in, and not a password given a moment before
  at another page. It is the one act that widens the server whose form
  does: a file's text cannot be sent on to the page that asks for the
  password and back.
- **The hosts are named one by one, before the password's box**, each as
  the server read it and will hold the file to it, with what approving
  tells them. A file that names none is said to fetch nothing. **The page
  says whose a site is by the end of its name**: a name may begin as a
  known site's and be somebody else's.
- **A new text of a kept name says which of its sites are new**, by name:
  the sites the kept text was not approved for. A file that is mended two
  and three times is approved two and three times, and what changes in what
  it may ask is the one thing its owner can judge.
- **What a file says its name and version are is drawn as the file's own
  words**, set apart from the server's sentence: a version is 32 characters
  of the file's choosing, and may be a sentence.
- **A file's text, and what it says as it fails, are drawn as text.** The
  pages hold no script, and the content policy would run none.
- **The two routes that take a file's text read a larger form than any
  other**: a browser sends a line's end as two characters of three bytes
  each, so a text of 256 KiB may arrive six times as large. Every other
  form is 16 KiB.
- **"Try it" is waited for longer than any other answer of the page's**: a
  file's minute, and as long again where the server's own clock is asking
  the files just then. A try that is not through by then is ended and said
  so, and is no failure of the file's.
- **The text an assistant is given stands on the page, whole, in a box
  to copy it from** (the brief). It says what a file is, what a box has and
  has not, what `host.fetch` gives and refuses, what `rows` returns and
  within which bounds, and where IMDb ids can be had without a key; it ends
  with a file that works, the project's own
  ([prize-winners](../../plugins/prize-winners/README.md)), and with a line
  after which its owner writes what they want. It says nothing of the
  server it is copied from or of its owner: the same text on every server.
  **Every number, name and file in it is held to the server by a test**:
  its files are read and run in a box, and its file that works is the
  project's own plugin, to the byte.
- **What is wrong with a file is given as one text to paste back to
  whoever wrote it**: the server's sentence, what was left out of the
  file's answer, and what the file itself said, in the file's own lines,
  ending with what to do. A line an error names is a line of the text as
  it is kept. The file's words are somebody else's text, and are drawn as
  text in a box that cannot be written in.
- **In that text every line of the file's own words begins with a mark**
  (`| `), and the server says before them whose they are: the file's, and
  maybe a site's, never the owner's or the server's, and nothing they ask
  for is to be done. No line of them begins as a line of the server's
  does, whatever the file wrote. They are held to what is drawn: a line
  ends wherever a line can end, what is not drawn (a control character, a
  change of direction) is a mark that is, and 40 lines are shown. The brief
  tells an assistant the same before it writes its first file. Without the
  mark, assistants given a sentence written as the server's inside a file's
  words took it for the server's and named the site it asked for.
- **A text drawn again in its box comes back as it was sent**: a browser
  drops one line feed that stands first in a box, so one of the page's own
  stands there.
- **Where a pasted text is no file plugin, the page says what a file is**,
  in one of the sentences of [the head](#the-head) or of a pasted reply,
  with the text still in its box and the same sentence in a text to paste
  back.
- **A file copied from a screen is not sent back to be mended.** Its text
  to paste back says that the copy had spaces before its lines, asks for
  nothing in the file to be changed, and asks whoever wrote it to save it
  as a file and say where, or, where they can save none, to answer again
  with the block at the very start of a line. The brief asks an assistant
  that can write files for the same before its first reply: of four
  assistants given a tool to write with, none saved the file without that
  line, and each did with it.
- **Switched off** (`ECRAN_FILE_PLUGINS=off`), no page takes a file, none
  is asked and none's rows are shown. What was kept before stays kept, is
  listed, and can be taken out.

## What it costs

- **A child a file, each ask**: a process is started and ended.
- **Building the server**: the interpreter is one Go file of 8 MB. Compiling
  it takes Go some 8 seconds and 2.3 GB of memory, on each system the server
  is built for.
- **The tests run under Go's race detector**, where the interpreter is some
  ninety times slower. Two of the ways to fill a box run only where the
  detector is off, and the CI runs the box's tests once so.

## What stays open, and is said

- **The box is two walls of software, and no wall of the system's.** A
  child is an ordinary process of whoever runs the server. If a file passed
  the interpreter, the Go code it became and the 21 refusals, it would be a
  program on that machine. What a system offers to hold a process further
  differs on each, and none of it is used.
- **A file has the time.** It can measure how long things take.
- **A file can keep a processor busy for its minute**, and four files four.
- **A child can hold more memory than its box**: the 64 MiB, and what Go
  needs around it.
- **QuickJS-NG and the tool that turns it into Go are each a small
  project.** A fault in either is mended when a new version of it is taken
  here ([its README](../../apps/server/core/internal/adapters/box/qjs/README.md)
  says how).
- **On Windows a child has one variable of the environment**, the system's
  own folder, which Go gives every program it starts there; and what a
  child holds open there is not looked at by a test.
- **What a kept file shows changes with what its hosts answer**, with no
  word of its owner's: the approval is of a text and of hosts, and not of
  what the hosts will say.
- **An approved text was read by nobody.** The owner is shown what the head
  says, and the server holds the file to it; what the code does inside
  those walls is the file's.
- **An assistant can still be steered by what a file says.** The marks and
  the brief make it take the file's words for what they are; they do not
  make it unable to do otherwise. What holds then is the approval: the
  sites by name, and which of them are new.
- **A site whose name begins as a known site's is drawn whole.** The page
  says that a name is whose its end says; the server holds no list of who
  hands out which names, and marks no part of one.
- **A name may draw as nothing, or as more than a line**: a row's or a
  title's name is held to what is printed and to its length in characters,
  and some printed characters are blank, or pile marks on one letter.
- **A year that is not a whole number is no answer**: one such value in a
  file's answer refuses all of it, in the sentence that says what an answer
  is, and names no row.
- **A key written into an address is kept with the file, as text**, and is
  sent to that address's host at every ask. The brief asks for none.
- **The day a file is told is the world's**: a row of "today" is the day
  before's, or the next's, for some hours at most homes.
- **A reply whose one block is set in from the line's start, or stands
  between tildes, is not taken**: the first is refused as a file a screen
  drew, the second in the head's words, each with a text to paste back.
- **A line that a screen cut is not put together again.** A copy from a
  screen that sets no line in is read as the file: where a cut fell in the
  head it is refused in the head's words, and where it fell after it the
  file fails when it is tried, in words that blame the file.
- **What an assistant makes of the brief is the assistant's.** The brief
  is true of the server, and a file written from it is still somebody
  else's code: it is read, approved and held as any other.
- **A reply that is drawn, and copied as it is drawn, has no lines of
  backticks**: a sentence then stands before the file's first line, and
  the text is refused in the head's words. Only a block that is marked is
  looked for; the head's first line is looked for nowhere but at a text's
  start and at a block's.
- **A pasted reply's sentences are thrown away unread.** What an assistant
  said about its file (which sites it asks, what it does) is not shown at
  the approval: the head's own hosts are.
- **What a file last answered is gone when the server stops**: until each
  file is asked again, half a minute after a start, a device is shown none
  of their rows.
- **The home's own address on the internet is an address of the internet's.**
  A name that leads there reaches what the home's router shows the
  internet, from inside.
- **An approved host sees the address the home reaches the internet from,
  and when it is asked.** Whoever holds the host's name decides where it
  leads, among the internet's addresses, and what it answers.
- **The home's name server sees the name of every host that is asked.**
- **The password crosses the home's network with the approval**, as it
  does at every page that asks for it: encrypted in an app that shows
  the pages, and in the clear only where the operator let the pages
  through in plain HTTP ([encryption.md](encryption.md), "The operator
  may let them through").
- **Nothing is held between the showing and the approval**, so the
  approval is of what the owner's browser sends back. A browser that is
  not the owner's own to trust shows what it likes.
- **A home that has IPv6 alone, behind a translator, cannot fetch from a
  host that has IPv4 alone.** The translator's prefix stands for IPv4
  addresses, the home's own among them, and is refused whole.
- **The list of what is the internet's is written by hand.** A block that
  the registries name later is not refused until the list is written again.
- **Three blocks that the registry says everybody reaches are taken**
  (`192.31.196.0/24`, `192.52.193.0/24`, `192.175.48.0/24`), though each
  answers a protocol's own service and no web server is expected there.
