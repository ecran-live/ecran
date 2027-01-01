import '../pages/sections.dart';

class EnglishSections extends SectionPhrases {
  const EnglishSections();

  @override
  String get search => 'Search';
  @override
  String get home => 'Home';
  @override
  String get series => 'Series';
  @override
  String get films => 'Films';
  @override
  String get anime => 'Anime';
  @override
  String get settings => 'Settings';
  @override
  String get whoIsWatching => 'Who is watching';
  @override
  String get thisPage => 'this page';
  @override
  String get notBuiltYet => 'not built yet';
  @override
  String sideBar(String section) => 'Side bar: $section';
}
