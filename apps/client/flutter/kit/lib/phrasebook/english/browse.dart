import '../../domain/titles.dart';
import '../pages/browse.dart';

class EnglishBrowse extends BrowsePhrases {
  const EnglishBrowse();

  @override
  String get myCollection => 'My collection';
  @override
  String get notHereYet => 'Not here yet';

  @override
  String heading(ShelfHeading shelf) => switch (shelf) {
        PopularOf(:final kind) => 'Popular ${_noun(kind)}',
        NewOf(:final kind) => 'New ${_noun(kind)}',
        TopRatedOf(:final kind) => 'Top rated ${_noun(kind)}',
        GenreOf(genre: Genre.family, kind: HeadingKind.films) => 'Films for the family',
        GenreOf(:final genre, :final kind) => '${genreName(genre)} ${_noun(kind)}',
        PopularHere() => 'Popular',
        NewThisYear() => 'New this year',
        TopRatedHere() => 'Top rated',
        GenreHere(:final genre) => genreName(genre),
        PopularAnime(:final kind) => 'Popular anime ${_noun(kind)}',
        TopRatedAnime(:final kind) => 'Top rated anime ${_noun(kind)}',
        AnimeGenre(:final genre) => '${genreName(genre)} anime',
        TrendingThisWeek(:final kind) => 'Trending ${_noun(kind)} this week',
      };

  @override
  String rating(double outOfTen) => outOfTen.toStringAsFixed(1);

  @override
  String get catalogueNotReached => 'The catalogue could not be reached';
  @override
  String get catalogueHasNothing => 'The catalogue has nothing to show.';

  String _noun(HeadingKind kind) => kind == HeadingKind.series ? 'series' : 'films';

  /// A genre, as a row's heading says it.
  static String genreName(Genre genre) => switch (genre) {
        Genre.action => 'Action',
        Genre.adventure => 'Adventure',
        Genre.animation => 'Animation',
        Genre.comedy => 'Comedy',
        Genre.crime => 'Crime',
        Genre.documentary => 'Documentary',
        Genre.drama => 'Drama',
        Genre.family => 'Family',
        Genre.horror => 'Horror',
        Genre.mystery => 'Mystery',
        Genre.romance => 'Romance',
        Genre.scienceFiction => 'Sci-Fi',
        Genre.thriller => 'Thriller',
        Genre.actionAndAdventure => 'Action & Adventure',
        Genre.sciFiAndFantasy => 'Sci-Fi & Fantasy',
      };
}
