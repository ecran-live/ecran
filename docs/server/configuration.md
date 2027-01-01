# The server's configuration

Everything the server is told comes in environment variables, read
once when it starts, by one file (`cmd/ecran-server/config.go`). It
has no configuration file and no flags. (The app that starts the
server on a Mac sets `ECRAN_DATA_DIR` and nothing else of these, and
so does the one on Windows: there the server is told its folders and
its name at its page, and nothing gives it another variable
([on-a-mac.md](../spec/on-a-mac.md),
[on-windows.md](../spec/on-windows.md); what such a server then does
not do is in [installing.md](installing.md)). The package's service on Linux, and
the image of a container, set `ECRAN_DATA_DIR` alone as well; another
variable is given in a file of the service's owner, or in the
container's own, [on-linux.md](../spec/on-linux.md).)

| Variable | Default | What it is |
|---|---|---|
| `ECRAN_DATA_DIR` | none: the server does not start without it | The folder the server keeps its records in. It must be there already: the server does not make it ([running.md](running.md), "Start it"). |
| `ECRAN_LISTEN` | `:32726` | The address and port to listen on, as `address:port`. With no address, every address of the machine; `127.0.0.1:32726` for the machine alone, as behind a proxy on the same machine. |
| `ECRAN_ANNOUNCE` | on | `off`, the one word it takes, and the server is not announced on the home's network: its address is then typed on a device ([finding.md](../spec/finding.md)). |
| `ECRAN_NAME` | none: the name its owner gave it at the page, or `Ecran` | What the server is called in an app's list of the servers on the network: one line of at most 56 bytes, as in `Ecran upstairs`. Where another server has the name, a number is put after it: `Ecran (2)`. The page a guest's link opens says it too. **Where it is set, it rules**: the owner's page gives no name and says so, and one given there before is kept and not used ([finding.md](../spec/finding.md)). |
| `ECRAN_PLUGINS` | none | The service plugins, each as its name, `=` and its address, a comma between two, in the order their answers come in: `media=http://127.0.0.1:32727,lists=http://lists:7000`. A name is 2 to 32 small letters, digits and dashes, beginning with a letter. An address is `http://`, a host and a port: on this machine or a network that is the home's or a container's ([plugins.md](../spec/plugins.md)). At most 16. The owner turns each on at the page. |
| `ECRAN_PLUGIN_KEYS` | none: needed when `ECRAN_PLUGINS` is set | The folder of the plugins' keys: the key of the plugin named `media` is the file `media` in it, one line of 32 visible characters or more. Read when the server starts. |
| `ECRAN_COLLECTION` | none: the folders its owner named at the page | The collection's folders, whole paths with the system's separator of paths between two (`:`, `;` on Windows), in the order their files come in: `/srv/films:/srv/series`. At most 16. A folder need not be there when the server starts: a drive may be mounted later. The server only reads them. **Where it is set, it rules**: the owner's page names no folder and says so, and those named there before are kept and not read ([collection.md](../spec/collection.md)). |
| `ECRAN_COLLECTION_EVERY_S` | `3600` | How often the collection's folders are read, in seconds, from 60 to a week's; `off` for only at the start and at the owner's word. |
| `ECRAN_FILE_PLUGINS` | on | `off`, the one word it takes, and the server takes no file plugin: no page takes one, none is asked and none's rows are shown. What was kept before stays in the records, is listed, and can be taken out ([file-plugins.md](../spec/file-plugins.md)). |
| `ECRAN_UPDATES` | on | `off`, the one word it takes, and the server does not ask the update feed whether a newer version of it is out: it then asks the feed nothing, and its page says so and has nothing to choose. **Where it is set, it rules**: what its owner chose there before (what to be told of, and the channel) is kept and not used. Unset, the owner chooses at the page "This server", and may choose to hear nothing there. A server built from the repository, which is no release, asks nobody either way ([the-update-feed.md](the-update-feed.md), [releases.md](../spec/releases.md)). |
| `ECRAN_INSTALLED_BY` | nothing installs a newer version | **Said by the app that starts the server, and by nobody at a terminal.** Three words. `setup`, on Windows alone: a release's setup installs a newer version on this machine. `image`, on a Mac alone: the app in a release's image puts itself in the place of the one that runs. With either, the server fetches that file of the version its owner is told of from the update feed, holds it to the project's signed list and keeps it in the records' folder for the app to install. `hand`, on a Mac alone: the app cannot replace itself where it is, so the server fetches nothing and its page says that a newer version is installed by hand there. Set where no such file is installed (another system, another word) the server does not start. Set by hand, the server fetches a file that nothing installs ([releases.md](../spec/releases.md), "A newer version, fetched"; [on-windows.md](../spec/on-windows.md); [on-a-mac.md](../spec/on-a-mac.md)). |
| `ECRAN_CATALOGUE` | on | `off`, the one word it takes, and the server asks its catalogue's source, TMDB, nothing: it then says of a title in its own folders the name and the year read from its files' names, and of a series the episodes there are files of, an app shows those without pictures, and the page "Catalogue" has no form for a key. Left on, the server asks TMDB only once its owner gave it a key at that page; no variable carries a key ([tmdb.md](tmdb.md), [catalogue.md](../spec/catalogue.md)). |
| `ECRAN_ORIGINS` | none | The names the server is reached by, each with its scheme, a comma between two: `https://ecran.example.com,http://nas.example.net:32726`. A request whose `Host` is neither an address, `localhost`, nor one of these is refused. A name written with `https://` also tells the server that a request under it came over HTTPS, through a proxy that holds the certificate: it needs `ECRAN_PROXY`, and under it the server answers that proxy alone. Write a port only when the address people type has one. A guest's link is made under the names with `https://`, and without one none is made ([guests.md](../spec/guests.md)). |
| `ECRAN_PROXY` | none: needed when `ECRAN_ORIGINS` has a name with `https://` | Where the proxy in front of the server connects from: addresses or networks, a comma between two, as in `127.0.0.1` for a proxy on the same machine, or `172.18.0.0/16` for one in a container's network. Never every address. Of where a request came from, the server believes what comes from there and nobody else ([outside.md](../spec/outside.md)). |
| `ECRAN_OWNER_FROM` | none: the home's network alone | From where, beside the home's network, the owner's pages are answered: networks, a comma between two, as in `100.64.0.0/10` for a tailnet; or the word `anywhere`. The home's network is this machine, the private addresses and a link's own ([outside.md](../spec/outside.md)). |
| `ECRAN_PLAIN_PAGES` | none: the owner's pages in plain HTTP to the server's own machine alone | `home`, the one word it takes: the owner's pages are answered in plain HTTP to another machine too, wherever they are answered at all (the home's network, and what `ECRAN_OWNER_FROM` names). Whoever listens on that network then reads the owner's password as it is typed, the sign-in, and everything on the pages; each page says so. Without it a browser on another machine is shown the ways in that are encrypted: Ecran on a Mac, an iPhone or an iPad, the server's own machine, a name with a certificate ([encryption.md](../spec/encryption.md)). For a home that has none of the three. |
| `HOME`, on Windows `USERPROFILE` | the system's own | The home of the account the server runs as, which the system sets and the server only reads: the owner's list of the machine's folders begins there ([collection.md](../spec/collection.md)). Where it is not set, is no whole path, or names a folder that is not there (as for the account of the package's service on Linux, and in the project's image of a container), the list begins at the drives and the machine's root. |

A variable that is set and cannot be read (an origin without its
scheme, a name with `https://` and no proxy named, a proxy at every
address, a plugin at an address elsewhere, a plugin whose key's file is
not there or too short, a folder that is not a whole path, a name of
two lines, a switch that says anything but `off`) is a refusal to start, with the variable's name and what is
wrong with it.

## What is not a setting

These are the same on every server, so that what the docs say of one
is true of all:

| What | Value | Why |
|---|---|---|
| The first start's word is taken for | 10 minutes, 10 wrong tries | [first-start.md](../spec/first-start.md) |
| A new password has | 12 characters or more, 1024 bytes at the most | [owner.md](../spec/owner.md) |
| The wait after a wrong password | 1 second, doubling, 1 minute at the most; counted apart for the home and for everywhere else | [owner.md](../spec/owner.md) |
| A typed code answers | 4 askers, 2 of them at the most elsewhere than on the network it was typed from, one to a network | [pairing.md](../spec/pairing.md) |
| A sign-in lasts | 30 days, or 7 unused; 16 at once | [owner.md](../spec/owner.md) |
| The password counts as just given for | 10 minutes | [owner.md](../spec/owner.md) |
| A request's head may take | 5 seconds, 16 KiB | [requests.md](../spec/requests.md) |
| A device is spoken to | over TLS 1.3, on the same port | [encryption.md](../spec/encryption.md) |
| A form may be | 16 KiB; the form a file plugin's text arrives in, 1.5 MiB more | [requests.md](../spec/requests.md) |
| A plugin is given | 50 s for versions, 15 s for rows, 10 s for skip and started, 5 s to say what it is; 2 s to connect | [plugins.md](../spec/plugins.md) |
| A plugin's answer is at most | 1 MiB (16 KiB for skip and what it is); 100 versions; 20 rows of 100 titles | [plugins.md](../spec/plugins.md) |
| Questions to one plugin at once | 16 | [plugins.md](../spec/plugins.md) |
| A version's reference stands for | a day | [asking.md](../spec/asking.md) |
| A play's head is waited for | a minute | [play.md](../spec/play.md) |
| A play's bytes may stop, on either side | a minute; no end while they flow | [play.md](../spec/play.md) |
| Plays at once | two versions a device, eight connections a version | [play.md](../spec/play.md) |
| A folder of the collection is read to | 16 folders deep, 200,000 files, 2,000,000 entries | [collection.md](../spec/collection.md) |
| An NFO file is read to | 64 KiB, 32 elements deep | [collection.md](../spec/collection.md) |
| The server speaks on a network | once a second at the most, to its own subnet; four times where its name is being taken | [finding.md](../spec/finding.md) |
| Its networks are looked at | every 10 seconds | [finding.md](../spec/finding.md) |
| A file's first bytes that say what it is | 4 KiB | [collection.md](../spec/collection.md) |
| Ids the owner types | 2,000 | [collection.md](../spec/collection.md) |
| A file plugin's box has | 64 MiB of memory; a minute for one ask, and five seconds more before it is killed; four boxes at once | [file-plugins.md](../spec/file-plugins.md) |
| A file plugin gets, in one ask | 8 fetches, each address 8 KiB at the most, each answer cut at 2 MiB; an answer of its own of 1 MiB | [file-plugins.md](../spec/file-plugins.md) |
| File plugins | 8 kept, each a text of 256 KiB at the most, for 4 hosts at the most | [file-plugins.md](../spec/file-plugins.md) |
| A fetch for a file plugin | `https://` and port 443 alone, 20 seconds, a head of 16 KiB | [file-plugins.md](../spec/file-plugins.md) |
| A file plugin is asked | at its owner's word; half a minute after each start; six hours after an answer; a quarter of an hour after a failure, then twice as long each time, up to six hours | [file-plugins.md](../spec/file-plugins.md) |
