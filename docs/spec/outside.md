# From outside the home

What the server answers to somebody who is not on its home's network,
how it knows where a request came from, and what a stranger who asks
without end cannot take from the people of the home.

## What is feared

- **Somebody on the internet reaches what is the owner's**: the page
  where the password is typed, the first start's word of a server that
  has no owner yet. Where media servers were entered from the internet,
  it was through such a page.
- **Somebody says they are the proxy**, or says where they came from,
  to be taken for the home.
- **Somebody asks without end**, and a pairing is never answered, or
  the owner never signed in.
- **Servers that were not kept up are found by what they say they
  are.**

## The server knows its proxy

Away from home a server is reached by a name, through a proxy of the
operator's that holds the name's certificate
([running](../server/running.md)). The server is told where that proxy
connects from, in `ECRAN_PROXY`: addresses or networks, never every
address.

**A name given with `https://` and no proxy named is a refusal to
start.** Such a name says that what comes under it came encrypted. Only
the proxy can know that, and without knowing the proxy the server would
have to take anybody who says the name for it.

From then on:

- **Under a name given with `https://` the server answers what its
  proxy passed on, and what it encrypted itself.** The same name said
  by anybody else, over plain HTTP, straight at the port, is refused
  (`403`) before anything the request carries is looked at.
- **Where a request came from is the connection's own address**, and
  for what the proxy passed on, **the last address of
  `X-Forwarded-For`**: the one the proxy itself wrote, of whoever
  connected to it. What stands before it in that header the caller may
  have written. A proxy that says nothing that is an address is known
  by its own, and is never the home.
- **No other header is read**, and none from anybody else. A request
  that says it was passed on (`X-Forwarded-For`, `Forwarded`, `Via`,
  `X-Forwarded-Proto`, `X-Forwarded-Host`, `X-Real-IP`), from an
  address that is no proxy's of the server's, is refused whole: a proxy
  the server was not told of would make every caller one of the home's.

## Home, and everywhere else

**At home** is this machine (the loopback), a private address
(`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `fc00::/7`) and a
link's own (`169.254.0.0/16`, `fe80::/10`). Not the range carriers and
overlay networks share (`100.64.0.0/10`): who asks from there is not in
the home.

It opens nothing. It narrows what is answered, and keeps one caller
from having what is there for several.

| | At home | From anywhere else |
|---|---|---|
| The contract's routes: what the server is, a pairing, a device's questions, a play | answered | answered |
| A guest's link, and the style sheet its page is drawn with | answered | answered |
| **The owner's pages, the sign-in, the first start's word, and a first start from an app** (the three routes of the contract's that are not answered everywhere) | answered | **refused (`403`)**, before a cookie, a password or a word is read |

**At home is not on the server's own machine.** Of the home's callers
the server tells one more apart: the loopback, from which no other
machine's connection comes. The owner's pages are answered in plain
HTTP to that one alone; to another machine of the home they are
answered encrypted, or not at all
([encryption.md](encryption.md), "Plain HTTP is refused to a browser on
another machine"). The refusal from outside the home comes first: who
asks from there is told that the pages are opened from the home's
network, whatever way they asked.

So a server that has no owner yet is nobody's to take from the internet,
and nobody there spends the word's ten tries
([first-start.md](first-start.md)).

**The operator may open the owner's pages to more**, in
`ECRAN_OWNER_FROM`: networks, as `100.64.0.0/10` for a tailnet, or the
word `anywhere`. The sign-in then stands alone against whoever is
there. **It says from where, and not how**: from there too the pages
are answered encrypted, and in plain HTTP only where the operator set
`ECRAN_PLAIN_PAGES` as well. The server cannot know that a network
encrypts by itself.

## What asking without end cannot take

Asked as fast as one machine asks (40,000 requests a second, 7,000
handshakes, 10,000 connections that say nothing), the server takes one
to three processors and fails no request of a paired device: a list
that takes 1.4 ms takes 3.5. Two things such a flood did take, and no
longer does:

- **The owner's sign-in.** Wrong passwords are counted apart for the
  home and for everywhere else, each with its own wait
  ([owner.md](owner.md)). Whoever sends them from outside makes nobody
  at home wait, and a right one given at home does not let them off.
- **A pairing.** A typed code answers four askers, and each answer is a
  guess at the code ([pairing.md](pairing.md)). **At most two of the
  four go to askers who are not on the network the code was typed
  from, and no network gets more than one of those.** A network is the
  home as one, an IPv4 address by itself, and an IPv6 address by its
  first 64 bits, since whoever has one address of those has all of
  them. The device beside whoever typed the code (the owner at home, a
  guest at their link's page) is then always left an answer.

## What a stranger is told

`GET /v1/server` says that an Ecran server answers and which versions
of the contract it speaks, and **not which version of the server it
is**. Neither does any page, header or failure that is answered without
a sign-in. The owner reads it on their own page.

## What stays open, and is said

- **A flood costs the processor it asks for.** The server gives no
  caller less than another; what stands in front of it (the proxy, the
  router) may.
- **A pairing whose two ends are on different networks** (a code typed
  on a phone over its carrier's network, for a television at home) is
  answered from the two answers anybody may have: askers from two
  other networks at that moment take them, and the code is typed
  again.
- **Whoever holds the name and a certificate for it is the server to a
  device that was paired under the name.** There the system's check of
  the certificate is all there is: the key a device holds its server to
  at home is not shown by a proxy ([encryption.md](encryption.md)).
- **The proxy sees everything that passes it**, and so does whoever
  runs a tunnel in its place.
- **That an Ecran server answers at a name is told to anybody**, and a
  certificate's name is written into public logs by whoever issued it.
- **A proxy that hides itself** (it sends none of those headers, and
  rewrites the `Host` to the server's address) cannot be told from a
  caller on its machine. On the server's own machine everybody it
  passes on is then on that machine, and is answered the owner's pages
  in plain HTTP. The guide names what a proxy must send.
- **A container's engine that sends a port on may hide the caller the
  same way**: the server is shown the engine's own address, a private
  one, for whoever asked, and everybody is at home. Nobody is then on
  the server's own machine, a browser on the machine that runs the
  container least of all: its pages are opened from an app, or let
  through by `ECRAN_PLAIN_PAGES`. A container of the server is run on
  the machine's own network for that
  ([on-linux.md](on-linux.md), "The machine's own network, and why").
