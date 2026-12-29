# prize-winners

A file plugin of the project's own
([what a file plugin is](../../docs/spec/file-plugins.md)). It gives a
server four rows for a device's first screen, each a prize's winning
films, the newest first:

| Row | Its id |
|---|---|
| Best Picture winners | `prize-winners/best-picture` |
| Palme d'Or winners | `prize-winners/palme-d-or` |
| Golden Bear winners | `prize-winners/golden-bear` |
| Golden Lion winners | `prize-winners/golden-lion` |

A row holds at most 100 films. A film is named by its IMDb id, with its
name and the year it came out where the list has them. What a device
draws of a film, and whether there is anything to play of it, is the
server's and the app's: this file gives ids and nothing else.

## Adding it

Paste [prize-winners.js](prize-winners.js), whole, at the server's page
("Plugins", "Add a file plugin"), as
[the guide](../../docs/server/running.md#add-a-file-plugin) says for any
file. The approval names two sites. "Take out" ends it.

It is also the file that works in the text an assistant is given to
write a file plugin from, which the same page shows: a test holds the
two equal.

## Who is asked, and what they see

**Wikidata's query service**, which the Wikimedia Foundation runs, and
nobody else. It answers at two names, and the file's head names both:

| | |
|---|---|
| `query-next.wikidata.org` | asked first |
| `query.wikidata.org` | asked where the first did not answer with a list |

The service is being moved to another engine, and each name answers from
one of the two. Which name stays is Wikimedia's to say; a file approved
for both goes on working with either. Wikidata's own pages on the query
service say what is planned.

What the service sees of a home that runs this file:

- **The address the home reaches the internet from**, as every site
  does.
- **`Ecran-plugin/1 (https://ecran.live)`** as what asks: the same from
  every home, and never the server's own version.
- **One question**, the same from every home and on every day: the
  films that hold one of the four prizes, with their IMDb ids. It is in
  the address, since the server sends a `GET` and nothing else.
- **When**: half a minute after the server starts, and every six hours
  after an answer. After a failure, a quarter of an hour later, then
  twice as long each time, up to six hours.

It sees nothing of who runs the server, of a device, or of what anybody
watches: the file is told the day and nothing else, and the day is not
sent on. No key, no account and no cookie is sent; the server keeps
none.

**What comes back** is a list of some 340 lines, a film of a prize
each. The server hands the file at most 2 MiB of it; the rows the file
makes of it are held in memory until it is asked again.

## The data, and its rules

- **What Wikidata holds is in the public domain** (CC0): nothing is
  asked of whoever shows it. The rows are as right as Wikidata is on the
  day: a winner it does not record as one is not in its row.
- **Wikimedia asks whoever queries it to say who they are**, with a way
  to reach them, and may refuse a client that does not. The server says
  the line above for every file plugin of every home, so a site that
  refuses that name refuses them all.
- **The prizes' names are their owners'.** The rows use them to say
  what the lists are. The project has nothing to do with the academy or
  the festivals that give them, and none of them has looked at this
  file.

## What the file minds

Six things go wrong in a query that looks right, and the file's own
comments say how it meets each:

- A prize is recorded on the people who were handed it as well as on the
  film, and the property that holds an IMDb id holds a person's as
  readily: only an id that begins with `tt` is taken.
- A film has a release date for every country, and comes back once for
  each: the lines are grouped by film, with the earliest year.
- The name of a film that is called the same in every language stands
  under the language `mul`, and not under `en`: both are asked for.
- The year a prize was given is missing from some entries: such a film
  is ordered by the year it came out.
- A film is not always recorded as "a film", but as an animated one or
  a documentary: the class is not asked for.
- A prize will have more than 100 winners one day: the file keeps the
  newest 100, since a row takes no more.

Where neither name answers with a list, the file fails and says what
each said. The server then goes on showing what the file last answered,
and asks again later.

## How it is held

The server's tests read this file out of the repository: its head is
read as any pasted file's, it is run in a box against a made-up answer
in the service's own form (each way the first name can fail, both
failing, a prize with more winners than a row takes), and its text is
held equal to the brief's. No test asks Wikidata.
