// The phrasebook: that each language has every page, that a page's list
// of its fixed sentences leaves none out, that nothing in the Romanian
// book was left in English, and what the sentences with a name or a
// device in them say.

import 'dart:io';

import 'package:ecran_kit/domain/failure.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final english = Phrasebook.of(AppLanguage.english);
  final romanian = Phrasebook.of(AppLanguage.romanian);

  /// A page of both books, and the file that lists what it says.
  final pages = <(String, Map<String, String>, Map<String, String>)>[
    ('common', english.common.fixed, romanian.common.fixed),
    ('sections', english.sections.fixed, romanian.sections.fixed),
    ('browse', english.browse.fixed, romanian.browse.fixed),
    ('setup', english.setup.fixed, romanian.setup.fixed),
    ('failures', english.failures.fixed, romanian.failures.fixed),
  ];

  test('each language has its own book', () {
    expect(english.language, AppLanguage.english);
    expect(romanian.language, AppLanguage.romanian);
    expect((english.sections.home, romanian.sections.home), ('Home', 'Acasă'));
    expect(AppLanguage.values.map((l) => l.ownName), ['English', 'Română']);
  });

  test('a device says its own language where the app speaks it, and English where it does not', () {
    expect(AppLanguage.of('ro-RO'), AppLanguage.romanian);
    expect(AppLanguage.of('ro'), AppLanguage.romanian);
    expect(AppLanguage.of('en_GB'), AppLanguage.english);
    expect(AppLanguage.of('de-DE'), AppLanguage.english);
    expect(AppLanguage.of(''), AppLanguage.english);
  });

  test('a page\'s list of its fixed sentences is every sentence it declares', () {
    final declared = RegExp(r'^  String get (\w+);', multiLine: true);
    for (final (name, said, _) in pages) {
      final source = File('lib/phrasebook/pages/$name.dart').readAsStringSync();
      final names = declared.allMatches(source).map((m) => m.group(1)!).toSet();
      expect(names, isNotEmpty, reason: name);
      expect(said.keys.toSet(), names, reason: 'the list of $name');
    }
  });

  test('every page has a file in each language, and no language a page of its own', () {
    Set<String> files(String folder) => Directory('lib/phrasebook/$folder')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => n != 'device.dart' && n != 'genres.dart')
        .toSet();
    expect(files('pages'), pages.map((p) => '${p.$1}.dart').toSet());
    expect(files('english'), files('pages'));
    expect(files('romanian'), files('pages'));
  });

  test('no sentence is empty in either language', () {
    for (final (name, inEnglish, inRomanian) in pages) {
      expect(inRomanian.keys.toSet(), inEnglish.keys.toSet(), reason: name);
      for (final said in [inEnglish, inRomanian]) {
        said.forEach((which, text) => expect(text.trim(), isNotEmpty, reason: '$name.$which'));
      }
    }
  });

  // A sentence left in English in the Romanian book shows here. The words
  // the two languages share are named, so that a new one is a decision
  // and not an oversight.
  test('Romanian says nothing in English but the words the two share', () {
    const shared = {'Anime'};
    for (final (name, inEnglish, inRomanian) in pages) {
      inRomanian.forEach((which, text) {
        if (inEnglish[which] == text) expect(shared, contains(text), reason: 'Romanian $name.$which is the English "$text"');
      });
    }
  });

  test('the pages name the device: a television under a remote', () {
    expect(english.setup.pairThisDevice, 'Pair this TV');
    expect(romanian.setup.pairThisDevice, 'Asociază acest televizor');
    expect(english.setup.noLongerPairedWith('Ecran'), 'This TV is no longer paired with Ecran');
    expect(romanian.setup.noLongerPairedWith('Ecran'), 'Acest televizor nu mai este asociat cu Ecran');
    expect(english.setup.makeItYoursElsewhere, endsWith('This TV then shows its code.'));
    expect(romanian.setup.makeItYoursElsewhere, endsWith('Acest televizor îi arată apoi codul.'));
    expect(english.setup.noServerFoundYet, contains('this TV'));
    expect((english.back, romanian.back), ('Back', 'Înapoi'));
    expect(english.failures.sentence(const Failure(FailureKind.notPaired)), 'This TV is no longer paired with the server.');
  });

  test('a sentence with a name in it', () {
    expect(english.setup.asking('Ecran'), 'Asking Ecran…');
    expect(romanian.setup.asking('192.168.1.20'), 'Se întreabă 192.168.1.20…');
    expect(english.setup.needsHttps('server.example.com'), startsWith('server.example.com is not on your home network.'));
    expect(english.setup.notAnswering('Ecran'), 'Ecran is not answering. This page keeps asking.');
    expect(romanian.setup.anotherAnswersFor('Ecran'), 'Alt server răspunde în locul lui Ecran');
    expect(english.sections.sideBar('Home'), 'Side bar: Home');
  });

  test('a row is worded by what is in it, in each language\'s own order', () {
    const series = HeadingKind.series, films = HeadingKind.films;
    final said = <ShelfHeading, (String, String)>{
      const PopularOf(series): ('Popular series', 'Seriale populare'),
      const NewOf(films): ('New films', 'Filme noi'),
      const TopRatedOf(series): ('Top rated series', 'Cele mai apreciate seriale'),
      const GenreOf(Genre.comedy, series): ('Comedy series', 'Seriale de comedie'),
      const GenreOf(Genre.family, films): ('Films for the family', 'Filme pentru familie'),
      const GenreOf(Genre.scienceFiction, films): ('Sci-Fi films', 'Filme SF'),
      const PopularHere(): ('Popular', 'Populare'),
      const NewThisYear(): ('New this year', 'Noi anul acesta'),
      const TopRatedHere(): ('Top rated', 'Cele mai apreciate'),
      const GenreHere(Genre.actionAndAdventure): ('Action & Adventure', 'Acțiune și aventură'),
      const PopularAnime(series): ('Popular anime series', 'Seriale anime populare'),
      const TopRatedAnime(films): ('Top rated anime films', 'Cele mai apreciate filme anime'),
      const AnimeGenre(Genre.action): ('Action anime', 'Anime de acțiune'),
      const TrendingThisWeek(films): ('Trending films this week', 'Filme în tendințe săptămâna aceasta'),
    };
    said.forEach((heading, words) {
      expect((english.browse.heading(heading), romanian.browse.heading(heading)), words);
    });
  });

  test('every kind of failure has its sentence, with its number or its name in it', () {
    for (final book in [english, romanian]) {
      for (final kind in FailureKind.values) {
        final said = book.failures.sentence(Failure(kind, number: 30, host: 'server.example.com'));
        expect(said.trim(), isNotEmpty, reason: '$kind');
        expect(said, isNot(contains('null')), reason: '$kind');
      }
    }
    expect(english.failures.sentence(const Failure(FailureKind.timedOut, number: 30)), 'The server did not answer within 30 s.');
    expect(romanian.failures.sentence(const Failure(FailureKind.status, number: 503)), 'Serverul a răspuns cu HTTP 503.');
    expect(english.failures.sentence(const Failure(FailureKind.notSecure, host: 'server.example.com')),
        startsWith('No secure connection could be made to server.example.com.'));
  });

  test('a server with no catalogue is one sentence that says what its owner does', () {
    expect(english.failures.noCatalogueYet,
        'This server has no catalogue yet. Its owner adds a key at the server’s page, under “Catalogue”.');
    expect(romanian.failures.noCatalogueYet,
        'Serverul acesta nu are încă un catalog. Proprietarul lui adaugă o cheie pe pagina serverului, la „Catalogue”.');
  });
}
