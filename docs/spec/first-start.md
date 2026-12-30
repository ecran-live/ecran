# The first start

How a server that nobody owns gets its owner, and why nobody else
does.

## What is feared

Somebody reaches the server before it has an owner: another machine on
the network, a page open in a browser on it, or anybody on the internet
where the server was put behind a name first. A server that gave itself
to the first comer would be theirs.

And **somebody listens on the home's network** while the server is made
its owner's from another machine: a word and a password typed into a
browser there cross the network as they are typed.

## What the server does

1. **It starts only on its records' folder.** `ECRAN_DATA_DIR` must
   name a folder that is there. A folder that is missing, or a records
   file that cannot be read, is a refusal to start: the server never
   makes the folder and never starts afresh over a file it cannot
   read.
2. **Whether it has an owner is read from the owner's record itself**,
   in the records file, and from nowhere else. There is no second note
   of it that could disagree with the record.
3. **Without an owner it opens a first start**: it makes a word of 160
   random bits, writes it once to its own output, and keeps only a
   hash of it. The word is written as eight groups of four letters and
   digits; it is taken in either case, with or without the dashes.
   **Before the word it names the two ways it is typed**, an app
   first ("From an app", below), then a browser at the server's page.
   **With the word it writes where a browser opens the server**:
   `localhost` on its own machine, or the one address it listens on
   where that is the machine's own. The addresses it has on the home's
   network are written only where its operator let its pages through
   in plain HTTP ([encryption.md](encryption.md), "The operator may let
   them through"): a browser there is otherwise shown no page that
   takes the word. An address the word is not taken from (7, below) is
   never written.
4. **The word and a password make the owner.** The page asks for both.
   The owner's record is written, the first start is closed for good,
   and the browser is signed in.
5. **The word is taken for ten minutes and for ten wrong tries.**
   After either, no word is taken, not the right one either, until the
   server is started again, which makes a new word.
6. **A server that starts with an owner opens no first start**, writes
   no word and takes none.
7. **The word is taken from the home's network alone**, unless the
   operator said from where else: from anywhere else the page is
   refused before the word is read, and no try is spent
   ([outside.md](outside.md)). **And in plain HTTP, from the server's
   own machine alone**: a browser on another machine of the home is
   shown the page that says the ways in, and the word it sent is not
   read ([encryption.md](encryption.md), "Plain HTTP is refused to a
   browser on another machine").
8. **A word may come with the page's address**, as `/?word=…`: it is
   written into the page's field, and that is all. No word that came so
   is tried, and none costs a try: only the form tries a word. Only
   what could be a word is written into the page: its letters, digits
   and dashes, 64 characters at the most. A server that has an owner,
   or takes no word any more, reads none from an address.

## From an app

A server on a machine with no screen is made its owner's from another
machine. A browser there is not shown the first start's page in plain
HTTP: the word and the password would cross the home's network in the
clear. An app that can show the server's pages has a way in which
neither does.

```
 an app, on the home's network                                  the server, no owner yet
 ─────────────────────────────                                  ────────────────────────
 GET /v1/first-start ───────────────────────────────────────▶   "open", "closed" or "owned"
 somebody types it the word
 POST /v1/first-start  its message ─────────────────────────▶   answers from what it kept of the
        ◀── its message, its proof                              word: one of the ten tries
 checks the proof: the server holds
 the word. If not, it sends no more
 POST /v1/first-start/proof  its proof; sealed: its name ───▶   checks it: the app holds the word.
        ◀── sealed: the server's key, a credential              The try is given back; the app is
 keeps both                                                     kept, the server's first device
 opens the server's page, the word in its address,
 over TLS held to that key ═════════════════════════════════▶   "Make this server yours": the word
                                                                and a password make the owner (4)
```

1. **The proof is a pairing's**, with what the server kept of the word in
   the code's place ([pairing.md](pairing.md), "The proof"): CPace, the
   app asking and the server answering, then a proof from each side, and
   what follows sealed. The word is never sent. What stands in the code's
   place is the hash the server kept, which an app works out of the word
   it was typed: the server keeps no more of the word for this than it
   did.
2. **It is another channel than a pairing by a code**: the channel's name
   is part of what both sides start from, so a message made for one
   proves nothing in the other.
3. **An answer is a try until it is proved.** The server cannot tell a
   right word from a wrong one before the proof comes, so each answer is
   counted with the wrong words typed at the page, ten together; the
   proof that holds gives its try back, as the right word in the form
   costs none. The same ask is told the same again and is no new try;
   what is no message of the proof's is refused and is none either.
4. **The app is paired, and nobody is made the owner.** The proof that
   holds makes the server's key and keeps the app as a device of the
   home's own, as a pairing does ([pairing.md](pairing.md), "What is
   handed over"). The owner is made as ever, by the word and a password
   at the first start's own page (4, above), which the app opens next,
   the word in the page's address (8, above), over a connection it holds
   to the key it was just handed ([encryption.md](encryption.md)). The
   server draws no other page for it, and the app reads no password.
5. **One answer is for one proof, and a first start pairs one device.**
   The first proof sent for an answer spends it, right or wrong. Once an
   app is paired, no other is answered; the app that was paired, sending
   its proof once more because the answer was lost on the way, is told
   the same again.
6. **At home alone, within the word's minutes.** The three routes are
   refused from anywhere else before anything of them is read, as the
   page is ([outside.md](outside.md)); after the ten minutes, or once
   the server has its owner, no ask is answered and no proof is taken.
7. **Whatever is refused is refused the same**: the word `refused`.

**What an app is told before any word** (`GET /v1/first-start`) is what
the server's page says to a browser that opens it on the server's own
machine: that it has no owner and takes its word, that it takes none until it is started
again, or that it has its owner. An app then shows the right page by
itself. It is answered on the home's network alone, and
`GET /v1/server`, which is answered everywhere, still says none of it.
It proves nothing: whoever answers at an address may say any of it.

**The apps for a Mac, an iPhone and an iPad take this way**
([the Mac's app](../../apps/client/mac/README.md), "A server with no
owner"): a server that says it has no owner has the page of its word
in the code's place. The device's side is in the Swift package the apps
are built over (`EcranFirstStart`, with the page's model,
`FirstStartModel`): held to the contract's vector value by value, and
run by the package's tests against a server left at its first start.
**An Apple TV shows no page, and makes no owner**: it says so in one
sentence, asks the server again every few seconds, and shows its code
once there is an owner.

**The password is chosen in the server's page, as the app shows it, and
a password manager is not offered it by itself there.** To the systems
the apps run on, a page an app shows is no browser's: a manager fills
and offers to save by itself only for a domain the app has proved to be
its own, which a home's address cannot be. So each app says one line of
its own over that page, and over no other: on a Mac that a password is
made in the manager and pasted, on an iPhone and an iPad that the
manager is behind the key over the keyboard. The page's fields are
named for a manager all the same ("A password manager finds the
fields", below), and a browser on the server's own machine is offered
what a browser is.

## Why each part

- **A word, and not only a window of minutes.** Without a word the
  first to reach the server within the window owns it.
- **Shown in the server's own output.** Whoever can read that started
  the server, or could have. Nobody on the network can. Where a system
  starts the server as a service, its output is the service's log,
  which the system keeps for whoever runs the machine: the package for
  Linux says the words once more as its install ends, to the one who
  installs it ([on-linux.md](on-linux.md)).
- **Ten minutes and ten tries.** 160 bits are not guessed in ten
  tries. The limits are there so that a server left unclaimed does not
  go on taking tries for as long as it runs.
- **Where to open it, beside the word.** Somebody who starts a server
  for the first time has ten minutes, and does not know its address.
  The addresses are written once the server listens, so that what is
  written answers.
- **A word in the address.** What starts the server for somebody who
  has no terminal (the app on a Mac, [on-a-mac.md](on-a-mac.md); the
  app on Windows, [on-windows.md](on-windows.md)) reads
  the word where the server wrote it and hands it to a browser, and an
  address is what a browser is handed. The page treats it as what
  somebody typed into the field and has not sent yet. A form that is
  refused for its password keeps its word in the field for the same
  reason: whoever got it so has nowhere to read it again. The page
  says that a word came with its address only where it did: the form
  carries that with the word, and it chooses between two sentences of
  the page and does nothing else.
- **A restart to open it again.** Starting the server is something
  only its operator can do.
- **The password is looked at before the word.** A password the rules
  refuse costs no try, so a typing mistake does not close the first
  start.
- **Two claims at once make one owner.** The record is made under one
  lock, and the second is refused.
- **A proof, and not the word sent encrypted.** An app that is not
  paired holds no key to know the server by. Sent to whoever answers,
  the word would be theirs to use at the real server within its minutes.
  With the proof, whoever answers in the server's place without the word
  shows a proof that is not the one due, and learns nothing to try the
  word by; the app ends there, and no password's page is opened.
- **The word can be read later, and what was sealed cannot.** The word
  stays in the server's output. Each side adds a secret of its own to the
  proof and throws it away, so that whoever kept what crossed and reads
  the word afterwards opens nothing of it.
- **A device before an owner.** The app needs the server's key before a
  password is typed, and the key is handed over inside the proof, where a
  pairing hands it. A device and a key are then what a first start from
  an app leaves if it is left before the password: only somebody who held
  the word made them. Started again, the server says a new word, and its
  owner finds that device in the list of devices, to take back or keep.

## An empty folder is a first start, and a missing one is a refusal

A disk that is not mounted can leave an **empty** folder where the
records were (the mount point). The server cannot tell that from a new
installation, and starts a first start. **What stands then is the word
and its minutes**: nobody who cannot read the server's output becomes
the owner, and the operator who sees a server ask for a word that
already had an owner knows that the records are not where they were.
Mount the disk and start the server again: it finds its owner.

## What the page shows

| The server | The page |
|---|---|
| has no owner, the word is taken | "Make this server yours": the word (in its field already, where it came with the address), a password, the password again |
| has no owner, the word is no longer taken | "Start the server again" |
| has an owner | "Sign in" |

The contract's `/v1/server` says the same to everybody whether the
server has an owner or not.

## A password manager finds the fields

The page where the first password is chosen, the sign-in and the page
where the password is changed each say what their fields are, in the
words browsers and password managers read: a password that is chosen is
a new one, one that is asked is the current one. A server has one owner
and asks for no user name, and a manager saves a login under one: the
three pages carry a field for it that is not shown, with the word
`owner`, which the server reads nowhere. So a manager can make the
password and keep it, and whoever chooses it need not think of one.
That the pages carry these marks is held by a test; nobody tried them
with a password manager.

## What stays open, and is said

- **A first start in a browser from another machine is in the clear,
  where the operator let the pages through** (`ECRAN_PLAIN_PAGES`). The
  word is used up by then, and the password is not: whoever listened
  has it. Otherwise it is refused, and the ways are a browser on the
  server's own machine, that machine's page reached through SSH from
  another ([installing](../server/installing.md)), and an app ("From an
  app").
- **Somebody on the home's network can spend the ten tries**, at the
  page or by asking as an app does. The server is started again, and
  they gained nothing.
- **To an app, another word and another machine answering in the
  server's place look the same.** That is the proof's making: neither
  shows the proof that is due.
