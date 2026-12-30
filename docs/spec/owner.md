# The owner

The server has one account: its owner, made at the
[first start](first-start.md). This page is how the owner is known,
and what a sign-in is.

## The password

- **Chosen by the owner**: twelve characters or more, and nothing is
  asked of what they are. 1024 bytes at the most, so that what is
  hashed has an end.
- **Kept as Argon2id's hash of it**, with a salt of its own: 19 MiB of
  memory, two passes, one thread, which are OWASP's numbers. The hash
  carries its parameters, so they can be raised in a later version and
  the hashes kept before still verify.
- **One password is hashed at a time.** Many sign-ins at once take the
  memory of one.
- A kept hash that asks for more than 1 GiB or sixteen passes is
  refused before any memory is given to it.

## Signing in

The owner types the password on the server's page; the server answers
with a cookie.

- **Wrong passwords are counted by the account**, not by the address
  they came from, which an attacker changes at will. After a wrong one
  the next try waits: one second, then two, then four, doubling to one
  minute and no further. While the wait runs a try is refused without
  the password being looked at, and the answer says how long is left
  (`429`, `Retry-After`).
- **Twice: once for the home, once for everywhere else**
  ([outside.md](outside.md)). A wrong password from outside the home
  makes nobody in it wait, and a right one given at home does not let
  whoever is outside off. From outside the page is not answered at all
  unless the operator opened it.
- **One try at a time.** Many passwords sent at once are checked
  against the wait one after another: they are one try, not many.
- **The wait has an end.** A wait that grew without one would let
  anybody who reaches the server keep its owner out for good. At one a
  minute, guessing a password of twelve characters takes longer than
  anybody has. Somebody on the owner's own side of the home's door who
  sends a wrong password every minute can still make the owner wait up
  to a minute, and for as long as they keep at it.
- The right password forgets the count. So does stopping the server.

## A sign-in

- **A token of 256 random bits**, which the server knows only by its
  hash. It is in the cookie and nowhere else: never in an address.
- **The cookie** is `HttpOnly` (no script reads it), `SameSite=Strict`
  (no other site's request carries it) and for the path `/`. Over
  HTTPS it is named `__Host-ecran` and marked `Secure`, which binds it
  to the one host and to HTTPS; over plain HTTP, where a browser
  refuses that name, it is named `ecran`. In plain HTTP it is handed to
  a browser on the server's own machine alone, unless the operator let
  the pages through ([encryption.md](encryption.md), "Plain HTTP is
  refused to a browser on another machine").
- **It ends**: when the owner signs out; thirty days after it was
  made; seven days after it was last used; when the password is
  changed in another sign-in; when the server stops.
- **Sixteen at once.** One more makes room by ending the one unused
  the longest.
- Sign-ins are held in memory and not in the records: the records file
  is then written only when something of the owner's changes.

## The password again, before what widens the server

Some acts change who can reach the server: changing the password,
typing the code that pairs a device ([pairing.md](pairing.md)), letting
a guest in, changing what they see and making their link
([guests.md](guests.md)), turning a plugin on
([plugins.md](plugins.md)), and approving a file plugin. **Such an act is
done only in a sign-in in which the password was given within the last
ten minutes.** A browser left signed in, or a token that was copied,
does not do them.

- Signing in counts as giving the password.
- Later, the page asks for the password again and then goes on to
  where the owner was going. It goes on only to one of the server's
  own pages that ask for it: what the address names otherwise is not
  followed.
- The act checks it too, not only the page that leads to it.
- **Three acts take the password in their own form**, and no other
  word for it: approving a file plugin
  ([file-plugins.md](file-plugins.md)), naming a folder of the
  collection ([collection.md](collection.md)) and giving the server a
  name ([finding.md](finding.md)). A password given a moment before at
  another page does not count there. A wrong one is counted as every
  wrong password is.
- **The list of the machine's folders is shown only so**, in a sign-in
  in which the password was given within the last ten minutes: it
  changes nothing, and shows what is on the server's machine.

## Changing the password

The new password is typed twice and held to the same bounds. Every
other sign-in ends; the one that made the change stays.
