# Devices

What a paired device is to the server, what it holds, and how the
owner takes it back.

## What is feared

A device's credential in other hands: copied from the device, read
off the network, or left on a device that was sold or lost.

## A device

A device is an app that was [paired](pairing.md). The server keeps of
it: the name it gave, the word for what it runs, when it was paired,
the day it was last used, a hash of its secret, and the guest whose it
is, if it is one's ([records](../server/records.md)). At most 64, the
guests' among them.

**A guest's device** is held to what the guest was given, at every use
([guests.md](guests.md)). Everything here is true of it too.

**A device lists and plays what the server has. Of the server's it
changes the profiles of whose it is, where their films and episodes
stand, their lists and what they chose**: the home's people for
a device of the home's own, those under its guest for a guest's
([profiles.md](profiles.md), [places.md](places.md), [list.md](list.md),
[choices.md](choices.md)). Its credential opens the routes behind the
door "a device" ([requests.md](requests.md)) and no other: not the
owner's pages, not the pairing of another device, not its own name. What
it asks about what there is to play is [asking.md](asking.md); a plugin
is told
a mark for it of its own, never its credential or its name
([plugins.md](plugins.md)).

## The credential

- **One a device.** It is made by the server when the device is
  paired, handed over sealed, and never shown again.
- **An id and a secret**: 128 random bits the device is looked up by,
  which are not secret, and 256 that are. Written
  `<id>.<secret>`, each part in base64 with the alphabet that is safe
  in an address.
- **Only the secret's SHA-256 is kept.** Whoever reads the records
  cannot be a device. A fast hash is enough for a secret of 256 random
  bits: there is nothing to guess.
- **Compared in the same time** whatever was sent, and compared too
  where no device has the id, so that the time says nothing of which
  ids there are.
- **Sent in a header**: `Authorization: Bearer <id>.<secret>`.
  **Never in an address**: an address is kept in logs, in a browser's
  history and in what one device tells another. A credential in an
  address, in a cookie or in a form is not read.
- **Encrypted on its way**, to the server whose key the device was
  handed, or under the operator's own certificate. Over plain HTTP it is
  refused ([encryption.md](encryption.md)).
- **Looked up at every use.** The server holds no copy of a device
  apart from its record, so what the owner does to the record is so at
  the device's next request.

A request without a credential, or with one that is no device's, is
answered `401` with the word `not-paired`: the app pairs again.

## Taking a device back

The owner's page lists the devices under whose they are (the owner's,
then each guest's; [pages.md](pages.md)), each with "take back". The
device's record goes, its credential is no device's from its next
request on, and **its plays are cut at once**: every connection of
them ends, and the references it was handed are no device's
([play.md](play.md)). To use the device again it is paired again, and gets
another credential.

Taking back narrows the server, so the password is not asked for
again; a sign-in is.

## The day a device was last used

The server notes the day of a device's last request, by the clock of the
machine it runs on, which is the home's, so that
the owner can tell a device that is used from one that was forgotten.
**The day and no more**: not the hour, not what was asked, not from
where. It is the one thing a device's request leaves in the records,
whatever the request, and a second request of the same day writes
nothing.

**A play is another thing, and is kept of a person**: a line of a
profile's history says which device a film played on, and the moment
([history.md](history.md)). It is beside the records, it is told to the
devices of that profile's people alone, and no page of the owner's
shows it: of a device, the owner's pages still say the day.

## What the owner is told of a play

The owner's first page says which devices play at the moment the page is
asked ([pages.md](pages.md)): the device, whether it is a guest's, and
whether its bytes come from the collection or from which plugin. The
list of devices says of each, at the moment it is asked, that it plays,
and no more.

- **Never what.** The server knows a play by a sealed reference
  ([play.md](play.md)); the page is told the device and the plugin, and
  nothing of the title.
- **Now, and no more.** It is read from the count of plays, which is in
  memory: a play is told while its bytes flow and a moment after, and then
  no longer. Nothing of it is kept, so the page cannot say what played
  before; the day of a device's last use, above, is still all the records
  hold **of a device**. Where a film stands is kept of a profile, and
  names no device ([places.md](places.md)); a profile's history names
  the device of each play by its id, and the page reads none of it
  ([history.md](history.md)).
- **To the signed-in owner alone**, by the act itself.

So an owner who asks for either page again and again learns the hours a
device plays, their guests' among them, and not from the records: that is
the server telling its owner who is using it now, and it is said here.

## What stays open, and is said

- **Whoever holds the device holds its credential.** Taking the device
  back is what the owner does about a device that is gone.
- **A device's name is the device's own word.** The page shows it as
  text and it decides nothing.
