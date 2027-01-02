// A page to browse, and the library under a remote, each against a
// library of the test's own: which rows a page has and how they are
// worded, what a server with no catalogue is shown as, the server's own
// rows, a title asked for when its card comes into view, the side bar
// and what Back does.

import 'package:ecran_kit/domain/failure.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/models/browse.dart';
import 'package:ecran_kit/models/library.dart';
import 'package:ecran_kit/models/loadable.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

NamedShelf shelf(String id, TitleKind kind, String order, {String? genre, bool anime = false, int? year}) =>
    NamedShelf(id: id, kind: kind, order: order, genre: genre, anime: anime, year: year);

const collection = ServerRow(id: 'collection/new', name: 'collection', titles: [
  ListedTitle(id: 'tt0063350', kind: TitleKind.film, name: 'Night of the Living Dead', year: 1968),
  ListedTitle(id: 'tt0000002', kind: TitleKind.film),
]);
const plugins = ServerRow(id: 'media/out-of-copyright', name: 'Out of copyright', titles: [
  ListedTitle(id: 'tt0000003', kind: TitleKind.film, name: 'A film', here: false),
  ListedTitle(id: 'tt0000004', kind: TitleKind.series, name: 'A series'),
]);

void main() {
  final english = Phrasebook.of(AppLanguage.english);
  final romanian = Phrasebook.of(AppLanguage.romanian);

  ({BrowseModel model, FakeLibrary library, Lines log}) made(ShelfPage page, {Phrasebook? phrases}) {
    final library = FakeLibrary(), log = Lines();
    return (model: BrowseModel(page: page, library: library, log: log, phrases: phrases ?? english), library: library, log: log);
  }

  group('how a shelf is worded', () {
    const series = TitleKind.series, film = TitleKind.film;
    String? said(NamedShelf named, ShelfPage page) {
      final heading = BrowseLayout.heading(named, page);
      return heading == null ? null : english.browse.heading(heading);
    }

    test('by what the server says it is, and a page of one kind does not say the kind again', () {
      expect(said(shelf('a', series, 'popular'), ShelfPage.home), 'Popular series');
      expect(said(shelf('a', series, 'popular'), ShelfPage.series), 'Popular');
      expect(said(shelf('a', film, 'popular'), ShelfPage.series), 'Popular films');
      expect(said(shelf('a', film, 'new', year: 2027), ShelfPage.films), 'New this year');
      expect(said(shelf('a', film, 'new', year: 2027), ShelfPage.home), 'New films');
      expect(said(shelf('a', series, 'top-rated'), ShelfPage.series), 'Top rated');
      expect(said(shelf('a', series, 'trending'), ShelfPage.home), 'Trending series this week');
      expect(said(shelf('a', film, 'popular', genre: 'comedy'), ShelfPage.films), 'Comedy');
      expect(said(shelf('a', film, 'popular', genre: 'family'), ShelfPage.home), 'Films for the family');
      expect(said(shelf('a', series, 'popular', genre: 'scifi-fantasy'), ShelfPage.series), 'Sci-Fi & Fantasy');
      expect(said(shelf('a', series, 'popular', anime: true), ShelfPage.anime), 'Popular anime series');
      expect(said(shelf('a', film, 'top-rated', anime: true), ShelfPage.anime), 'Top rated anime films');
      expect(said(shelf('a', series, 'popular', genre: 'action', anime: true), ShelfPage.anime), 'Action anime');
    });

    test('never by the server\'s word for it', () {
      expect(said(shelf('movies-top-rated', series, 'popular'), ShelfPage.home), 'Popular series');
    });

    test('a shelf the app has no words for is left out: an order, a genre, or a mix it does not know', () {
      expect(said(shelf('a', series, 'awarded'), ShelfPage.home), isNull);
      expect(said(shelf('a', series, 'popular', genre: 'western'), ShelfPage.home), isNull);
      expect(said(shelf('a', series, 'top-rated', genre: 'comedy'), ShelfPage.home), isNull);
      expect(said(shelf('a', series, 'new'), ShelfPage.home), isNull);
      expect(said(shelf('a', series, 'trending', anime: true), ShelfPage.anime), isNull);
    });
  });

  group('a page of the catalogue\'s', () {
    test('lists none of its rows before the server named them, and words each in the app\'s language', () async {
      final it = made(ShelfPage.series, phrases: romanian);
      it.library.named[ShelfPage.series] = [
        shelf('series-popular', TitleKind.series, 'popular'),
        shelf('series-awarded', TitleKind.series, 'awarded'),
        shelf('series-new', TitleKind.series, 'new', year: 2027),
        shelf('series-popular', TitleKind.series, 'popular'),
      ];
      expect(it.model.visibleRows, isEmpty);
      expect(it.model.problem, isNull);
      await it.model.show();
      expect(it.model.visibleRows.map((r) => (r.key, r.name)), [('series-popular', 'Populare'), ('series-new', 'Noi anul acesta')]);
      expect(it.log.lines, ['series: the catalogue names 4 row(s), 2 with words here']);
      // The Series page has none of the server's own rows.
      expect(it.library.asked, ['shelves series']);

      // It is asked once.
      await it.model.show();
      expect(it.library.asked, ['shelves series']);
    });

    test('a shelf\'s titles are asked for when it comes into view, and once', () async {
      final it = made(ShelfPage.films);
      it.library.named[ShelfPage.films] = [shelf('movies-popular', TitleKind.film, 'popular'), shelf('movies-new', TitleKind.film, 'new', year: 2027)];
      it.library.shelfTitles['movies-popular'] = [film('tt0000001', name: 'One'), film('tt0000002', name: 'Two'), film('tt0000001', name: 'One')];
      await it.model.show();
      expect(it.library.asked, ['shelves films']);
      final row = it.model.visibleRows.first;
      expect(it.model.state(row), isNull);

      final loading = it.model.load(row);
      expect(it.model.state(row), isA<Loading<List<ListedTitle>>>());
      await loading;
      expect(it.model.titles(row)!.map((t) => t.id), ['tt0000001', 'tt0000002']);
      // The page opens on the first title there is.
      expect(it.model.preview!.title.name, 'One');

      await it.model.load(row);
      expect(it.library.asked, ['shelves films', 'shelf movies-popular']);
    });

    test('a shelf that fails or comes back empty is left out, and the page says nothing while another is there', () async {
      final it = made(ShelfPage.films);
      it.library.named[ShelfPage.films] = [
        shelf('movies-popular', TitleKind.film, 'popular'),
        shelf('movies-new', TitleKind.film, 'new', year: 2027),
        shelf('movies-top-rated', TitleKind.film, 'top-rated'),
      ];
      it.library.shelfTitles['movies-popular'] = const Failure(FailureKind.timedOut, number: 30);
      it.library.shelfTitles['movies-new'] = <ListedTitle>[];
      it.library.shelfTitles['movies-top-rated'] = [film('tt0000001', name: 'One')];
      await it.model.show();
      for (final row in it.model.visibleRows.toList()) {
        await it.model.load(row);
      }
      expect(it.model.visibleRows.map((r) => r.key), ['movies-top-rated']);
      expect(it.model.problem, isNull);
      expect(it.model.notice, isNull);
      expect(it.log.lines, contains('films row "movies-popular" failed: no answer within 30 s'));
    });

    test('with nothing at all to show it says why, and asks again when told to', () async {
      final it = made(ShelfPage.films);
      it.library.named[ShelfPage.films] = [shelf('movies-popular', TitleKind.film, 'popular')];
      it.library.shelfTitles['movies-popular'] = const Failure(FailureKind.timedOut, number: 30);
      await it.model.show();
      await it.model.load(it.model.visibleRows.single);
      expect(it.model.visibleRows, isEmpty);
      expect(it.model.problemHeadline, 'The catalogue could not be reached');
      expect(it.model.problem, 'The server did not answer within 30 s.');

      it.library.shelfTitles['movies-popular'] = [film('tt0000001', name: 'One')];
      await it.model.retry();
      expect(it.model.problem, isNull);
      expect(it.model.visibleRows.single.name, 'Popular');
    });

    test('a catalogue that could not say which rows there are: the reason, and it is asked again at the next showing', () async {
      final it = made(ShelfPage.anime);
      it.library.named[ShelfPage.anime] = const Failure(FailureKind.unreachable);
      await it.model.show();
      expect(it.model.problemHeadline, 'The catalogue could not be reached');
      expect(it.model.problem, 'The server could not be reached.');

      it.library.named[ShelfPage.anime] = [shelf('anime-series-popular', TitleKind.series, 'popular', anime: true)];
      await it.model.show();
      expect(it.model.problem, isNull);
      expect(it.model.visibleRows.single.name, 'Popular anime series');
    });

    test('a catalogue that names no row says that it has nothing', () async {
      final it = made(ShelfPage.anime);
      it.library.named[ShelfPage.anime] = <NamedShelf>[];
      await it.model.show();
      expect(it.model.problem, 'The catalogue has nothing to show.');
    });
  });

  group('a server with no catalogue', () {
    test('Series, Films and Anime say one sentence, and ask nobody in its place', () async {
      for (final page in [ShelfPage.series, ShelfPage.films, ShelfPage.anime]) {
        final it = made(page);
        await it.model.show();
        expect(it.model.visibleRows, isEmpty);
        expect(it.model.problemHeadline, 'This server has no catalogue yet.');
        expect(it.model.problem, 'Its owner adds a key at the server’s page, under “Catalogue”.');
        expect(it.library.asked, ['shelves ${page.name}']);
        expect(it.log.lines, ['${page.name}: the server has no catalogue to name any rows']);
      }
    });

    test('Home has the server\'s own rows, and says nothing of the catalogue over them', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection], partial: false);
      await it.model.show();
      expect(it.model.visibleRows.single.name, 'My collection');
      expect(it.model.problem, isNull);
      expect(it.model.notice, isNull);
    });

    test('Home with no row of the server\'s either says the sentence, and not before it knows', () async {
      final it = made(ShelfPage.home);
      await it.model.lookForShelves();
      expect(it.model.problem, isNull, reason: 'the server\'s own rows are still to come');
      await it.model.refreshRows();
      expect(it.model.problemHeadline, 'This server has no catalogue yet.');
      expect(it.model.problem, isNotNull);
    });

    test('it is asked again at the page\'s next showing: its owner may have given it a key since', () async {
      final it = made(ShelfPage.series);
      await it.model.show();
      expect(it.model.problem, isNotNull);
      it.library.named[ShelfPage.series] = [shelf('series-popular', TitleKind.series, 'popular')];
      await it.model.show();
      expect(it.model.problem, isNull);
      expect(it.model.visibleRows.single.name, 'Popular');
      // One line for the server having none, however often it was asked.
      expect(it.log.lines.where((l) => l.contains('no catalogue')), hasLength(1));
    });
  });

  group('the server\'s own rows', () {
    test('its collection first, in the app\'s words; a plugin\'s by the name it gives; then the catalogue\'s', () async {
      final it = made(ShelfPage.home, phrases: romanian);
      it.library.named[ShelfPage.home] = [shelf('series-trending', TitleKind.series, 'trending')];
      it.library.serverRows = const ServerRows(rows: [plugins, collection, ServerRow(id: 'media/empty', name: 'Empty', titles: [])], partial: false);
      await it.model.show();
      expect(it.model.visibleRows.map((r) => r.name), ['Colecția mea', 'Out of copyright', 'Seriale în tendințe săptămâna aceasta']);
      expect(it.model.visibleRows.map((r) => r.isTheServers), [true, true, false]);
      expect(it.model.collection!.key, 'collection/new');
      // They come with their titles, and none is asked for.
      expect(it.model.titles(it.model.collection!)!.map((t) => t.id), ['tt0063350', 'tt0000002']);
      expect(it.library.asked.toSet(), {'shelves home', 'rows'});
      // The page opens on the server's own.
      expect(it.model.preview!.title.id, 'tt0063350');
      // The log has them as the server said them.
      expect(it.log.lines, contains('home: the server\'s rows: "Out of copyright" 2, "collection" 2'));
    });

    test('a title the server says it has nothing of yet is dimmed, in its row alone', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
      await it.model.refreshRows();
      final row = it.model.shelves.single;
      expect(it.model.isNotHere(it.model.titles(row)![0], row), isTrue);
      expect(it.model.isNotHere(it.model.titles(row)![1], row), isFalse);
      expect(it.model.isNotHere(it.model.titles(row)![0], it.model.collection!), isFalse);
      it.model.focus(it.model.titles(row)![0], row);
      expect(it.model.preview!.notHere, isTrue);
    });

    test('they are asked for at every return, and the row under the focus is not changed', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
      await it.model.show();
      it.model.focus(collection.titles.first, it.model.collection!);

      it.library.serverRows = const ServerRows(rows: [
        ServerRow(id: 'collection/new', name: 'collection', titles: [ListedTitle(id: 'tt0000009', kind: TitleKind.film)]),
        ServerRow(id: 'media/out-of-copyright', name: 'Out of copyright', titles: [ListedTitle(id: 'tt0000004', kind: TitleKind.series, name: 'A series')]),
      ], partial: false);
      await it.model.show();
      expect(it.library.asked.where((a) => a == 'rows'), hasLength(2));
      expect(it.model.titles(it.model.collection!)!.map((t) => t.id), ['tt0063350', 'tt0000002']);
      expect(it.model.titles(it.model.shelves.single)!.map((t) => t.id), ['tt0000004']);

      // The next return finds the focus elsewhere.
      it.model.focus(plugins.titles.last, it.model.shelves.single);
      await it.model.show();
      expect(it.model.titles(it.model.collection!)!.map((t) => t.id), ['tt0000009']);
    });

    test('a server that cannot be asked takes nothing away, and neither does a plugin that did not answer', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
      await it.model.show();

      it.library.serverRows = const Failure(FailureKind.unreachable);
      await it.model.show();
      expect(it.model.visibleRows.map((r) => r.key), ['collection/new', 'media/out-of-copyright']);
      expect(it.log.lines.last, 'home: the server\'s rows could not be asked for: the server could not be reached');

      it.library.serverRows = const ServerRows(rows: [collection], partial: true);
      await it.model.show();
      expect(it.model.visibleRows.map((r) => r.key), ['collection/new', 'media/out-of-copyright']);

      // A whole answer without it takes it away.
      it.library.serverRows = const ServerRows(rows: [collection], partial: false);
      await it.model.show();
      expect(it.model.visibleRows.map((r) => r.key), ['collection/new']);
    });
  });

  group('a title of the server\'s rows', () {
    test('is asked of the server when its card comes into view, once, and for no other card', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection], partial: false);
      it.library.details['tt0000002'] =
          const ListedTitle(id: 'tt0000002', kind: TitleKind.film, name: 'Found', year: 1954, words: 'About it.', pictures: {Picture.poster});
      await it.model.show();
      final row = it.model.collection!;
      final bare = it.model.titles(row)![1];
      expect(bare.name, isNull);

      await Future.wait([it.model.describe(bare, row), it.model.describe(bare, row)]);
      final found = it.model.titles(row)![1];
      expect((found.name, found.year), ('Found', 1954));
      expect(found.pictures, {Picture.poster});
      await it.model.describe(found, row);
      expect(it.library.asked.where((a) => a.startsWith('title')), ['title tt0000002']);
    });

    test('what the catalogue said stands when the rows are asked for again, and under the focus', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection], partial: false);
      it.library.details['tt0063350'] = const ListedTitle(id: 'tt0063350', kind: TitleKind.film, name: 'Night of the Living Dead', words: 'A farmhouse.');
      await it.model.show();
      final row = it.model.collection!;
      it.model.focus(collection.titles.first, row);
      expect(it.model.preview!.title.words, isNull);
      await it.model.describe(collection.titles.first, row);
      expect(it.model.preview!.title.words, 'A farmhouse.');

      it.model.lastFocus = null;
      it.library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
      await it.model.show();
      expect(it.model.titles(it.model.collection!)!.first.words, 'A farmhouse.');
    });

    test('one the server does not know keeps what its row said, and is not asked of again; one that failed is', () async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection], partial: false);
      it.library.details['tt0000002'] = const Failure(FailureKind.timedOut, number: 30);
      await it.model.show();
      final row = it.model.collection!;
      await it.model.describe(collection.titles[0], row);
      await it.model.describe(collection.titles[0], row);
      await it.model.describe(collection.titles[1], row);
      await it.model.describe(collection.titles[1], row);
      expect(it.library.asked.where((a) => a.startsWith('title')), ['title tt0063350', 'title tt0000002', 'title tt0000002']);
      expect(it.model.titles(row)!.first.name, 'Night of the Living Dead');
    });

    test('a title of a shelf is asked of nobody: the shelf said everything', () async {
      final it = made(ShelfPage.films);
      it.library.named[ShelfPage.films] = [shelf('movies-popular', TitleKind.film, 'popular')];
      it.library.shelfTitles['movies-popular'] = [film('tt0000001', name: 'One')];
      await it.model.show();
      final row = it.model.visibleRows.single;
      await it.model.load(row);
      await it.model.describe(it.model.titles(row)!.single, row);
      expect(it.library.asked, ['shelves films', 'shelf movies-popular']);
    });
  });

  group('the focus on a page', () {
    const many = ServerRow(id: 'media/many', name: 'Many', titles: [
      ListedTitle(id: 'tt0000021', kind: TitleKind.film, name: 'A'),
      ListedTitle(id: 'tt0000022', kind: TitleKind.film, name: 'B'),
      ListedTitle(id: 'tt0000023', kind: TitleKind.film, name: 'C'),
    ]);

    Future<({BrowseModel model, FakeLibrary library, Lines log})> home() async {
      final it = made(ShelfPage.home);
      it.library.serverRows = const ServerRows(rows: [collection, many], partial: false);
      it.library.named[ShelfPage.home] = [shelf('series-trending', TitleKind.series, 'trending'), shelf('movies-trending', TitleKind.film, 'trending')];
      it.library.shelfTitles['series-trending'] = [const ListedTitle(id: 'tt0000031', kind: TitleKind.series, name: 'S')];
      it.library.shelfTitles['movies-trending'] = [film('tt0000041', name: 'F')];
      await it.model.show();
      return it;
    }

    test('before anybody moved it, it is on the page\'s first card; with no card, on none', () async {
      expect(made(ShelfPage.home).model.focused, isNull);
      final it = await home();
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0063350'));
      expect(it.model.lastFocus, isNull);
    });

    test('along a row to the card beside it, and no further than its ends', () async {
      final it = await home();
      expect(it.model.move(Move.left), isFalse, reason: 'left of a row\'s first card is no card');
      expect(it.model.move(Move.right), isTrue);
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0000002'));
      expect(it.model.preview!.title.id, 'tt0000002');
      expect(it.model.move(Move.right), isFalse);
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0000002'));
      expect(it.model.move(Move.left), isTrue);
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0063350'));
    });

    test('up and down to the row beside it, at the card that had the focus there last; a row is drawn from that card', () async {
      final it = await home();
      final rows = it.model.visibleRows;
      expect(it.model.move(Move.up), isFalse);
      expect(it.model.move(Move.down), isTrue);
      expect(it.model.focused, const BrowseCard('media/many', 'tt0000021'));
      it.model.move(Move.right);
      it.model.move(Move.right);
      expect(it.model.leads(rows[1]), 2);
      expect(it.model.move(Move.up), isTrue);
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0063350'));
      expect(it.model.leads(rows[1]), 2, reason: 'the row stays where it was left');
      expect(it.model.move(Move.down), isTrue);
      expect(it.model.focused, const BrowseCard('media/many', 'tt0000023'));
    });

    test('a row that has not come yet takes no focus, and one that came does', () async {
      final it = await home();
      it.model.move(Move.down);
      final trending = it.model.visibleRows[2];
      expect(it.model.state(trending), isNull);
      expect(it.model.move(Move.down), isFalse);
      expect(it.model.focused!.row, 'media/many');
      await it.model.load(trending);
      expect(it.model.move(Move.down), isTrue);
      expect(it.model.focused, const BrowseCard('series-trending', 'tt0000031'));
    });

    test('what is on the screen is asked for, and nothing that is not', () async {
      final it = await home();
      it.library.asked.clear();
      it.model.see(rows: 2, cards: 2);
      await settled();
      // Two rows from the first: both the server's own, which came with
      // their titles; of each, the two cards it is drawn from.
      expect(it.library.asked, ['title tt0063350', 'title tt0000002', 'title tt0000021', 'title tt0000022']);

      it.library.asked.clear();
      it.model.move(Move.down);
      it.model.move(Move.right);
      it.model.see(rows: 2, cards: 2);
      await settled();
      expect(it.library.asked, ['title tt0000023', 'shelf series-trending']);
      expect(it.library.asked, isNot(contains('shelf movies-trending')));
    });

    test('a card that went away leaves the focus in its row, and a row that went away at the page\'s first card', () async {
      final it = await home();
      it.model.move(Move.down);
      it.model.move(Move.right);
      it.model.lastFocus = const BrowseCard('media/many', 'tt0000099');
      expect(it.model.focused, const BrowseCard('media/many', 'tt0000021'));
      it.model.lastFocus = const BrowseCard('media/gone', 'tt0000021');
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0063350'));
    });

    test('a page left at its top has its first card under the focus and shown large, and every row drawn from its first', () async {
      final it = await home();
      it.model.move(Move.down);
      it.model.move(Move.right);
      it.model.leaveAtTheTop();
      expect(it.model.focused, const BrowseCard('collection/new', 'tt0063350'));
      expect(it.model.preview!.title.id, 'tt0063350');
      expect(it.model.leads(it.model.visibleRows[1]), 0);
    });
  });

  test('a rating is written as the language writes a number', () {
    expect(english.browse.rating(7.64), '7.6');
    expect(romanian.browse.rating(7.64), '7,6');
    expect(english.browse.rating(8), '8.0');
  });

  test('a page that is left takes no answer that comes after', () async {
    final it = made(ShelfPage.home);
    it.library.serverRows = const ServerRows(rows: [collection], partial: false);
    var told = 0;
    it.model.listen(() => told++);
    final showing = it.model.show();
    it.model.leave();
    await showing;
    expect(it.model.visibleRows, isEmpty);
    expect(told, 0);
  });

  group('the library under a remote', () {
    ({LibraryModel model, FakeLibrary library, Lines log}) library() {
      final library = FakeLibrary(), log = Lines();
      library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
      library.named[ShelfPage.series] = [shelf('series-popular', TitleKind.series, 'popular')];
      library.shelfTitles['series-popular'] = [
        const ListedTitle(id: 'tt0000011', kind: TitleKind.series, name: 'First'),
        const ListedTitle(id: 'tt0000012', kind: TitleKind.series, name: 'Second'),
      ];
      return (model: LibraryModel(library: library, log: log, phrases: english), library: library, log: log);
    }

    test('the side bar lists the sections in one order, and what is not made yet takes no press', () {
      final it = library();
      expect(it.model.entries.map((e) => e.called(english.sections)),
          ['Search', 'Home', 'Series', 'Films', 'Anime', 'Settings', 'Who is watching']);
      expect(it.model.entries.map((e) => e.called(romanian.sections)),
          ['Căutare', 'Acasă', 'Seriale', 'Filme', 'Anime', 'Setări', 'Cine se uită']);
      expect(it.model.entries.where((e) => e.isBuilt), [AppSection.home, AppSection.series, AppSection.films, AppSection.anime]);
      expect(it.model.section, AppSection.home);

      it.model.openSideBar();
      for (final entry in [AppSection.search, AppSection.settings, AppSection.whoIsWatching]) {
        expect(it.model.press(entry), isA<NothingYet>());
      }
      expect(it.model.section, AppSection.home);
      expect(it.model.sideBarIsOpen, isTrue);
    });

    test('a press on another section opens it; on the page\'s own, back to the page\'s top', () async {
      final it = library();
      await it.model.page.show();
      final home = it.model.page;
      it.model.page.focus(plugins.titles.last, home.shelves.single);

      it.model.openSideBar();
      final own = it.model.press(AppSection.home) as BackToTheTop;
      expect(own.card, const BrowseCard('collection/new', 'tt0063350'));
      expect(it.model.sideBarIsOpen, isFalse);
      expect(it.model.section, AppSection.home);

      it.model.openSideBar();
      expect((it.model.press(AppSection.series) as Opened).section, AppSection.series);
      expect(it.model.section, AppSection.series);
      expect(it.model.page.page, ShelfPage.series);
      expect(it.model.sideBarIsOpen, isFalse);
      expect(it.log.lines.where((l) => l.contains('side bar')),
          ['home: side bar: home, back to the page\'s top', 'home: side bar: series opened']);

      // A page somebody comes back to is the one they left, at its top.
      it.model.press(AppSection.home);
      expect(identical(it.model.page, home), isTrue);
      expect(it.model.page.focused, it.model.page.firstCard);
    });

    test('right from the side bar gives the focus back to the card it came from', () async {
      final it = library();
      await it.model.page.show();
      it.model.page.focus(plugins.titles.last, it.model.page.shelves.single);
      it.model.openSideBar();
      expect(it.model.closeSideBar(), const BrowseCard('media/out-of-copyright', 'tt0000004'));
      expect(it.model.sideBarIsOpen, isFalse);
    });

    test('Back: the side bar opens on the page\'s own entry; then Home, the side bar still open; then out of the app', () async {
      final it = library();
      await it.model.page.show();
      it.model.press(AppSection.series);
      final series = it.model.page;
      await series.show();
      await series.load(series.visibleRows.single);
      series.focus(series.titles(series.visibleRows.single)!.last, series.visibleRows.single);

      expect(it.model.back(), isA<OpenedTheSideBar>());
      expect(it.model.sideBarIsOpen, isTrue);
      expect(it.model.entry, AppSection.series);
      expect(it.model.section, AppSection.series);

      expect(it.model.back(), isA<WentHome>());
      expect(it.model.section, AppSection.home);
      expect(it.model.sideBarIsOpen, isTrue);
      expect(it.model.entry, AppSection.home);
      expect(it.log.lines.last, 'series: home opened by Back');
      // The page that was left is left at its top.
      expect(series.focused, const BrowseCard('series-popular', 'tt0000011'));

      // From Home's side bar, Back is the system's: out of the app.
      expect(it.model.back(), isA<LeavesTheApp>());
      expect(it.model.back(), isA<LeavesTheApp>());
      expect(it.model.sideBarIsOpen, isTrue);
    });

    test('Back never closes the side bar: from Home, two presses leave the app wherever the focus was', () async {
      final it = library();
      await it.model.page.show();
      final home = it.model.page;
      home.focus(plugins.titles.last, home.shelves.single);
      expect(it.model.back(), isA<OpenedTheSideBar>());
      expect(it.model.back(), isA<LeavesTheApp>());
      // Right gives the focus back to the card it came from.
      expect(it.model.closeSideBar(), const BrowseCard('media/out-of-copyright', 'tt0000004'));
    });

    test('up and down the side bar go over what is not made yet, and stop at its ends', () async {
      final it = library();
      expect(it.model.moveEntry(down: true), isFalse, reason: 'the side bar is closed');
      it.model.press(AppSection.series);
      it.model.openSideBar();
      expect(it.model.entry, AppSection.series);
      expect(it.model.moveEntry(down: false), isTrue);
      expect(it.model.entry, AppSection.home);
      // Over Home stands the search, which is not made.
      expect(it.model.moveEntry(down: false), isFalse);
      expect(it.model.entry, AppSection.home);
      for (final next in [AppSection.series, AppSection.films, AppSection.anime]) {
        expect(it.model.moveEntry(down: true), isTrue);
        expect(it.model.entry, next);
      }
      // Under Anime stand the settings and who is watching, which are not.
      expect(it.model.moveEntry(down: true), isFalse);
      expect(it.model.entry, AppSection.anime);
    });

    test('a library that is left leaves its pages', () async {
      final it = library();
      final home = it.model.page;
      it.model.leave();
      expect(home.hasLeft, isTrue);
    });
  });
}
