# Pairing a device

How an app on a television, a phone or a computer becomes one of the
server's devices, and why nobody else's does.

## What is feared

- **Somebody who reaches the server** asks it to pair a device of
  theirs, or asks so often that a device of the owner's cannot be
  paired.
- **A machine on the network between the device and the server**
  relays what the two say, to end up paired in the device's place, or
  to have the device hold a key of its own as the server's.
- **The owner is brought to approve a device that is not theirs.**

## What somebody does

The device shows a code of eight digits. The owner, signed in at the
server's page, types it. The page then names the device that was
paired.

```
 a device, no credential               the server                       the owner, at the page
 ───────────────────────               ──────────                       ──────────────────────
 makes a code, shows it
 POST /v1/pairing  its message ──────▶ keeps nothing
        ◀───────────── "waiting"
 (again, every few seconds)
                                                                        reads the code off the screen
                                       ◀──── the code, in a form ────── signed in, the password
                                       the code stands: one minute,     given a moment ago
                                       four answers
 POST /v1/pairing  the same ─────────▶ answers with that code
        ◀── its message, its proof
 checks the proof: the server
 holds the code
 POST /v1/pairing/proof  its ────────▶ checks it: the device holds
   proof; sealed: its name             the code. Keeps the device
        ◀── sealed: the server's
            key, the credential
 keeps both                                                             "Paired: the television"
```

**Somebody the owner invited types the code in their place**, on the page
their link opens, for one device of their own ([guests.md](guests.md)).
What follows of the owner is true of them there, but for the password:
the link is what lets them.

**Nothing is ever picked from a list of devices that ask.** A list
would show a stranger's device beside the owner's, under a name of the
stranger's choosing. The owner types what they read on a screen of
their own, and the page says so.

## The code

- **Eight digits, made by the device**, shown in two groups of four.
  It is typed with or without the space or a dash.
- **Never sent.** The device and the server each make a message from
  it; neither message tells the code to somebody who does not have it.
- **Not one of the twelve a person would try first**: eight digits all
  the same, `12345678`, `87654321`. A device makes none of them and
  the server takes none.
- **For one try.** A device takes one answer for a code. Where the
  answer does not prove the server holds it, the device makes a new
  code.
- **A new code is not asked with while the old answer stands.** What the
  owner typed stands for a minute (below), and would spend the new code
  as it did the one before, under the eyes of whoever is reading it. The
  device shows the new code and sends the spent ask on, which is told the
  same again and is no new answer; once it is told something else,
  another code was typed or the minute is over, and the device asks with
  the new one. Nothing of those answers is taken for a proof.

## The proof

The two sides prove to each other that they hold the same code with
**CPace** (draft-irtf-cfrg-cpace, the suite CPACE-X25519-SHA512): the
device asks and the server answers, the code is the password, and a
proof from each side follows (the draft's key confirmation). What it
gives:

- **Whoever listens learns nothing to try codes against.** A code of
  eight digits could otherwise be found by trying all of them at home.
- **Whoever is in between gets one guess.** A machine that relays or
  answers in the server's place has to commit to one code to do it.
  With the wrong one, each side sees a proof that is not the one due
  and ends there.
- **The device ends up holding the real server's key**, since the key
  is handed over sealed under what only the two that hold the code
  share.

The draft is not yet an RFC. Its own test vectors, and one whole
pairing with nothing left to chance, are files of the contract
(`packages/contract/vectors`); the server's code is held to both, and
an app's code is held to the same files.

**The one function Go does not offer**, the map onto the curve, takes
the same time whatever it is given, as the draft requires: what it is
given is made from the code. It is written over the arithmetic that Go
itself signs with, copied into the server
(`apps/server/core/internal/cpace/field`) since Go keeps that package to
itself; a test holds the copy equal to Go's own. A point of low order,
which would give the same key whatever the code, is refused by both
sides.

## What the server keeps for a device that asks

**Nothing, until the owner types a code.** A device that asks is
answered "waiting" and forgotten. There are no places for a stranger
to fill, and no list of those who wait.

**A code the owner typed stands for one minute and answers at most
four askers.** Each answer is one guess at the code for whoever asked,
so a stranger who asks at that moment has 4 chances in 99,999,988, for
each code the owner types. The same ask is told the same again and is
no new answer; an ask that is no message of the pairing's is refused
and is no answer either.

**At most two of the four go to askers who are not on the network the
code was typed from, one to a network** ([outside.md](outside.md)).
Whoever asks without end from elsewhere would otherwise have all four
before the device that shows the code asks again. The device beside
whoever typed the code is always left an answer.

**An answer is for one proof.** The first proof that is sent for it,
right or wrong, spends it. The right one pairs the device, and the
code is used up: whoever else it answered is left with nothing. The
device that was paired, asking once more because the last answer was
lost on the way, is told the same again; nothing is made twice.

**A proof that is refused looks the same whatever was wrong with it**
(no code stands, no answer was given for that session, the proof is
not the one due, what was sealed does not open): the word `refused`.

## Typing the code

Typing a code widens the server, so it is done only in a sign-in in
which the password was given within the last ten minutes
([owner.md](owner.md)). The act checks it, not only the page that
leads to it. Where there are guests, the page asks whose device it is.

**One typed code stands at a time**, since a device that asks does not say
which it shows. The owner's takes the place of any other.

The page never shows the code again. While the code stands, the page
asks for itself every two seconds (the pages have no script) and says
what came of it: the device's name, or that no device showed that
code.

A server that keeps 64 devices takes no code until one is taken back.

## What is handed over

Inside the session the two sides now share, each thing sealed with
ChaCha20-Poly1305 under a key of its own, made from the session's key
by HKDF with SHA-512:

- **The device says what it is called**: one line of at most 64
  characters, and the word for what it runs. Nothing that is not shown
  is taken in a name; the owner's page draws it as text.
- **The server hands over its public key and the device's
  credential** ([devices.md](devices.md)).

**The first device may be paired by the first start's word in a code's
place**: an app that was typed the word of a server with no owner yet is
paired by the same proof, over a channel of its own, before there is an
owner to type a code ([first-start.md](first-start.md), "From an app").
It is handed the same two things.

**The server's key** is ECDSA on P-256, made when the first device is
paired and kept in the records. It is that kind because every
system's own TLS takes it as a certificate's key, and takes few
others. A device keeps the key it was handed, and holds every later
connection to it ([encryption.md](encryption.md)).

## What stays open, and is said

- **Somebody on the network the code is typed from, who floods the
  server with asks at the very moment it is typed**, can take the four
  answers before the device asks again. So can askers from two other
  networks, where the device is not on the network of whoever typed
  its code. The device is then not paired, the code is typed again,
  and nothing was gained but the delay: no code they did not guess
  pairs anything.
- **The owner types a code somebody else gave them**, by a message or
  a call. No proof stands against that: the device that shows the
  typed code is paired. The page says to type only a code read on a
  screen of one's own, and names the device afterwards, where it can
  be taken back.
- **The pairing itself goes over plain HTTP**: a device that is not
  paired has no key to hold a server to. It gives a listener nothing;
  what follows it is encrypted ([encryption.md](encryption.md)).
- **How a device finds the server on the network** is not here: the
  server is announced there ([finding.md](finding.md)), or its address
  is typed. Neither proves it; the code does.
