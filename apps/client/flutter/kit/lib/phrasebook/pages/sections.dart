/// The app's sections, as the side bar calls them.
abstract class SectionPhrases {
  const SectionPhrases();

  String get search;
  String get home;
  String get series;
  String get films;
  String get anime;
  String get settings;
  String get whoIsWatching;

  /// Read aloud for the entry of the page that shows.
  String get thisPage;

  /// Read aloud for an entry that leads nowhere yet.
  String get notBuiltYet;

  /// Read aloud for an entry of the side bar: "Side bar: Home".
  String sideBar(String section);

  Map<String, String> get fixed => {
        'search': search,
        'home': home,
        'series': series,
        'films': films,
        'anime': anime,
        'settings': settings,
        'whoIsWatching': whoIsWatching,
        'thisPage': thisPage,
        'notBuiltYet': notBuiltYet,
      };
}
