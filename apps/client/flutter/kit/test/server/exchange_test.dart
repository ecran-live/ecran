// The exchange, against a server of the test's own on the loopback, with
// a certificate and a key that OpenSSL makes for each run and that are
// thrown away after: who is answered, who is refused, and that nothing
// is sent to whoever shows another key.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecran_kit/server/exchange.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final hasOpenSsl = Process.runSync('which', ['openssl']).exitCode == 0;

  late Directory made;
  late HttpServer server;
  late Uint8List key;
  final asked = <String>[];

  setUpAll(() async {
    if (!hasOpenSsl) return;
    made = Directory.systemTemp.createTempSync('ecran-kit-');
    void openssl(List<String> words) {
      final ran = Process.runSync('openssl', words, workingDirectory: made.path);
      if (ran.exitCode != 0) throw StateError('openssl ${words.first}: ${ran.stderr}');
    }

    openssl(['ecparam', '-genkey', '-name', 'prime256v1', '-noout', '-out', 'key.pem']);
    openssl(['req', '-new', '-x509', '-key', 'key.pem', '-out', 'certificate.pem', '-days', '2', '-subj', '/CN=a made-up server']);
    // The key the certificate carries, as OpenSSL itself says it.
    openssl(['x509', '-in', 'certificate.pem', '-pubkey', '-noout', '-out', 'public.pem']);
    final lines = File('${made.path}/public.pem').readAsLinesSync().where((l) => !l.startsWith('-----')).join();
    key = base64.decode(lines);

    final context = SecurityContext()
      ..useCertificateChain('${made.path}/certificate.pem')
      ..usePrivateKey('${made.path}/key.pem');
    server = await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, context);
    server.listen((request) async {
      asked.add(request.uri.path);
      switch (request.uri.path) {
        case '/elsewhere':
          request.response
            ..statusCode = 302
            ..headers.set('Location', '/moved');
        case '/much':
          request.response.add(Uint8List(5000));
        case '/never':
          await Future<void>.delayed(const Duration(seconds: 3));
        default:
          request.response
            ..headers.contentType = ContentType.json
            ..write('{"said":"${request.headers.value('authorization') ?? ''}"}');
      }
      await request.response.close();
    });
  });

  tearDownAll(() async {
    if (!hasOpenSsl) return;
    await server.close(force: true);
    made.deleteSync(recursive: true);
  });

  setUp(asked.clear);

  Uri at(String path) => Uri.parse('https://127.0.0.1:${server.port}$path');
  SocketExchange heldTo(Uint8List key) => SocketExchange.heldTo(key, userAgent: 'EcranKit-tests');

  test('whoever shows the key of the pairing is asked, and answers', () async {
    final exchange = heldTo(key);
    final answer = await exchange.send('GET', at('/v1/device'), headers: {'Authorization': 'Bearer made-up'});
    expect(answer.status, 200);
    expect(answer.type, 'application/json');
    expect(utf8.decode(answer.body), '{"said":"Bearer made-up"}');
    exchange.close();
  }, skip: !hasOpenSsl);

  test('whoever shows another key is sent nothing', () async {
    for (var bit = 0; bit < key.length * 8; bit += 37) {
      final other = Uint8List.fromList(key)..[bit >> 3] ^= 1 << (bit & 7);
      final exchange = heldTo(other);
      await expectLater(exchange.send('GET', at('/v1/device'), headers: {'Authorization': 'Bearer made-up'}), throwsA(isA<AnotherKey>()));
      exchange.close();
    }
    final shorter = heldTo(Uint8List.sublistView(key, 0, key.length - 1));
    await expectLater(shorter.send('GET', at('/v1/device')), throwsA(isA<AnotherKey>()));
    shorter.close();
    expect(asked, isEmpty);
  }, skip: !hasOpenSsl);

  test('a held exchange asks nothing in the clear', () async {
    // A server that would answer plain HTTP, and must hear nothing.
    final plain = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var heard = 0;
    plain.listen((request) {
      heard++;
      request.response.close();
    });
    final exchange = heldTo(key);
    await expectLater(
      exchange.send('GET', Uri.parse('http://127.0.0.1:${plain.port}/v1/device'), headers: {'Authorization': 'Bearer made-up'}),
      throwsA(isA<Unreachable>()),
    );
    exchange.close();
    await plain.close(force: true);
    expect(heard, 0);
  }, skip: !hasOpenSsl);

  test('a certificate nobody vouches for is not secure to an exchange that holds no key', () async {
    final exchange = SocketExchange(userAgent: 'EcranKit-tests');
    await expectLater(
      exchange.send('GET', at('/v1/server')),
      throwsA(isA<NotSecure>().having((f) => f.host, 'host', '127.0.0.1')),
    );
    exchange.close();
    expect(asked, isEmpty);
  }, skip: !hasOpenSsl);

  test('no redirect is followed', () async {
    final exchange = heldTo(key);
    expect((await exchange.send('GET', at('/elsewhere'))).status, 302);
    exchange.close();
    expect(asked, ['/elsewhere']);
  }, skip: !hasOpenSsl);

  test('an answer larger than it may be is not taken, and one that does not come is not waited for', () async {
    final exchange = heldTo(key);
    await expectLater(exchange.send('GET', at('/much'), most: 4999), throwsA(isA<TooLarge>()));
    expect((await exchange.send('GET', at('/much'), most: 5000)).body.length, 5000);
    await expectLater(exchange.send('GET', at('/never'), timeout: const Duration(milliseconds: 200)), throwsA(isA<TimedOut>()));
    exchange.close();
  }, skip: !hasOpenSsl);

  test('where nothing listens, nothing answers', () async {
    final taken = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = taken.port;
    await taken.close();
    final exchange = SocketExchange(userAgent: 'EcranKit-tests');
    await expectLater(exchange.send('GET', Uri.parse('http://127.0.0.1:$port/v1/server')), throwsA(isA<Unreachable>()));
    exchange.close();
  });
}
