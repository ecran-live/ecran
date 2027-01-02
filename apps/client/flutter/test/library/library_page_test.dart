// The library under a remote, drawn at a television's size over a
// library of the test's own: the side bar, a page's rows and its large
// preview, where the focus goes at each arrow, what Back does, what is
// asked of the server and when, and the pictures.

import 'dart:async';

import 'package:ecran/app/back.dart';
import 'package:ecran/design/look.dart';
import 'package:ecran/library/library_page.dart';
import 'package:ecran_kit/domain/failure.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

const night = ListedTitle(id: 'tt0063350', kind: TitleKind.film, name: 'Night of the Living Dead', year: 1968);
const collection = ServerRow(id: 'collection/new', name: 'collection', titles: [
  night,
  ListedTitle(id: 'tt0000002', kind: TitleKind.film),
  ListedTitle(id: 'tt0000003', kind: TitleKind.series, name: 'Sherlock Holmes', year: 1954),
]);
const plugins = ServerRow(id: 'media/out-of-copyright', name: 'Out of copyright', titles: [
  ListedTitle(id: 'tt0000011', kind: TitleKind.film, name: 'Nosferatu', year: 1922, here: false),
  ListedTitle(id: 'tt0000012', kind: TitleKind.film, name: 'Metropolis'),
]);

NamedShelf named(String id, TitleKind kind, String order) => NamedShelf(id: id, kind: kind, order: order);

/// The smallest picture there is: one clear point, as a PNG.
final Uint8List point = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, //
  0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63,
  0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60,
  0x82,
]);

void main() {
  late Fakes fakes;
  late Backs backs;
  final link = linkTo('192.168.1.20', name: 'Ecran');

  /// Lets what was asked be answered, and what moves come to rest.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> open(WidgetTester tester) async {
    backs = await show(tester, LibraryPage(root: fakes.root, link: link));
    await settle(tester);
  }

  Future<void> arrow(WidgetTester tester, LogicalKeyboardKey key, [int times = 1]) async {
    for (var time = 0; time < times; time++) {
      await press(tester, key);
    }
    await settle(tester);
  }

  Future<void> left(WidgetTester tester, [int times = 1]) => arrow(tester, LogicalKeyboardKey.arrowLeft, times);
  Future<void> right(WidgetTester tester, [int times = 1]) => arrow(tester, LogicalKeyboardKey.arrowRight, times);
  Future<void> downwards(WidgetTester tester, [int times = 1]) => arrow(tester, LogicalKeyboardKey.arrowDown, times);
  Future<void> upwards(WidgetTester tester, [int times = 1]) => arrow(tester, LogicalKeyboardKey.arrowUp, times);
  Future<void> select(WidgetTester tester) async {
    await centre(tester);
    await settle(tester);
  }

  Future<bool> back(WidgetTester tester) async {
    final took = backs.back();
    await settle(tester);
    return took;
  }

  /// The card the focus is drawn around, as `row.title`; null: none.
  String? cardUnderTheFocus() {
    final drawn = find.byKey(const ValueKey('focus')).evaluate();
    if (drawn.isEmpty) return null;
    expect(drawn, hasLength(1));
    String? name;
    drawn.single.visitAncestorElements((element) {
      final key = element.widget.key;
      if (key is ValueKey<String> && key.value.startsWith('card.')) {
        name = key.value.substring(5);
        return false;
      }
      return true;
    });
    return name;
  }

  /// The side bar's entry the focus is drawn on; null: the side bar is
  /// closed.
  String? entryUnderTheFocus(WidgetTester tester) {
    final drawn = find.byKey(const ValueKey('sidebar.focus'));
    if (drawn.evaluate().isEmpty) return null;
    return tester.widget<Text>(find.descendant(of: drawn, matching: find.byType(Text))).data;
  }

  Finder card(String row, String title) => find.byKey(ValueKey('card.$row.$title'));
  bool shows(String name) => find.byKey(ValueKey(name)).evaluate().isNotEmpty;
  Iterable<String> askedFor(String what) => fakes.library.asked.where((ask) => ask.startsWith(what));

  setUp(() {
    fakes = Fakes();
    fakes.library.serverRows = const ServerRows(rows: [collection, plugins], partial: false);
    fakes.library.named[ShelfPage.home] = [
      named('series-trending', TitleKind.series, 'trending'),
      named('movies-trending', TitleKind.film, 'trending'),
    ];
    fakes.library.shelfTitles['series-trending'] = [const ListedTitle(id: 'tt0000031', kind: TitleKind.series, name: 'A series')];
    fakes.library.shelfTitles['movies-trending'] = [film('tt0000041', name: 'A film')];
    fakes.library.named[ShelfPage.series] = [named('series-popular', TitleKind.series, 'popular')];
    fakes.library.shelfTitles['series-popular'] = [
      const ListedTitle(id: 'tt0000051', kind: TitleKind.series, name: 'First'),
      const ListedTitle(id: 'tt0000052', kind: TitleKind.series, name: 'Second'),
    ];
  });

  group('Home', () {
    testWidgets('has the server\'s rows under the app\'s words for them, its first card under the focus and shown large', (tester) async {
      await open(tester);
      expect(said(tester, 'heading.collection/new'), 'My collection');
      expect(said(tester, 'heading.media/out-of-copyright'), 'Out of copyright');
      expect(cardUnderTheFocus(), 'collection/new.tt0063350');
      expect(said(tester, 'preview.name'), 'Night of the Living Dead');
      expect(said(tester, 'preview.facts'), '1968');
      expect(entryUnderTheFocus(tester), isNull);
      // The first row stands right under the preview, beside the side bar.
      expect(tester.getTopLeft(find.byKey(const ValueKey('row.collection/new'))), const Offset(Look.rail, Look.preview));
    });

    testWidgets('what the server says of a title on the screen is shown large: its words, its rating as the language writes one', (tester) async {
      fakes = Fakes(language: AppLanguage.romanian);
      fakes.library.serverRows = const ServerRows(rows: [collection], partial: false);
      fakes.library.details['tt0063350'] = const ListedTitle(
        id: 'tt0063350',
        kind: TitleKind.film,
        name: 'Noaptea morților vii',
        year: 1968,
        rating: 7.64,
        words: 'Câțiva oameni se ascund într-o fermă.',
      );
      await open(tester);
      expect(said(tester, 'heading.collection/new'), 'Colecția mea');
      expect(said(tester, 'preview.name'), 'Noaptea morților vii');
      expect(said(tester, 'preview.facts'), '1968 · 7,6');
      expect(said(tester, 'preview.words'), 'Câțiva oameni se ascund într-o fermă.');
    });

    testWidgets('right and left go along a row, the preview follows, and the row is drawn from the card under the focus', (tester) async {
      await open(tester);
      await right(tester, 2);
      expect(cardUnderTheFocus(), 'collection/new.tt0000003');
      expect(said(tester, 'preview.name'), 'Sherlock Holmes');
      expect(tester.getTopLeft(card('collection/new', 'tt0000003')).dx, Look.rail + Look.pageLeft);
      // At the row's end, right is nothing.
      await right(tester);
      expect(cardUnderTheFocus(), 'collection/new.tt0000003');
      await left(tester);
      expect(cardUnderTheFocus(), 'collection/new.tt0000002');
      expect(tester.getTopLeft(card('collection/new', 'tt0000002')).dx, Look.rail + Look.pageLeft);
      expect(entryUnderTheFocus(tester), isNull);
    });

    testWidgets('down goes to the next row, which then stands first under the preview, and up comes back to the card that was left', (tester) async {
      await open(tester);
      await right(tester);
      await downwards(tester);
      expect(cardUnderTheFocus(), 'media/out-of-copyright.tt0000011');
      expect(tester.getTopLeft(find.byKey(const ValueKey('row.media/out-of-copyright'))).dy, Look.preview);
      expect(shows('row.collection/new'), isFalse, reason: 'the row above is off the screen');
      await upwards(tester);
      expect(cardUnderTheFocus(), 'collection/new.tt0000002');
      expect(tester.getTopLeft(find.byKey(const ValueKey('row.collection/new'))).dy, Look.preview);
      // Over the first row there is nothing.
      await upwards(tester);
      expect(cardUnderTheFocus(), 'collection/new.tt0000002');
    });

    testWidgets('a title the server has nothing of yet is dimmed, and the preview says so', (tester) async {
      await open(tester);
      await downwards(tester);
      expect(said(tester, 'preview.facts'), '1922 · Not here yet');
      double dimmed(String title) => tester
          .widget<Opacity>(find.descendant(of: card('media/out-of-copyright', title), matching: find.byType(Opacity)))
          .opacity;
      expect(dimmed('tt0000011'), lessThan(1));
      expect(dimmed('tt0000012'), 1);
    });

    testWidgets('a shelf is asked for when it comes onto the screen, and not before', (tester) async {
      fakes.library.named[ShelfPage.home] = [
        named('series-trending', TitleKind.series, 'trending'),
        named('movies-trending', TitleKind.film, 'trending'),
        named('series-popular', TitleKind.series, 'popular'),
        named('movies-popular', TitleKind.film, 'popular'),
      ];
      fakes.library.shelfTitles['movies-popular'] = [film('tt0000061', name: 'Popular')];
      await open(tester);
      // The shelves were named before the server's rows came: the three
      // that were then on the screen are asked for, the fourth is not.
      expect(askedFor('shelf ').toSet(), {'shelf series-trending', 'shelf movies-trending', 'shelf series-popular'});
      expect(said(tester, 'heading.series-trending'), 'Trending series this week');
      // The server's two rows, then the shelves: the fourth comes onto
      // the screen when the focus is two rows over it.
      await downwards(tester, 2);
      expect(cardUnderTheFocus(), 'series-trending.tt0000031');
      expect(askedFor('shelf '), hasLength(3));
      await downwards(tester);
      expect(cardUnderTheFocus(), 'movies-trending.tt0000041');
      expect(askedFor('shelf '), hasLength(4));
      expect(askedFor('shelf ').last, 'shelf movies-popular');
    });

    testWidgets('only what is on the screen is built and asked about: a row of a hundred costs a screen of it', (tester) async {
      fakes.library.serverRows = ServerRows(rows: [
        ServerRow(id: 'media/many', name: 'Many', titles: [for (var n = 0; n < 100; n++) film('tt${1000000 + n}', name: 'Film $n')]),
      ], partial: false);
      await open(tester);
      int built() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('card.media/many.')).evaluate().length;
      expect(built(), lessThanOrEqualTo(Look.postersInView + 1));
      expect(askedFor('title '), hasLength(Look.postersInView));
      await right(tester, 40);
      expect(cardUnderTheFocus(), 'media/many.tt1000040');
      expect(built(), lessThanOrEqualTo(Look.postersInView + 1));
      expect(askedFor('title '), hasLength(Look.postersInView + 40));
    });

    testWidgets('the server\'s rows are asked for again when somebody comes back to the app', (tester) async {
      await open(tester);
      expect(askedFor('rows'), hasLength(1));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(askedFor('rows'), hasLength(2));
      expect(askedFor('shelves home'), hasLength(1), reason: 'which shelves there are is asked once');
    });
  });

  group('the side bar', () {
    testWidgets('left of a row\'s first card opens it on the page\'s own entry, and right gives the focus back to the card', (tester) async {
      await open(tester);
      await downwards(tester);
      await left(tester);
      expect(entryUnderTheFocus(tester), 'Home');
      expect(cardUnderTheFocus(), isNull, reason: 'one thing has the focus');
      // Left again is nothing.
      await left(tester);
      expect(entryUnderTheFocus(tester), 'Home');
      await right(tester);
      expect(entryUnderTheFocus(tester), isNull);
      expect(cardUnderTheFocus(), 'media/out-of-copyright.tt0000011');
    });

    testWidgets('a held left arrow comes to a row\'s first card and opens nothing', (tester) async {
      await open(tester);
      await right(tester, 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      for (var time = 0; time < 5; time++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await settle(tester);
      expect(cardUnderTheFocus(), 'collection/new.tt0063350');
      expect(entryUnderTheFocus(tester), isNull);
      // The next press is the side bar's.
      await left(tester);
      expect(entryUnderTheFocus(tester), 'Home');
    });

    testWidgets('up and down go over what is not made yet; the centre opens a section, whose page is then asked for', (tester) async {
      await open(tester);
      await left(tester);
      await upwards(tester);
      expect(entryUnderTheFocus(tester), 'Home', reason: 'the search over it is not made');
      await downwards(tester);
      expect(entryUnderTheFocus(tester), 'Series');
      expect(askedFor('shelves series'), isEmpty, reason: 'a section is asked for when it is opened');
      await select(tester);
      expect(entryUnderTheFocus(tester), isNull);
      expect(askedFor('shelves series'), hasLength(1));
      expect(said(tester, 'heading.series-popular'), 'Popular');
      expect(cardUnderTheFocus(), 'series-popular.tt0000051');
      expect(said(tester, 'preview.name'), 'First');
      expect(shows('page.series'), isTrue);
      expect(shows('page.home'), isFalse);
    });

    testWidgets('the centre on the page\'s own entry goes back to the page\'s top', (tester) async {
      await open(tester);
      await downwards(tester);
      await right(tester);
      await left(tester, 2);
      expect(entryUnderTheFocus(tester), 'Home');
      await select(tester);
      expect(entryUnderTheFocus(tester), isNull);
      expect(cardUnderTheFocus(), 'collection/new.tt0063350');
      expect(said(tester, 'preview.name'), 'Night of the Living Dead');
      expect(tester.getTopLeft(find.byKey(const ValueKey('row.collection/new'))).dy, Look.preview);
    });

    for (final (phrases, names) in [
      (english, ['Search', 'Home', 'Series', 'Films', 'Anime', 'Settings', 'Who is watching']),
      (romanian, ['Căutare', 'Acasă', 'Seriale', 'Filme', 'Anime', 'Setări', 'Cine se uită']),
    ]) {
      testWidgets('lists every section by its name, inside its own width, in ${phrases.language.name}', (tester) async {
        fakes = Fakes(language: phrases.language);
        await open(tester);
        await left(tester);
        for (final (at, section) in ['search', 'home', 'series', 'films', 'anime', 'settings', 'whoIsWatching'].indexed) {
          expect(said(tester, 'sidebar.$section'), names[at]);
          expect(tester.getRect(find.byKey(ValueKey('sidebar.$section'))).right, lessThanOrEqualTo(Look.railOpen));
        }
      });
    }
  });

  group('Back', () {
    testWidgets('opens the side bar on the page\'s own entry; then Home, the side bar still open; then leaves the app', (tester) async {
      await open(tester);
      await left(tester);
      await downwards(tester);
      await select(tester);
      expect(shows('page.series'), isTrue);
      await right(tester);
      fakes.library.asked.clear();

      expect(await back(tester), isTrue);
      expect(entryUnderTheFocus(tester), 'Series');
      expect(shows('page.series'), isTrue);

      expect(await back(tester), isTrue);
      expect(shows('page.home'), isTrue);
      expect(entryUnderTheFocus(tester), 'Home');
      expect(askedFor('rows'), hasLength(1), reason: 'Home is asked for at every return to it');

      expect(await back(tester), isFalse, reason: 'the app is left');
      expect(await back(tester), isFalse);
    });

    testWidgets('never closes the side bar: from a poster of Home, two presses leave the app', (tester) async {
      await open(tester);
      await downwards(tester);
      await right(tester);
      expect(await back(tester), isTrue);
      expect(entryUnderTheFocus(tester), 'Home');
      expect(await back(tester), isFalse);
      expect(entryUnderTheFocus(tester), 'Home');
    });
  });

  group('a page with nothing to show', () {
    for (final phrases in [english, romanian]) {
      testWidgets('on a server with no catalogue Series says one sentence, which fits, and its one button asks again, in ${phrases.language.name}',
          (tester) async {
        fakes = Fakes(language: phrases.language);
        fakes.library.serverRows = const ServerRows(rows: [collection], partial: false);
        await open(tester);
        await left(tester);
        await downwards(tester);
        await select(tester);
        expect(said(tester, 'problem.headline'), phrases.failures.noCatalogue);
        expect(said(tester, 'problem.why'), phrases.failures.noCatalogueWhatToDo);
        expect(cardUnderTheFocus(), isNull);
        expect(askedFor('shelves series'), hasLength(1));

        // Its owner gave the server a key since.
        fakes.library.named[ShelfPage.series] = [named('series-popular', TitleKind.series, 'popular')];
        fakes.library.shelfTitles['series-popular'] = [const ListedTitle(id: 'tt0000051', kind: TitleKind.series, name: 'First')];
        await select(tester);
        expect(askedFor('shelves series'), hasLength(2));
        expect(shows('problem.headline'), isFalse);
        expect(cardUnderTheFocus(), 'series-popular.tt0000051');
      });
    }

    testWidgets('a server that cannot be reached is said with its reason; left and Back still open the side bar', (tester) async {
      fakes.library.serverRows = const Failure(FailureKind.unreachable);
      fakes.library.named[ShelfPage.home] = const Failure(FailureKind.timedOut, number: 30);
      await open(tester);
      expect(said(tester, 'problem.headline'), 'The catalogue could not be reached');
      expect(said(tester, 'problem.why'), 'The server did not answer within 30 s.');
      await left(tester);
      expect(entryUnderTheFocus(tester), 'Home');
      await right(tester);
      expect(entryUnderTheFocus(tester), isNull);
      expect(await back(tester), isTrue);
      expect(entryUnderTheFocus(tester), 'Home');
    });
  });

  group('the pictures', () {
    const withPictures = ServerRow(id: 'collection/new', name: 'collection', titles: [
      ListedTitle(id: 'tt0063350', kind: TitleKind.film, name: 'Night of the Living Dead', pictures: {Picture.poster, Picture.wide}),
      ListedTitle(id: 'tt0000002', kind: TitleKind.film, name: 'No picture'),
      ListedTitle(id: 'tt0000003', kind: TitleKind.film, name: 'A poster alone', pictures: {Picture.poster}),
    ]);

    testWidgets('a poster is the title\'s picture where the server says it has one, drawn from its bytes; and its name where it has none',
        (tester) async {
      fakes.library.serverRows = const ServerRows(rows: [withPictures], partial: false);
      fakes.pictures.has['tt0063350 poster'] = point;
      await open(tester);
      // Asked by the title's id, and for no title that has none.
      expect(fakes.pictures.asked.where((ask) => ask.endsWith('poster')).toSet(), {'tt0063350 poster', 'tt0000003 poster'});
      Finder picture(String title) => find.descendant(of: card('collection/new', title), matching: find.byType(Image));
      final drawn = tester.widget<Image>(picture('tt0063350')).image;
      expect(drawn, isA<ResizeImage>());
      expect(((drawn as ResizeImage).imageProvider as MemoryImage).bytes, point);
      // What the server has no picture of, and what it sent none for,
      // are the title's name on a plain ground.
      expect(picture('tt0000002'), findsNothing);
      expect(picture('tt0000003'), findsNothing);
      expect(find.descendant(of: card('collection/new', 'tt0000002'), matching: find.text('No picture')), findsOneWidget);
    });

    testWidgets('the preview has the wide picture of the title under the focus, and never another title\'s', (tester) async {
      fakes.library.serverRows = const ServerRows(rows: [withPictures], partial: false);
      fakes.pictures.has['tt0063350 wide'] = point;
      await open(tester);
      expect(fakes.pictures.asked, contains('tt0063350 wide'));
      expect(find.descendant(of: find.byKey(const ValueKey('preview.picture')), matching: find.byType(Image)), findsOneWidget);
      await right(tester);
      expect(said(tester, 'preview.name'), 'No picture');
      expect(find.descendant(of: find.byKey(const ValueKey('page.home')), matching: find.byType(Image)).evaluate().where((image) {
        var inThePreview = false;
        image.visitAncestorElements((element) {
          if (element.widget.key == const ValueKey('preview.picture')) inThePreview = true;
          return !inThePreview;
        });
        return inThePreview;
      }), isEmpty);
      expect(fakes.pictures.asked.where((ask) => ask.endsWith('wide')), ['tt0063350 wide'], reason: 'a wide picture is asked of a title that has one');
    });
  });

  group('the pictures of two titles', () {
    const both = ServerRow(id: 'collection/new', name: 'collection', titles: [
      ListedTitle(id: 'tt0000071', kind: TitleKind.film, name: 'One', pictures: {Picture.wide}),
      ListedTitle(id: 'tt0000072', kind: TitleKind.film, name: 'Two', pictures: {Picture.wide}),
    ]);
    final other = Uint8List.fromList([...point]);

    Uint8List? inThePreview(WidgetTester tester) {
      final drawn = find.descendant(of: find.byKey(const ValueKey('preview.picture')), matching: find.byType(Image));
      if (drawn.evaluate().isEmpty) return null;
      return ((tester.widget<Image>(drawn).image as ResizeImage).imageProvider as MemoryImage).bytes;
    }

    testWidgets('the focus moves to another title: its picture is asked for, and the one before is gone at once', (tester) async {
      fakes.library.serverRows = const ServerRows(rows: [both], partial: false);
      fakes.pictures.has['tt0000071 wide'] = point;
      fakes.pictures.later['tt0000072 wide'] = Completer();
      await open(tester);
      expect(inThePreview(tester), same(point));
      await right(tester);
      expect(said(tester, 'preview.name'), 'Two');
      expect(inThePreview(tester), isNull, reason: 'another title\'s picture never stands in a title\'s place');
      fakes.pictures.later['tt0000072 wide']!.complete(other);
      await settle(tester);
      expect(inThePreview(tester), same(other));
    });

    testWidgets('a picture that comes after the focus has moved on is drawn nowhere', (tester) async {
      fakes.library.serverRows = const ServerRows(rows: [both], partial: false);
      fakes.pictures.later['tt0000071 wide'] = Completer();
      fakes.pictures.has['tt0000072 wide'] = other;
      await open(tester);
      await right(tester);
      expect(inThePreview(tester), same(other));
      fakes.pictures.later['tt0000071 wide']!.complete(point);
      await settle(tester);
      expect(inThePreview(tester), same(other));
    });
  });

  testWidgets('a held centre is one press: the page\'s one button asks once', (tester) async {
    fakes.library.serverRows = const Failure(FailureKind.unreachable);
    fakes.library.named[ShelfPage.home] = const Failure(FailureKind.timedOut, number: 30);
    await open(tester);
    fakes.library.asked.clear();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    for (var time = 0; time < 5; time++) {
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.select);
      await tester.pump();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await settle(tester);
    expect(askedFor('shelves home'), hasLength(1));
  });

  for (final phrases in [english, romanian]) {
    testWidgets('everything fits a television at the longest names, in ${phrases.language.name}', (tester) async {
      fakes = Fakes(language: phrases.language);
      final long = 'A name that goes on and on ' * 8;
      fakes.library.serverRows = ServerRows(rows: [
        ServerRow(id: 'collection/new', name: 'collection', titles: [
          ListedTitle(id: 'tt0000001', kind: TitleKind.film, name: long, year: 2027, rating: 9.9, here: false, words: long * 6),
          for (var n = 2; n < 30; n++) ListedTitle(id: 'tt000000$n', kind: TitleKind.series, name: long),
        ]),
        ServerRow(id: 'media/long', name: long, titles: [film('tt0000090', name: long)]),
      ], partial: false);
      fakes.library.named[ShelfPage.home] = [
        const NamedShelf(id: 'a', kind: TitleKind.series, order: 'popular', genre: 'action-adventure'),
        const NamedShelf(id: 'b', kind: TitleKind.film, order: 'top-rated'),
      ];
      fakes.library.shelfTitles['a'] = [film('tt0000091', name: long)];
      await open(tester);
      expect(said(tester, 'preview.facts'), contains(phrases.browse.notHereYet));
      await right(tester, 3);
      await downwards(tester);
      await left(tester);
      expect(entryUnderTheFocus(tester), phrases.sections.home);
    });
  }
}
