import '../../domain/titles.dart';

/// Whether a row holds series or films.
enum HeadingKind { series, films }

/// A row of a browse page, by what is in it: its heading is the
/// phrasebook's to word.
sealed class ShelfHeading {
  const ShelfHeading();
}

/// On the home page, which mixes the two kinds: "Popular series".
final class PopularOf extends ShelfHeading {
  const PopularOf(this.kind);
  final HeadingKind kind;
}

final class NewOf extends ShelfHeading {
  const NewOf(this.kind);
  final HeadingKind kind;
}

final class TopRatedOf extends ShelfHeading {
  const TopRatedOf(this.kind);
  final HeadingKind kind;
}

/// "Comedy series", "Films for the family".
final class GenreOf extends ShelfHeading {
  const GenreOf(this.genre, this.kind);
  final Genre genre;
  final HeadingKind kind;
}

/// On a page of one kind, which does not say the kind again: "Popular",
/// "New this year", "Top rated", and a genre alone, "Comedy".
final class PopularHere extends ShelfHeading {
  const PopularHere();
}

final class NewThisYear extends ShelfHeading {
  const NewThisYear();
}

final class TopRatedHere extends ShelfHeading {
  const TopRatedHere();
}

final class GenreHere extends ShelfHeading {
  const GenreHere(this.genre);
  final Genre genre;
}

/// On the anime page: "Popular anime series", "Action anime".
final class PopularAnime extends ShelfHeading {
  const PopularAnime(this.kind);
  final HeadingKind kind;
}

final class TopRatedAnime extends ShelfHeading {
  const TopRatedAnime(this.kind);
  final HeadingKind kind;
}

final class AnimeGenre extends ShelfHeading {
  const AnimeGenre(this.genre);
  final Genre genre;
}

/// What people looked at this week, as a server's catalogue ranks it:
/// "Trending series this week".
final class TrendingThisWeek extends ShelfHeading {
  const TrendingThisWeek(this.kind);
  final HeadingKind kind;
}

/// The home page and the pages of one kind: their rows and their cards.
abstract class BrowsePhrases {
  const BrowsePhrases();

  /// The files whoever runs the server has in its own folders.
  String get myCollection;

  /// Of a title the server says it has nothing to play of yet.
  String get notHereYet;
  String heading(ShelfHeading shelf);

  /// The catalogue's rating of a title, out of ten, as the language
  /// writes a number: "7.6".
  String rating(double outOfTen);

  /// The page has nothing at all to show.
  String get catalogueNotReached;
  String get catalogueHasNothing;

  Map<String, String> get fixed => {
        'myCollection': myCollection,
        'notHereYet': notHereYet,
        'catalogueNotReached': catalogueNotReached,
        'catalogueHasNothing': catalogueHasNothing,
      };
}
