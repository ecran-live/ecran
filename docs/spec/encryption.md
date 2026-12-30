# A device speaks encrypted

How what a paired device and the server say to each other is kept from
whoever else is on the network, and how the device knows that it is the
server that answers.

## What is feared

- **Somebody on the home's network listens**: a guest's laptop, a
  television, a plug. A device's credential lists and plays for as long
  as the device is paired, and a play's address plays that version for a
  day.
- **Somebody answers in the server's place**, at its address or under
  its name, to be sent the credential.
- **A device is brought back to plain HTTP** by whoever is in between,
  or by what is announced on the network.
- **The owner signs in from a browser on another machine of the home**:
  the password, the sign-in itself and everything typed into the
  server's pages cross the network as they are.

## One port, two ways

```
 the port 32726
   a browser on the       plain HTTP   the owner's pages: nothing crosses a
   server's own machine                network
   a browser elsewhere    plain HTTP   one page that says the ways in
   a device, unpaired     plain HTTP   what the server is; the pairing; a first start from an app
   a device, paired       TLS          everything else
   the operator's proxy   plain HTTP   as it passes on what came over HTTPS,
                                       from the address the operator named
```

The server tells the two apart by a connection's first byte: every TLS
connection begins with the same one, and no HTTP request does. So there
is one address to keep and one port to let through a firewall. A
connection that says nothing is waited for beside the others, for as
long as a request's head is, and holds up nobody.

**TLS 1.3 alone, and HTTP/1.1 inside it.** Nothing older is taken: both
ends are Ecran's own.

## The key is what is held to

When a device is paired it is handed the server's public key, inside the
session that only the two who hold the code share
([pairing.md](pairing.md)). From then on the device looks at the key of
whoever answers, at every connection, before it sends a byte, and sends
nothing to another.

**The certificate is the key's carrier and no more.** The server makes it
for itself, from its own key, at each start. Nobody vouches for it, it
names no address, and its days have no end. A device compares the key and
reads nothing else in it, so a new address of the server's, or a clock
that is wrong, ends nothing.

**Every connection shows the key.** The server hands out nothing that
lets a later connection spare it (a session's ticket): a device would
otherwise take the second connection at its word.

**A server that has paired nobody has no key yet.** It shows one that is
nobody's, made for that start and kept nowhere. A server that was set up
anew, its records gone, is then seen by its old devices as what it is,
another server, and not as one that is down.

## Plain HTTP is refused to a device

Every route that carries a device's credential, and a play, whose address
carries a version's reference, is answered over plain HTTP with `403` and
the word `not-encrypted`. The credential is not looked up.

By then it has crossed the network once. The refusal is there for who
writes an app: one that forgets to encrypt fails at its first request, and
does not go on for years.

**Through the operator's own proxy** a request comes over plain HTTP under
a name the operator gave with `https://` in `ECRAN_ORIGINS`, from the
address the operator named in `ECRAN_PROXY`, and is answered as one that
came over HTTPS. No header that says so is believed, and **the same name
said by anybody else is refused**, a device's route before its credential
is looked at ([outside.md](outside.md)).

What stays on plain HTTP opens nothing: what the server is
(`GET /v1/server`), the two steps of a pairing, which give a listener
nothing by their own making, and a first start from an app, which is the
same two steps over the first start's word and, before them, what the
server's page says of its owner to anybody at home
([first-start.md](first-start.md), "From an app").

## Plain HTTP is refused to a browser on another machine

**The owner's pages are answered in plain HTTP to the server's own
machine alone.** There nothing crosses a network. A browser on any other
machine that asks for one of them in plain HTTP is answered `403` and
one page, the same whatever it asked for:

- **It says the ways in that are encrypted**: Ecran on a Mac, an iPhone
  or an iPad, which shows the server's pages held to the key ("What an
  app does", below); a browser on the server's own machine, at
  `http://localhost:` and the server's port; and the server's name,
  where its operator gave it one with a certificate.
- **It says nothing of the server**: not whether it has an owner, not
  what it is called, not which name it has, not its version. It is the
  same on every server but for the port.
- **Nothing the request carried is read.** No cookie is looked up, no
  password is tried, no word of a first start is counted, and nothing
  is signed in or out. By then it has crossed the network once, as a
  device's credential has: the refusal is there so that it is not typed
  there again, and so that no browser is handed a sign-in to send in
  the clear with every page.

**The server's own machine is the loopback and nothing else**: no other
machine's connection comes from it. A browser on that machine that opens
the machine's address on the home's network is another caller to the
server, and is shown the same page, which names `localhost`. What the
operator's proxy passed on is on the machine only where the proxy
connected from the loopback itself: a loopback that a proxy on another
machine wrote is that machine's own, and the request crossed a network
to come here ([outside.md](outside.md)).

What is the pages' own and opens nothing stays as it was: the style
sheet. A guest's link was taken over HTTPS alone already
([guests.md](guests.md)).

### The operator may let them through

A home with no Ecran app that shows a page, and no name with a
certificate, has the server's own machine and nothing else. For it,
whoever runs the server may set `ECRAN_PLAIN_PAGES=home`
([configuration](../server/configuration.md)): the owner's pages are
then answered in plain HTTP wherever they are answered at all, the
home's network and what `ECRAN_OWNER_FROM` names
([outside.md](outside.md)).

**Every page that then crosses a network in plain HTTP says so**, above
everything else on it: that it came unencrypted, that what is typed
into it will, and where nothing is sent so. A page that did not cross
one (on the machine itself, over the server's own TLS, through the
proxy under a name with `https://`) does not say it. A server told
another word than `home` does not start.

## What an app does

- **An address of the home's is held to the key; a name with a
  certificate is not.** Outside the home a server is reached by a name,
  through the operator's proxy, whose certificate the system looks at.
  (An app of Apple's cannot do otherwise: the system refuses a
  certificate nobody vouches for at a name of the internet's, whatever
  the app says of it.)
- **It never goes back to plain HTTP**, whatever is announced and
  whatever fails. An announcement says an address and a port, and has no
  way to say how they are spoken to ([finding.md](finding.md)).
- **It follows no redirect** of a server it holds to a key.
- **Another server at the address is said to whoever is watching**, and
  nothing is forgotten: it may be another network's, and pass.
- **It shows the owner's pages encrypted, where it can show a page.**
  The apps for a Mac, an iPhone and an iPad open the server's own pages
  in the system's web view, over this same TLS and held to this same
  key: the owner's password and sign-in then cross the home's network
  encrypted, to nobody but the server. The server does nothing for it
  that it does not do for a browser: over its own TLS it answers its
  pages as over plain HTTP, and names the sign-in so that it is sent
  encrypted alone. What the web view is held to is the app's
  ([the Mac's app](../../apps/client/mac/README.md), "The server's own
  pages"): only `https://` at the paired address, never plain HTTP, a
  store of its own for each server's sign-in, and no script.
- **It makes a server with no owner somebody's with nothing in the
  clear, where it can show a page.** The server's word is typed into
  the app and proved, never sent; the proof that holds hands the app
  the server's key, and the page where the owner's password is chosen
  is opened over TLS held to that key, the word in its address
  ([first-start.md](first-start.md), "From an app"). The app reads no
  password, and keeps the word nowhere.

## What stays open, and is said

- **A browser on another machine has no way in that asks nobody.** A
  browser holds to no key: at the server's own TLS it would show a
  page-wide warning of a certificate nobody vouches for, and teach its
  reader to press on, so no page of the server's points there. What is
  left to it is a name with a certificate, by a proxy
  ([running](../server/running.md)), or the server's own machine reached
  through SSH ([installing](../server/installing.md)).
- **Where the operator let the pages through** (`ECRAN_PLAIN_PAGES`),
  whoever listens on the home's network while the owner is at them reads
  the password, the sign-in, a pairing's code as it is typed, the
  catalogue's key as it is pasted, a guest's link as it is shown, and
  every page. The pages say so; they cannot keep anybody from it.
- **A browser that passed the warning is answered**: the server's own
  TLS is one door, and the server cannot tell an app that holds to its
  key from a browser that holds to none.
- **What was typed before the refusal has crossed the network.** A form
  sent in plain HTTP from another machine is not read, and whoever
  listened read it.
- **What a device is told is hidden, and that it is told is not**: whoever
  listens sees how much goes to which device, and when.
- **Whoever reads the records has the key**, and can be this server to
  its devices ([records](../server/records.md)).
- **A television whose app is a web page** holds to no key either, as a
  browser does not: it needs the name with a certificate.
