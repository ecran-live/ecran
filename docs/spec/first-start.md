# The first start

How a server that nobody owns gets its owner, and why nobody else
does.

## What is feared

Somebody reaches the server before it has an owner: another machine on
the network, a page open in a browser on it, or anybody on the internet
where the server was put behind a name first. A server that gave itself
to the first comer would be theirs.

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
   **With the word it writes where a browser opens the server**:
   `localhost` on its own machine and the addresses it has on the
   home's network, or the one address it listens on. An address the
   word is not taken from (7, below) is not written.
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
   ([outside.md](outside.md)).
8. **A word may come with the page's address**, as `/?word=…`: it is
   written into the page's field, and that is all. No word that came so
   is tried, and none costs a try: only the form tries a word. Only
   what could be a word is written into the page: its letters, digits
   and dashes, 64 characters at the most. A server that has an owner,
   or takes no word any more, reads none from an address.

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
