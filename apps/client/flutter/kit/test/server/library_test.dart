// What a paired device asks to show its library, against an exchange of
// the test's own: that every way an ask fails is one the pages have a
// sentence for, and carries nothing of what failed.

import 'dart:typed_data';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/failure.dart';
import 'package:ecran_kit/domain/language.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/server/exchange.dart';
import 'package:ecran_kit/server/library.dart';
import 'package:ecran_kit/server/ways.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract.dart' as contract;
import 'ways_test.dart' show Asked, Told, example, failure, json;

void main() {
  final link = ServerLink(
    address: ServerAddress.typed('192.168.1.20'),
    key: Uint8List.fromList(List.generate(91, (i) => i)),
    credential: 'AAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB',
  );

  ({EcranLibrary library, List<Asked> asked, List<String> told}) made(Answer Function(Asked) answers,
      {AppLanguage language = AppLanguage.english}) {
    final over = Told(answers);
    final told = <String>[];
    final ways = EcranWays(open: over, held: (_) => over).on(link, parted: () => told.add('parted'), another: () => told.add('another'));
    return (library: EcranLibrary(ways, language: language), asked: over.asked, told: told);
  }

  Matcher fails(FailureKind kind, {int? number, String? host}) => throwsA(Failure(kind, number: number, host: host));

  test('the words and the pictures are asked for in the language the app speaks', () async {
    final it = made((asked) => asked.url.path.contains('pictures') ? Answer(200, 'image/jpeg', Uint8List.fromList([1, 2, 3])) : json('{}', 500),
        language: AppLanguage.romanian);
    expect(await it.library.picture('tt0063350', Picture.poster), [1, 2, 3]);
    await expectLater(it.library.shelf('series-popular'), fails(FailureKind.status, number: 500));
    await expectLater(it.library.title('tt0063350', TitleKind.film), fails(FailureKind.status, number: 500));
    expect(it.asked.map((a) => a.url.queryParameters['language']), ['ro', 'ro', 'ro']);
  });

  test('a server that took the device back: said as that, and the session is told', () async {
    final it = made((_) => failure('not-paired', 401));
    await expectLater(it.library.rows(), fails(FailureKind.notPaired));
    expect(it.told, ['parted']);
  });

  test('a guest whose time is over, and one who asked too much', () async {
    await expectLater(made((_) => failure('guest-over', 403)).library.rows(), fails(FailureKind.guestOver));
    await expectLater(made((_) => failure('busy', 429)).library.shelves(ShelfPage.home), fails(FailureKind.askedTooMuch));
  });

  test('a server with no catalogue is that, and no failure', () async {
    final it = made((_) => failure('no-catalogue', 404));
    await expectLater(it.library.shelves(ShelfPage.series), throwsA(isA<NoCatalogue>()));
    await expectLater(it.library.shelf('series-popular'), throwsA(isA<NoCatalogue>()));
    await expectLater(it.library.title('tt0063350', TitleKind.film), throwsA(isA<NoCatalogue>()));
    expect(await it.library.picture('tt0063350', Picture.poster), isNull);
  });

  test('a title the server does not know is said as that; any other word is its status', () async {
    await expectLater(made((_) => failure('not-found', 404)).library.title('tt0063350', TitleKind.film), fails(FailureKind.unknownTitle));
    await expectLater(made((_) => failure('not-found', 404)).library.shelf('series-popular'), fails(FailureKind.status, number: 404));
    await expectLater(made((_) => failure('unavailable', 503)).library.rows(), fails(FailureKind.status, number: 503));
    await expectLater(made((_) => failure('a-word-not-known-yet', 400)).library.rows(), fails(FailureKind.status, number: 400));
  });

  test('an answer that is not the contract\'s cannot be read, and neither can one about something else', () async {
    await expectLater(made((_) => json('<html>')).library.rows(), fails(FailureKind.unreadable));
    await expectLater(made((_) => json('{ "rows": "none" }')).library.rows(), fails(FailureKind.unreadable));
    // A shelf's answer names the shelf: another's is none.
    final other = made((_) => example('shelf', examples('shelf').first));
    await expectLater(other.library.shelf('another-shelf-than-was-asked'), fails(FailureKind.unreadable));
  });

  test('a way that fails: how long was waited, that nothing answers, whose certificate, and another server', () async {
    Answer never(Asked _) => throw const TimedOut();
    await expectLater(made(never).library.rows(), fails(FailureKind.timedOut, number: 65));
    await expectLater(made(never).library.shelves(ShelfPage.home), fails(FailureKind.timedOut, number: 30));
    await expectLater(made((_) => throw const Unreachable()).library.rows(), fails(FailureKind.unreachable));
    await expectLater(made((_) => throw const TooLarge()).library.rows(), fails(FailureKind.unreadable));
    await expectLater(
        made((_) => throw const NotSecure('server.example.com')).library.rows(), fails(FailureKind.notSecure, host: 'server.example.com'));
    final strange = made((_) => throw const AnotherKey());
    await expectLater(strange.library.rows(), fails(FailureKind.anotherServer));
    expect(strange.told, ['another']);
  });

  test('a picture that cannot be had is none, and no failure', () async {
    expect(await made((_) => failure('not-found', 404)).library.picture('tt0063350', Picture.poster), isNull);
    expect(await made((_) => throw const Unreachable()).library.picture('tt0063350', Picture.poster), isNull);
    expect(await made((_) => json('{}')).library.picture('tt0063350', Picture.poster), isNull, reason: 'what says it is no picture');
  });

  test('a failure holds no address, no credential and no byte of an answer', () async {
    final it = made((_) => json('{ "error": { "word": "unavailable", "message": "a secret of the answer\'s" } }', 503));
    try {
      await it.library.rows();
      fail('it was answered');
    } on Failure catch (failure) {
      expect('$failure', 'HTTP 503');
      expect((failure.host, failure.number), (null, 503));
    }
  });
}

/// The names of a kind's good examples.
List<String> examples(String kind) => contract.examples(kind, 'good').keys.toList()..sort();
