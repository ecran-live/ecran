import '../pages/browse.dart';
import 'genres.dart';

class RomanianBrowse extends BrowsePhrases {
  const RomanianBrowse();

  @override
  String get myCollection => 'Colecția mea';
  @override
  String get notHereYet => 'Încă nu e aici';

  @override
  String heading(ShelfHeading shelf) => switch (shelf) {
        PopularOf(:final kind) => '${_noun(kind)} populare',
        NewOf(:final kind) => '${_noun(kind)} noi',
        TopRatedOf(:final kind) => 'Cele mai apreciate ${_noun(kind).toLowerCase()}',
        GenreOf(:final genre, :final kind) => '${_noun(kind)} ${RomanianGenres.after(genre)}',
        PopularHere() => 'Populare',
        NewThisYear() => 'Noi anul acesta',
        TopRatedHere() => 'Cele mai apreciate',
        GenreHere(:final genre) => RomanianGenres.alone(genre),
        PopularAnime(:final kind) => '${_noun(kind)} anime populare',
        TopRatedAnime(:final kind) => 'Cele mai apreciate ${_noun(kind).toLowerCase()} anime',
        AnimeGenre(:final genre) => 'Anime ${RomanianGenres.after(genre)}',
        TrendingThisWeek(:final kind) => '${_noun(kind)} în tendințe săptămâna aceasta',
      };

  @override
  String rating(double outOfTen) => outOfTen.toStringAsFixed(1).replaceFirst('.', ',');

  @override
  String get catalogueNotReached => 'Catalogul nu a putut fi accesat';
  @override
  String get catalogueHasNothing => 'Catalogul nu are nimic de arătat.';

  String _noun(HeadingKind kind) => kind == HeadingKind.series ? 'Seriale' : 'Filme';
}
