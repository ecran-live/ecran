// The ways to a server, against an exchange of the test's own that
// answers with the contract's example files: what is asked and where,
// that the credential is in its header alone, and what each refusal is.

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/server/exchange.dart';
import 'package:ecran_kit/server/ways.dart';
import 'package:ecran_kit/server/wire.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract.dart';

class Asked {
  Asked(this.method, this.url, this.headers);
  final String method;
  final Uri url;
  final Map<String, String> headers;
}

/// An exchange that answers what a test tells it to, and keeps what it
/// was asked.
class Told implements Exchange {
  Told(this.answers, {this.heldTo});
  final Answer Function(Asked) answers;
  final Uint8List? heldTo;
  final List<Asked> asked = [];
  bool closed = false;

  @override
  Future<Answer> send(String method, Uri url,
      {Map<String, String> headers = const {}, List<int>? body, Duration timeout = const Duration(seconds: 10), int most = 4 << 20}) async {
    final one = Asked(method, url, headers);
    asked.add(one);
    return answers(one);
  }

  @override
  void close() => closed = true;
}

Answer json(String body, [int status = 200]) => Answer(status, 'application/json', utf8.encode(body));
Answer example(String kind, String name) => json(examples(kind, 'good')[name]!);
Answer failure(String word, int status) => json(examples('failure', 'good')[word]!, status);

void main() {
  final home = ServerAddress.typed('192.168.1.20');
  final named = ServerAddress.typed('https://server.example.com');
  final key = Uint8List.fromList(List.generate(91, (i) => i));
  const credential = 'AAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';

  ({EcranWays ways, Told open, List<Told> held}) made(Answer Function(Asked) answers) {
    final open = Told(answers);
    final held = <Told>[];
    final ways = EcranWays(
      open: open,
      held: (key) {
        held.add(Told(answers, heldTo: key));
        return held.last;
      },
    );
    return (ways: ways, open: open, held: held);
  }

  test('a server is asked what it is, over plain HTTP at home', () async {
    final it = made((_) => example('server', 'a-server'));
    await it.ways.look(home);
    expect(it.open.asked.single.url.toString(), 'http://192.168.1.20:32726/v1/server');
    expect(it.held, isEmpty);
  });

  test('what answers and is no Ecran server is none, and one of another contract says so', () async {
    for (final answer in [json('<html>', 200), json('{}', 200), example('device', 'a-television'), failure('not-found', 404)]) {
      await expectLater(made((_) => answer).ways.look(home), throwsA(isA<NoServerThere>()));
    }
    final other = json('{"product":"ecran","contract":["v2"]}');
    await expectLater(made((_) => other).ways.look(home), throwsA(isA<SpeaksAnother>()));
  });

  test('a server says where it stands with its owner', () async {
    final it = made((_) => example('first-start', 'open'));
    expect(await it.ways.firstStart(home), FirstStart.open);
    expect(it.open.asked.single.url.path, '/v1/first-start');
    await expectLater(made((_) => failure('not-found', 404)).ways.firstStart(home), throwsA(isA<Refusal>()));
  });

  test('at home a paired device asks over the exchange held to its key, at the same port, encrypted', () async {
    final it = made((asked) => asked.url.path == '/v1/rows' ? example('rows', 'a-row') : example('device', 'a-television'));
    final paired = it.ways.on(ServerLink(address: ServerAddress.typed('192.168.1.20:8080'), key: key, credential: credential));
    await paired.device();
    await paired.rows();
    expect(it.open.asked, isEmpty);
    expect(it.held.single.heldTo, key);
    expect(it.held.single.asked.map((a) => '${a.url}'), ['https://192.168.1.20:8080/v1/device', 'https://192.168.1.20:8080/v1/rows']);
    paired.close();
    expect(it.held.single.closed, isTrue);
  });

  test('at a name with a certificate the system judges it, and the exchange is not ended with the link', () async {
    final it = made((_) => example('device', 'a-television'));
    final paired = it.ways.on(ServerLink(address: named, key: key, credential: credential));
    await paired.device();
    expect(it.held, isEmpty);
    expect(it.open.asked.single.url.toString(), 'https://server.example.com/v1/device');
    paired.close();
    expect(it.open.closed, isFalse);
  });

  test('the credential is in one header, and in no address', () async {
    final it = made((asked) => switch (asked.url.path) {
          '/v1/shelves' => example('shelves', 'the-home-page'),
          '/v1/titles/tt0063350' => example('title', 'a-film'),
          '/v1/pictures/tt0063350/poster' => Answer(200, 'image/jpeg', Uint8List(3)),
          _ => example('shelf', 'a-shelf'),
        });
    final paired = it.ways.on(ServerLink(address: home, key: key, credential: credential));
    await paired.shelves(ShelfPage.home);
    await paired.shelf('movies-trending', language: 'ro');
    await paired.title('tt0063350', TitleKind.film, language: 'en');
    await paired.picture('tt0063350', Picture.poster, language: 'en');
    final asked = it.held.single.asked;
    expect(asked.map((a) => '${a.url.path}?${a.url.query}'), [
      '/v1/shelves?page=home',
      '/v1/shelves/movies-trending?language=ro',
      '/v1/titles/tt0063350?kind=movie&language=en',
      '/v1/pictures/tt0063350/poster?language=en',
    ]);
    for (final one in asked) {
      expect(one.headers['Authorization'], 'Bearer $credential');
      expect('${one.url}', isNot(contains('AAAA')));
    }
    expect('${ServerLink(address: home, key: key, credential: credential)}', 'server 192.168.1.20');
  });

  test('what is no id is sent to nobody', () async {
    final it = made((_) => example('shelf', 'a-shelf'));
    final paired = it.ways.on(ServerLink(address: home, key: key, credential: credential));
    await expectLater(paired.shelf('../device', language: 'en'), throwsA(isA<NotTheContract>()));
    await expectLater(paired.shelf('movies-new', language: 'english'), throwsA(isA<NotTheContract>()));
    await expectLater(paired.title('tt1/../x', TitleKind.film, language: 'en'), throwsA(isA<NotTheContract>()));
    await expectLater(paired.picture('nm0000001', Picture.wide, language: 'en'), throwsA(isA<NotTheContract>()));
    expect(it.held.single.asked, isEmpty);
  });

  test('only "not-paired" with its 401 says the device was taken back', () async {
    for (final (answer, parts) in [
      (failure('not-paired', 401), true),
      (failure('not-paired', 403), false),
      (json('<html>Sign in</html>', 401), false),
      (failure('guest-over', 403), false),
      (failure('unavailable', 503), false),
    ]) {
      var parted = 0;
      final paired = made((_) => answer).ways.on(ServerLink(address: home, key: key, credential: credential), parted: () => parted++);
      await expectLater(paired.rows(), throwsA(isA<Refusal>()));
      expect(parted, parts ? 1 : 0);
    }
  });

  test('a server with no catalogue says so of a shelf, a title and a picture', () async {
    final paired = made((_) => failure('no-catalogue', 404)).ways.on(ServerLink(address: home, key: key, credential: credential));
    await expectLater(paired.shelves(ShelfPage.series), throwsA(isA<NoCatalogue>()));
    await expectLater(paired.shelf('series-popular', language: 'en'), throwsA(isA<NoCatalogue>()));
    await expectLater(paired.title('tt0063350', TitleKind.film, language: 'en'), throwsA(isA<NoCatalogue>()));
    await expectLater(paired.picture('tt0063350', Picture.wide, language: 'en'), throwsA(isA<NoCatalogue>()));
  });

  test('what says it is no picture is none', () async {
    final paired = made((_) => Answer(200, 'text/html', Uint8List(3))).ways.on(ServerLink(address: home, key: key, credential: credential));
    await expectLater(paired.picture('tt0063350', Picture.poster, language: 'en'), throwsA(isA<Refusal>()));
  });

  test('another server at the address is told of, once it is met', () async {
    var another = 0;
    final ways = EcranWays(open: Told((_) => json('{}')), held: (_) => Told((_) => throw const AnotherKey()));
    final paired = ways.on(ServerLink(address: home, key: key, credential: credential), another: () => another++);
    await expectLater(paired.rows(), throwsA(isA<AnotherKey>()));
    expect(another, 1);
  });
}
