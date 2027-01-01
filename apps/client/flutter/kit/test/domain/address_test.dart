// Where a server answers, and where a code is typed by it: the Swift
// kit's rules, said again for this app.

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/code.dart';
import 'package:flutter_test/flutter_test.dart';

class Own implements OwnAddresses {
  const Own(this.mine);
  final Set<String> mine;
  @override
  bool holds(String numbers) => mine.contains(numbers);
}

void main() {
  test('what is typed is filled in: the scheme, and the usual port', () {
    expect(ServerAddress.typed(' 192.168.1.20 ').text, 'http://192.168.1.20:32726');
    expect(ServerAddress.typed('192.168.1.20').shown, '192.168.1.20');
    expect(ServerAddress.typed('192.168.1.20:8080/devices?x=1').text, 'http://192.168.1.20:8080');
    expect(ServerAddress.typed('192.168.1.20:8080').shown, '192.168.1.20:8080');
    expect(ServerAddress.typed('HTTPS://Server.Example.com/').text, 'https://server.example.com');
    expect(ServerAddress.typed('https://server.example.com:8443').text, 'https://server.example.com:8443');
    expect(ServerAddress.typed('nas').text, 'http://nas:32726');
    expect(ServerAddress.typed('ecran.local').text, 'http://ecran.local:32726');
    expect(ServerAddress.typed('[fd00::1]').text, 'http://[fd00::1]:32726');
  });

  test('plain HTTP is for the home\'s addresses alone', () {
    for (final outside in ['192.0.2.10', '100.64.0.1', '8.8.8.8', 'server.example.com', '172.32.0.1', '[2001:db8::1]']) {
      expect(() => ServerAddress.typed(outside), throwsA(isA<NeedsHttps>()), reason: outside);
      expect(ServerAddress.typed('https://$outside').isPlain, isFalse, reason: outside);
    }
    for (final home in ['10.0.0.2', '172.16.0.1', '172.31.255.1', '192.168.0.1', '169.254.1.1', '127.0.0.1', 'localhost', '[::1]', '[fe80::1]']) {
      expect(ServerAddress.typed(home).isPlain, isTrue, reason: home);
    }
  });

  test('what is no address is not taken', () {
    for (final none in ['', '   ', 'ftp://192.168.1.2', 'http://user:word@192.168.1.2', 'two words', '-x.local', 'a' * 301, '192.168.1.2:0', '192.168.1.2:70000', 'http://']) {
      expect(() => ServerAddress.typed(none), throwsA(isA<AddressFault>()), reason: none);
    }
  });

  test('a paired device asks the same host and port, encrypted', () {
    expect(ServerAddress.typed('192.168.1.20').encrypted.text, 'https://192.168.1.20:32726');
    expect(ServerAddress.typed('192.168.1.20').encrypted.isPlain, isFalse);
    expect(ServerAddress.typed('https://server.example.com').encrypted.text, 'https://server.example.com');
    expect(ServerAddress.typed('192.168.1.20').url('/v1/server').toString(), 'http://192.168.1.20:32726/v1/server');
  });

  test('at a name with a certificate the code\'s page opens in any browser', () {
    final place = CodePlace(ServerAddress.typed('https://server.example.com'));
    expect(place.opens, 'https://server.example.com');
    expect(place.onItsMachine, isNull);
    expect(place.opensHere.toString(), 'https://server.example.com/devices/pair');
    expect(place.picture, place.opensHere);
  });

  test('at an address of the home\'s nothing leads a browser to that address', () {
    const own = Own({'192.168.1.20'});
    for (final home in ['192.168.1.30', '192.168.1.30:8080', 'nas', 'ecran.local']) {
      final place = CodePlace(ServerAddress.typed(home), own: own);
      expect(place.opens, isNull, reason: home);
      expect(place.picture, isNull, reason: home);
      expect(place.opensHere, isNull, reason: home);
      expect(place.onItsMachine, startsWith('http://localhost:'), reason: home);
    }
    expect(CodePlace(ServerAddress.typed('192.168.1.30:8080')).onItsMachine, 'http://localhost:8080');
    // A television is handed no addresses of its own: no server runs on one.
    expect(CodePlace(ServerAddress.typed('192.168.1.20')).opensHere, isNull);
    // Where the device is the server's own machine, its browser is shown the page, at localhost.
    expect(CodePlace(ServerAddress.typed('192.168.1.20'), own: own).opensHere.toString(), 'http://localhost:32726/devices/pair');
    expect(CodePlace(ServerAddress.typed('127.0.0.1'), own: const Own({})).opensHere.toString(), 'http://localhost:32726/devices/pair');
  });

  test('a code is eight digits, shown in two groups, and never a plain one', () {
    for (var i = 0; i < 200; i++) {
      final code = PairingCode.make();
      expect(RegExp(r'^[0-9]{8}$').hasMatch(code.digits), isTrue);
      expect(code.shown, '${code.digits.substring(0, 4)} ${code.digits.substring(4)}');
      expect(PairingCode.isTooPlain(code.digits), isFalse);
      expect('$code', isNot(contains(code.digits)));
    }
    for (final plain in ['00000000', '77777777', '12345678', '87654321']) {
      expect(PairingCode.isTooPlain(plain), isTrue);
    }
  });
}
