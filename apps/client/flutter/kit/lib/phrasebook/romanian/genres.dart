import '../../domain/titles.dart';

/// The catalogue's genres in Romanian.
abstract final class RomanianGenres {
  /// After "Seriale", "Filme" or "Anime": "Seriale de comedie", "Filme
  /// pentru familie", "Anime SF".
  static String after(Genre genre) => switch (genre) {
        Genre.comedy => 'de comedie',
        Genre.drama => 'dramatice',
        Genre.crime => 'polițiste',
        Genre.scienceFiction => 'SF',
        Genre.action => 'de acțiune',
        Genre.animation => 'de animație',
        Genre.mystery => 'de mister',
        Genre.documentary => 'documentare',
        Genre.family => 'pentru familie',
        Genre.thriller => 'thriller',
        Genre.adventure => 'de aventură',
        Genre.horror => 'de groază',
        Genre.romance => 'romantice',
        Genre.actionAndAdventure => 'de acțiune și aventură',
        Genre.sciFiAndFantasy => 'SF și fantasy',
      };

  /// As a row's whole heading: "Comedie".
  static String alone(Genre genre) => switch (genre) {
        Genre.comedy => 'Comedie',
        Genre.drama => 'Dramă',
        Genre.crime => 'Polițiste',
        Genre.scienceFiction => 'SF',
        Genre.action => 'Acțiune',
        Genre.animation => 'Animație',
        Genre.mystery => 'Mister',
        Genre.documentary => 'Documentare',
        Genre.family => 'Pentru familie',
        Genre.thriller => 'Thriller',
        Genre.adventure => 'Aventură',
        Genre.horror => 'Groază',
        Genre.romance => 'Romantice',
        Genre.actionAndAdventure => 'Acțiune și aventură',
        Genre.sciFiAndFantasy => 'SF și fantasy',
      };
}
