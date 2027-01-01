import '../pages/sections.dart';

class RomanianSections extends SectionPhrases {
  const RomanianSections();

  @override
  String get search => 'Căutare';
  @override
  String get home => 'Acasă';
  @override
  String get series => 'Seriale';
  @override
  String get films => 'Filme';
  @override
  String get anime => 'Anime';
  @override
  String get settings => 'Setări';
  @override
  String get whoIsWatching => 'Cine se uită';
  @override
  String get thisPage => 'această pagină';
  @override
  String get notBuiltYet => 'încă nu este făcut';
  @override
  String sideBar(String section) => 'Bara laterală: $section';
}
