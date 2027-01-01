// The kit's ways to a server, against a real one: the repository's own
// stage (`apps/server/core/cmd/ecran-stage`), which is the server itself
// and the stand-in plugin on this machine alone, with a control that
// types a pairing's code as the owner would at the server's page.
//
// **Whoever runs these tests starts it, and says where it is** in two
// variables of the environment (`tool/kit-against-a-stage.sh` does both).
// Without them there is no stage and nothing here is run: `flutter test`
// by itself starts nothing and asks nobody. A third variable says that
// the stage's server was given no key for its catalogue, a fourth that
// it was left at its first start.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/code.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/pairing/pairing.dart';
import 'package:ecran_kit/server/exchange.dart';
import 'package:ecran_kit/server/ways.dart';
import 'package:flutter_test/flutter_test.dart';

final String? server = Platform.environment['ECRAN_STAGE_SERVER'];
final String? control = Platform.environment['ECRAN_STAGE_CONTROL'];
final bool keyless = Platform.environment['ECRAN_STAGE_KEYLESS'] == '1';
final bool noOwner = Platform.environment['ECRAN_STAGE_NO_OWNER'] == '1';

/// The owner types the code a device shows, at the server's own page: the
/// server's status, 303 where it took the code.
Future<int> type(PairingCode code) async {
  final client = HttpClient();
  final request = await client.getUrl(Uri.parse('http://$control/pair?code=${code.digits}'));
  final answer = await request.close();
  final said = await utf8.decodeStream(answer);
  client.close();
  return int.tryParse(said.trim()) ?? 0;
}

/// A device paired with the stage: a code made here and typed by the
/// stage as the server's owner.
Future<ServerLink> join(EcranWays ways, ServerAddress at, String name) async {
  final code = PairingCode.make();
  final ask = PairingAsk(code.digits);
  expect(await ways.ask(at, ask), isA<PairingWaits>());
  expect(await type(code), 303);
  final answer = await ways.ask(at, ask);
  final answered = answer as PairingAnswered;
  final session = ask.hear(answered.message, answered.proof);
  return ways.prove(at, ask, session, name: name, platform: 'androidtv');
}

void main() {
  final none = server == null || control == null ? 'no stage: tool/kit-against-a-stage.sh starts one' : null;
  final ways = EcranWays.overSockets(userAgent: 'EcranKit-tests');
  final at = none == null ? ServerAddress.typed(server!) : ServerAddress.typed('127.0.0.1');

  group('a server with its owner and a catalogue', () {
    late ServerLink link;
    late PairedWays paired;

    setUpAll(() async {
      link = await join(ways, at, 'The kit\'s tests');
      paired = ways.on(link);
    });

    test('it says what it is, and that it has an owner', () async {
      await ways.look(at);
      expect(await ways.firstStart(at), FirstStart.owned);
    });

    test('a device paired by a code is known to its server, over a connection held to its key', () async {
      final device = await paired.device();
      expect(device.name, 'The kit\'s tests');
      expect(device.platform, 'androidtv');
      expect(device.isAGuests, isFalse);
    });

    test('whoever shows another key is sent nothing, and the device hears of it', () async {
      var another = 0;
      final wrong = Uint8List.fromList(link.key)..[link.key.length - 1] ^= 1;
      final other = ways.on(ServerLink(address: link.address, key: wrong, credential: link.credential), another: () => another++);
      await expectLater(other.device(), throwsA(isA<AnotherKey>()));
      expect(another, 1);
      other.close();
    });

    test('a credential that is no device\'s is told so, by the word and its status', () async {
      var parted = 0;
      final parts = link.credential.split('.');
      final flipped = '${parts[0]}.${parts[1].substring(0, 42)}${parts[1].endsWith('A') ? 'B' : 'A'}';
      final other = ways.on(ServerLink(address: link.address, key: link.key, credential: flipped), parted: () => parted++);
      await expectLater(
        other.device(),
        throwsA(isA<Refusal>().having((r) => r.status, 'status', 401).having((r) => r.word, 'word', ServerWord.notPaired)),
      );
      expect(parted, 1);
      other.close();
    });

    test('a paired device is not answered in the clear', () async {
      final clear = SocketExchange(userAgent: 'EcranKit-tests');
      final answer = await clear.send('GET', at.url('/v1/device'), headers: {'Authorization': 'Bearer ${link.credential}'});
      expect(answer.status, isNot(200));
      expect(utf8.decode(answer.body), contains(ServerWord.notEncrypted));
      clear.close();
    });

    test('the server\'s own rows: its collection\'s and its plugin\'s', () async {
      final rows = await paired.rows();
      expect(rows.rows.where((r) => r.isTheCollections), isNotEmpty);
      expect(rows.rows.where((r) => !r.isTheCollections), isNotEmpty);
      expect(rows.rows.expand((r) => r.titles), isNotEmpty);
    });

    test('the shelves of each page, a shelf\'s titles, a title and its picture', () async {
      for (final page in ShelfPage.values) {
        expect(await paired.shelves(page), isNotEmpty, reason: page.word);
      }
      final home = await paired.shelves(ShelfPage.home);
      final shelf = await paired.shelf(home.first.id, language: 'en');
      expect(shelf.id, home.first.id);
      expect(shelf.titles, isNotEmpty);

      final listed = shelf.titles.first;
      final detail = await paired.title(listed.id, listed.kind, language: 'en');
      expect(detail.title.id, listed.id);
      expect(detail.title.name, isNotEmpty);
      for (final which in detail.title.pictures) {
        final picture = await paired.picture(listed.id, which, language: 'en');
        expect(picture.bytes, isNotEmpty);
      }
    });

    tearDownAll(() => paired.close());
  }, skip: none ?? (keyless || noOwner ? 'another stage\'s' : null));

  group('a server whose owner gave it no key', () {
    late PairedWays paired;

    setUpAll(() async => paired = ways.on(await join(ways, at, 'The kit\'s tests, with no catalogue')));

    test('it names no shelves and says that it has no catalogue', () async {
      for (final page in ShelfPage.values) {
        await expectLater(paired.shelves(page), throwsA(isA<NoCatalogue>()), reason: page.word);
      }
      await expectLater(paired.shelf('series-popular', language: 'en'), throwsA(isA<NoCatalogue>()));
    });

    test('of a title its folders hold it says the name and the year, and of another that it has no catalogue', () async {
      final rows = await paired.rows();
      expect(rows.rows.where((r) => r.isTheCollections), isNotEmpty);
      final film = await paired.title('tt0063350', TitleKind.film, language: 'en');
      expect(film.title.name, 'Night of the Living Dead');
      expect(film.title.year, 1968);
      expect(film.title.pictures, isEmpty);
      expect(film.title.words, isNull);
      await expectLater(paired.title('tt0108778', TitleKind.series, language: 'en'), throwsA(isA<NoCatalogue>()));
    });

    tearDownAll(() => paired.close());
  }, skip: none ?? (keyless ? null : 'another stage\'s'));

  group('a server left at its first start', () {
    test('it says that it has no owner, to an app at home', () async {
      await ways.look(at);
      expect(await ways.firstStart(at), FirstStart.open);
    });
  }, skip: none ?? (noOwner ? null : 'another stage\'s'));
}
