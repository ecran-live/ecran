# What the server asks TMDB

Once its owner gave it a key, the server asks TMDB (The Movie Database)
what a film or a series is, for its pictures, for the lists an app
browses, and for what an app's search finds. It is the second
thing a server asks anybody on the internet by itself, and it asks only
then: a server with no key, or started with `ECRAN_CATALOGUE=off`, asks
TMDB nothing. This page is what is sent, to whom, and what they see of
a home. Why it is built so is in
[catalogue.md](../spec/catalogue.md).

**The key is the owner's own, from TMDB, under TMDB's terms**
(<https://www.themoviedb.org/api-terms-of-use>), which are between the
owner and TMDB. They allow a use that is not commercial. This project
ships no key, and none is in the repository.

This product uses TMDB and the TMDB APIs but is not endorsed, certified,
or otherwise approved by TMDB.

## What is asked, and when

Of `api.themoviedb.org`, with the key:

| | |
|---|---|
| `GET /3/configuration` | Once, when a key is given at the page: whether TMDB takes it |
| `GET /3/find/<IMDb id>?external_source=imdb_id` | What TMDB knows a title as, the first time a device shows it |
| `GET /3/movie/<TMDB's number>` or `/3/tv/<number>`, with `language`, `append_to_response=credits,images` and `include_image_language` | A title's words, when a device opens its page; again when a device shows it a day later. **Also of the films and series a profile played last**, when a device asks what there is to go on with or what was watched, where the copy has not their words or has had them a day |
| `GET /3/tv/<number>/season/<season>`, with `language` | A series' episodes, a season an ask |
| `GET /3/trending/movie/week`, `/3/trending/tv/week`, `/3/movie/popular`, `/3/tv/popular`, `/3/movie/top_rated`, `/3/tv/top_rated`, with `language` | A shelf of an app's page, the first time a device shows it; again when a device shows it a day later |
| `GET /3/discover/movie` or `/3/discover/tv`, with `language`, `include_adult=false`, `sort_by`, and of `primary_release_year` or `first_air_date_year`, `with_genres`, `with_origin_country=JP`, `vote_count.gte` what the shelf is of | A shelf of what is new this year, of one genre, or of anime; as often |
| `GET /3/genre/movie/list` or `/3/genre/tv/list`, with `language=en` | TMDB's numbers for its genres, each time a shelf of a genre or of anime is asked for |
| `GET /3/movie/<number>/external_ids` or `/3/tv/<number>/external_ids` | The IMDb id of a title of a list or of a search, once a title: TMDB lists a title by its own number, and everything a server keeps is by IMDb's id |
| `GET /3/search/movie` and `/3/search/tv`, with `language`, `include_adult=false` and `query` | **What somebody typed into an app's search**, once the typing rests; not again for the same letters within an hour |

Of `image.tmdb.org`, without the key:

| | |
|---|---|
| `GET /t/p/<size>/<a file's name>` | A picture, the first time a device shows it; again 90 days later |

A device's asking makes the server ask TMDB only for what the server
has no copy of. Six asks are under way at once, at the most, for all
the devices together; after TMDB failed, it is left alone for a minute.

## What is sent

| | |
|---|---|
| `Authorization` | `Bearer <the owner's key>`, to `api.themoviedb.org` alone |
| `User-Agent` | `Ecran-server (https://ecran.live)`: that an Ecran server asks. TMDB's terms ask that whoever asks does not conceal what it is |
| `Accept` | `application/json, */*;q=0.1`, as every fetch of the server's says |
| The address | The id of the title that is shown, and the language of the app that shows it; of a shelf, what it is of; **of a search, what was typed** |

And nothing else: no version of the server, no name or id of the server
or of a device, nothing of a profile or a guest, no cookie, nothing of
what was played or for how long. A connection is made for each ask and
closed after it; no redirect is followed, so the key is sent to no
second host.

## What TMDB sees

**The address the home asks from, the key, and which titles are looked
at there, in which language, and when.** A title is asked about when a
device is about to show it: on a row, in a search, on its own page. So
TMDB can tell what the people of a home browse, though not which of
them, on which device, or what they went on to play. The key names the
owner's account at TMDB.

**The titles somebody played last are asked about again**, by their
ids, when a device asks what there is to go on with or what was
watched, and the server's copy of their words has stood a day: a series'
new episode is learnt so. TMDB was asked about each when it was looked
at; it sees the id anew, and still no word of a play, of where it
stopped, or of whose it is.

**And what the people of a home type into a search**, as they type it:
each time the typing rests for a moment, the letters typed so far are
sent. It is the one thing TMDB is told in words. The server holds a
search's answer in its memory for an hour and writes neither the words
nor the answer anywhere: not to its records, not to its log, and no page
of its owner's says what anybody typed.

Which shelves a home's apps show says little of the home: they are the
same lists for everybody who asks in that language.

The pictures' host sees the same address and which pictures are
fetched, without the key.

## What is kept, and for how long

In the folder `catalogue` inside the records' folder
([records.md](records.md)): a title's words and a shelf's titles, each
asked anew after a day; a title's pictures; the IMDb id of each title of
a list; nothing longer than 90 days from the day it was fetched, and
2 GB at the most. What a search found is not kept there: it is held in
memory for an hour. TMDB's terms allow six months. Taking the key out at
the page throws all of it away.

## Switching it off

`ECRAN_CATALOGUE=off`, or no key: the server asks TMDB nothing. It then
says of a film or a series in its own folders the name and the year read
from the files' names, and of a series the episodes there are files of,
which play in their order; an app shows those without pictures. It has
no shelves and no search to give, and says nothing of a series that only
a plugin has.
