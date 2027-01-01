// The app's own words for what a server has: a title, a row of the
// server's own, a shelf of its catalogue, and what a title's page says.
// Nothing here knows how a server writes any of it.

/// A film or a series. An episode is never a title of a row or a shelf.
enum TitleKind {
  film('movie'),
  series('series');

  const TitleKind(this.word);

  /// The contract's word for it.
  final String word;
}

/// Which pictures a server says there are of a title.
enum Picture { poster, wide, logo }

/// A title as a row or a shelf names it: IMDb's id and its kind, and what
/// the server said with them. A row may say the id alone.
class ListedTitle {
  const ListedTitle({
    required this.id,
    required this.kind,
    this.name,
    this.year,
    this.here,
    this.words,
    this.rating,
    this.pictures = const {},
  });

  /// IMDb's id, `tt` and digits.
  final String id;
  final TitleKind kind;
  final String? name;
  final int? year;

  /// A row's word that the server has something of it to play: false
  /// where it says it has nothing, null where it does not say.
  final bool? here;

  /// What it is about, in the language that was asked for.
  final String? words;

  /// The catalogue's rating, out of ten, where enough people voted.
  final double? rating;
  final Set<Picture> pictures;
}

/// A row of the server's own: its collection's, or one a plugin brings.
class ServerRow {
  const ServerRow({required this.id, required this.name, required this.titles});

  /// `collection/new`, `media/out-of-copyright`: whose it is, then which.
  final String id;

  /// The name its plugin gives it. The collection's row is named by the
  /// app, in the language it speaks.
  final String name;
  final List<ListedTitle> titles;

  /// Whether it is the row of the server's own folders.
  bool get isTheCollections => id.startsWith('collection/');
}

/// The rows a server has for the first page.
class ServerRows {
  const ServerRows({required this.rows, required this.partial});
  final List<ServerRow> rows;

  /// True where a plugin did not answer: a row that is absent is then not
  /// taken away.
  final bool partial;
}

/// The pages a server names shelves for.
enum ShelfPage {
  home('home'),
  series('series'),
  films('movies'),
  anime('anime');

  const ShelfPage(this.word);
  final String word;
}

/// A shelf as the server names it for a page: its own word for it, which
/// nothing is read from, and what it is, which an app words.
class NamedShelf {
  const NamedShelf({required this.id, required this.kind, required this.order, this.genre, this.anime = false, this.year});
  final String id;
  final TitleKind kind;

  /// `popular`, `top-rated`, `new`, `trending`; a word the app does not
  /// know leaves the shelf out.
  final String order;

  /// The server's word for a genre, `science-fiction`.
  final String? genre;
  final bool anime;
  final int? year;
}

/// The genres a shelf may be of, by the server's own words for them. Two
/// are a series' alone, as the catalogue files a series. A shelf of a
/// genre that is not here has no words in the app, and is left out.
enum Genre {
  action('action'),
  adventure('adventure'),
  animation('animation'),
  comedy('comedy'),
  crime('crime'),
  documentary('documentary'),
  drama('drama'),
  family('family'),
  horror('horror'),
  mystery('mystery'),
  romance('romance'),
  scienceFiction('science-fiction'),
  thriller('thriller'),
  actionAndAdventure('action-adventure'),
  sciFiAndFantasy('scifi-fantasy');

  const Genre(this.word);
  final String word;

  static Genre? of(String word) {
    for (final genre in values) {
      if (genre.word == word) return genre;
    }
    return null;
  }
}

/// A shelf's titles.
class Shelf {
  const Shelf({required this.id, required this.titles});
  final String id;
  final List<ListedTitle> titles;
}

/// An episode, as a title's page lists it.
class Episode {
  const Episode({required this.number, required this.hasPicture, this.name, this.words, this.aired, this.minutes});
  final int number;
  final bool hasPicture;
  final String? name;
  final String? words;

  /// The day it was first shown, `2026-03-14`.
  final String? aired;
  final int? minutes;
}

class Season {
  const Season({required this.number, required this.episodes});

  /// Nought is what stands outside the seasons.
  final int number;
  final List<Episode> episodes;
}

/// What a server says of one title.
class TitleDetail {
  const TitleDetail({
    required this.title,
    this.until,
    this.minutes,
    this.genres = const [],
    this.cast = const [],
    this.directors = const [],
    this.writers = const [],
    this.released,
    this.countries = const [],
    this.seasons = const [],
  });

  /// Its name is always said.
  final ListedTitle title;

  /// The year a series ended.
  final int? until;
  final int? minutes;
  final List<String> genres;
  final List<String> cast;
  final List<String> directors;
  final List<String> writers;
  final String? released;
  final List<String> countries;
  final List<Season> seasons;
}
