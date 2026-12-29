# Finding the server

How an app on the home's network finds the server without its address
being typed: what the server says of itself there, to whom, what it
reads, how it keeps its name, and what its owner is told of it. The way is multicast DNS (RFC 6762)
with DNS-SD (RFC 6763), which Apple calls Bonjour and which Apple's and
Android's systems look through by themselves.

```
 the server                       the home's network (224.0.0.251, port 5353)
 ──────────                       ───────────────────────────────────────────
 listens on :32726
   on each of its networks:
   "has anybody the name Ecran?"  three times ──▶   another server: "I have" ──▶ "Ecran (2)", tried in turn
   "Ecran is here"                twice       ──▶   an app's list shows "Ecran"
                                              ◀──   an app that opens later: "which servers of Ecran's are there?"
   "Ecran, 192.0.2.10, port 32726"            ──▶   the app connects to that address
 ends
   "Ecran is gone"                            ──▶   it leaves the list
```

## What is feared

- **The server made to send to somebody else.** A question can name a
  sender who did not send it, and an answer is larger than a question:
  a server that answers whoever a question names is a way to flood
  somebody. Media servers' own ways of being found were used so.
- **A question from the internet answered**, which tells a stranger that
  the server is there and where.
- **More told than an app needs**: the network is everybody's on it, a
  guest's and a television's too.
- **A packet made to harm whoever reads it**: a length past its end, a
  name that points at itself, a count of records that are not there.
- **The server kept talking**, or its log filled, by somebody who asks
  without end or says that every name is theirs.
- **Somebody else's server taken for one's own.**
- **A server nobody finds, and nobody told why**: a system that does
  not let it onto the network says so to the program alone.
- **The server renamed by somebody who is not its owner**, to pass for
  another on every device's list.

## What is said

A name, a host, the host's addresses on that network, and the port:

| Record | What it holds | Believed for |
|---|---|---|
| `_ecran._tcp.local` `PTR` | the name: `Ecran._ecran._tcp.local` | 75 minutes |
| the name, `SRV` | the host and the port | 2 minutes |
| the name, `TXT` | nothing: the record must be there, and is empty | 75 minutes |
| the host, `A` | the server's addresses on that network, 8 at most | 2 minutes |
| the name and the host, `NSEC` | that neither has any other record, so that an app does not wait for an IPv6 address | 2 minutes |

**And nothing else**: not the server's version, not whether it has an
owner, not who, not a device, not the machine's name. The host is
`ecran-` and 80 random bits, made up at every start. An app that wants
to know more asks the server itself (`GET /v1/server`).

**The name is "Ecran"** unless its owner gives it another at the page,
or whoever starts it does in `ECRAN_NAME`. It is not the machine's
name, which is often a person's.

**It says the same to everything it is asked**, in one message: an app
that asks where a server is hears its address with it.

## Where

On each of the machine's networks that is up, carries multicast and
gives the machine a private IPv4 address (`10.…`, `172.16.…` to
`172.31.…`, `192.168.…`). Not on the loopback, not on a line to one
other machine as a VPN's is, not at an address of the open internet: a
server in a data centre announces nothing.

Where `ECRAN_LISTEN` names an address, on that address's network alone;
where it names the loopback, or any address that is not a home's, on
none, and the log says so. The networks are looked at every ten
seconds: one that comes, goes or changes its address is followed while
the server runs.

## To whom

- **Everything the server sends goes to the group's one address**
  (`224.0.0.251`), which every responder on the network hears and no
  router passes on. Its connection to a network has no way to send to
  any other, whatever it is asked and whoever the question says it is
  from. **This is less than RFC 6762 asks**: it has a responder answer a
  question from a port other than 5353 (section 6.7), and one that asks
  for it (5.4), to the asker alone. Such a question gets no answer, or
  the one everybody hears. The systems' own finders ask from 5353 and
  hear it; a tool such as `dig` hears nothing.
- **Only a question from the server's own subnet, and from port 5353**,
  is read at all.
- **At most once a second on each network**, however often it is asked:
  one answer serves everybody who asked in the meantime. Only a name
  another is trying to take is defended sooner, four times a second at
  the most.
- An answer waits 20 to 120 ms, at random, so that several servers do
  not all speak at once; an asker that says it knows the server already
  gets none.

## What is read

Each packet by one file (`internal/adapters/announce/message.go`),
9,000 bytes of it at the most. Every length is held to the packet
before it is used. A name is at most 255 bytes, and may point only to an
earlier place than the one it is read from, so that nothing goes round.
Nothing is made by a count the packet gives. A packet that is wrong
anywhere is passed over whole. Nothing that was read is told to anybody,
written into the log or kept.

## The name is tried before it is said

- After a random wait of up to a quarter of a second the server asks
  three times, a quarter of a second apart, whether anybody has the
  name. Nobody answers: it is the server's, and is said twice, a second
  apart.
- **Taken**: the next is tried, "Ecran (2)", then "Ecran (3)", on every
  network, for a server has one name. The log says under which it is
  announced.
- **Two that try one name at one moment** compare what they would say;
  the greater has it, and the other waits a second and asks again.
- **Two that meet later** (two networks joined, a cable put back) both
  ask again, and one of them finds the name taken.
- **The server knows its own words when they come back**, as they do
  where a cable and Wi-Fi are one network, by its host, which nobody
  else has.
- **Fifteen names in a row taken** is somebody who takes them all: the
  log says so once, and the server tries again every minute.

The number a name ended with is not kept: at the next start the name
as it was given is tried again.

## The name its owner gives

"This server", on the owner's page, has the name and a form for
another.

- **The form carries the password**, and the act takes no other word
  for it ([owner.md](owner.md)): the name is what every app on the
  network lists the server under, and what the page of a guest's link
  says ([guests.md](guests.md)).
- **One line of at most 56 bytes**, with nothing in it that is not
  drawn. It is kept ([records](../server/records.md)), and is the
  server's name at every start from then on.
- **The network is told at once**: goodbye is said to the old name, so
  that it leaves an app's list, and the new one is tried and said as a
  first name is.
- **Where `ECRAN_NAME` is set, it rules**: the page says so in the
  variable's name and has no form, and a name given there before stays
  kept, unused, until the server is started without it.

A device that is paired stays paired: it knows the server by its
address and its key ([pairing.md](pairing.md)), not by this name.

## Its end

Ending, the server says the same once more, to be forgotten at once,
and leaves an app's list within about a second. A server that loses its
power says nothing: its address is believed for two minutes more, and
its name may stay in a list for up to 75.

**A server that cannot be announced runs on.** A network that cannot
be opened, or that takes nothing the server sends, is begun on again
every ten seconds, as a network that is new: a system may let the
server send only once its person said so, long after the start. The
log has one line a network when it fails and one when it can send, and
no more: what is so now is the page's to say.

## What the owner is told

"This server" says how the server stands at the moment the page is
asked for, not how it stood when it started:

- **Found**, and under which name: the one it was given, or that with
  a number where another server has it.
- **Not found, and why**, a network at a time:
  - **the system does not let it**: what it sent was refused in the
    way a system refuses a program it keeps off the network. macOS
    answers so until its person allows the local network to the
    server, and the page says where that is allowed; on Linux a
    firewall that drops what the machine sends answers so;
  - anything else, for which the page points at the log;
  - its name is still being tried, for a second or two after a start
    or a new name, and the page asks again by itself.
- **No network of a home's**, every name taken, announcing switched
  off (`ECRAN_ANNOUNCE=off`), or a server that listens on its own
  machine alone: each said as that.
- **The addresses to give an app by hand**, wherever it is not found:
  the machine's on each of its home's networks, with the port.

The home page says only that devices do not find the server, and leads
there. All of it is the owner's alone, at home alone
([outside.md](outside.md)): the machine's addresses and its networks'
names are told to no one else.

## What stays open, and is said

- **That the server sent is not that it was heard.** A firewall that
  drops in silence, or a Wi-Fi that keeps its devices apart, leaves the
  page saying that the server is announced while no app lists it.
- **A system's refusal is known by one answer of the system's.** macOS
  gives the same answer for a network that leads nowhere as for one its
  person has not allowed; the page then names a setting that may not
  be the cause. On Linux the answer is the one its firewall is known
  to give, and was not run. On Windows no such answer is known, and a
  failure there is said as a failure: there the firewall is told of
  the server before it first listens, by what installs it
  ([on-windows.md](on-windows.md), "The firewall").

- **Anybody on the network can announce a server, under any name.** The
  list is a help to find an address and proves nothing. What proves a
  server is the pairing: one whose owner did not type the code the
  device shows cannot answer it ([pairing.md](pairing.md)).
- **Anybody on the network can have the server take another name, or
  none**, by saying that the name is theirs. A paired app knows its
  server by its address and its key, not by this name.
- **Whoever is on the network sees that there is a server of Ecran's**,
  and at which address; they could as well try every address.
  `ECRAN_ANNOUNCE=off` ends it, and the address is then typed.
- **IPv4 alone.** On a network with no IPv4 address the address is
  typed.
- **A container's own network is no home's**: multicast does not leave
  it ([running](../server/running.md), "Being found"). A container of
  the server is run on the machine's network
  ([on-linux.md](on-linux.md)).
- **A machine that runs containers has their networks as well**, and
  the server, which runs on that machine, cannot tell them from the
  home's: it is announced on each, and a first start names its address
  on each.
