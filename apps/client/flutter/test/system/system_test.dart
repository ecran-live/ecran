// What crosses from Android to the app is read here, and held: a list
// of found servers, what was kept of a server, the television's name.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ecran/app/version.dart';
import 'package:ecran/design/look.dart';
import 'package:ecran/system/device.dart';
import 'package:ecran/system/finding.dart';
import 'package:ecran/system/keeping.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support.dart';

void main() {
  group('what the finder says', () {
    test('a server is a name and an address of the home\'s in numbers', () {
      final found = readFound([
        {'name': 'Ecran', 'host': '192.168.1.20', 'port': 32726},
        {'name': 'Ecran (2)', 'host': '192.168.1.44', 'port': 40000},
        {'name': 'Ecran (3)', 'host': 'fd00::20', 'port': 32726},
      ]);
      expect(found.map((s) => s.name), ['Ecran', 'Ecran (2)', 'Ecran (3)']);
      expect(found.map((s) => s.address?.text), ['http://192.168.1.20:32726', 'http://192.168.1.44:40000', 'http://[fd00::20]:32726']);
    });

    test('what is no address of the home\'s is a server with none: it is listed, and never asked', () {
      for (final host in ['203.0.113.7', 'server.example.com', 'ecran.local', '192.168.1', 'fe80::1%wlan0', '', 7, null]) {
        final found = readFound([
          {'name': 'Ecran', 'host': host, 'port': 32726},
        ]);
        expect(found.single.address, isNull, reason: '$host');
      }
      for (final port in [0, 65536, -1, '32726', null, 1.5]) {
        expect(readFound([{'name': 'Ecran', 'host': '192.168.1.20', 'port': port}]).single.address, isNull, reason: '$port');
      }
    });

    test('a name that is none is left out, a name is said once, and the list has an end', () {
      expect(readFound('a list'), isEmpty);
      expect(readFound(null), isEmpty);
      final found = readFound([
        'a server',
        {'host': '192.168.1.20', 'port': 32726},
        {'name': '', 'host': '192.168.1.20', 'port': 32726},
        {'name': 7, 'host': '192.168.1.20', 'port': 32726},
        {'name': 'x' * 64, 'host': '192.168.1.20', 'port': 32726},
        {'name': 'Ecran\n192.168.1.99', 'host': '192.168.1.20', 'port': 32726},
        {'name': 'Ecran', 'host': '192.168.1.20', 'port': 32726},
        {'name': 'Ecran', 'host': '192.168.1.21', 'port': 32726},
      ]);
      expect(found.single.address?.text, 'http://192.168.1.20:32726');
      final many = readFound([for (var i = 0; i < 100; i++) {'name': 'Ecran $i', 'host': '192.168.1.20', 'port': 32726}]);
      expect(many, hasLength(mostFound));
    });
  });

  group('what is kept of a server', () {
    test('is read back as it was written, at a home\'s address and at a name, paired and parted', () {
      for (final link in [
        linkTo('192.168.1.20', name: 'Ecran'),
        linkTo('192.168.1.20:40000'),
        linkTo('https://server.example.com'),
        linkTo('192.168.1.20', name: 'Ecran').parted,
      ]) {
        expect(readLink(writeLink(link)), link);
      }
    });

    test('what is off gives nothing, and never half a link', () {
      final good = jsonDecode(utf8.decode(writeLink(linkTo('192.168.1.20', name: 'Ecran')))) as Map<String, dynamic>;
      Uint8List with_(String member, Object? value) => utf8.encode(jsonEncode({...good, member: value}));
      expect(readLink(utf8.encode(jsonEncode(good))), isNotNull);
      expect(readLink(null), isNull);
      expect(readLink(Uint8List(0)), isNull);
      expect(readLink(utf8.encode('not json')), isNull);
      expect(readLink(utf8.encode('[]')), isNull);
      expect(readLink(Uint8List.fromList([0xff, 0xfe])), isNull);
      expect(readLink(with_('address', 'http://server.example.com')), isNull, reason: 'plain HTTP outside a home');
      expect(readLink(with_('address', 'http://192.168.1.20:32726/v1/server')), isNull, reason: 'more than an address');
      expect(readLink(with_('address', 7)), isNull);
      expect(readLink(with_('key', '')), isNull);
      expect(readLink(with_('key', '***')), isNull);
      expect(readLink(with_('credential', '')), isNull, reason: 'no credential, and not parted');
      expect(readLink(with_('parted', true)), isNull, reason: 'parted, with a credential');
      expect(readLink(with_('parted', 'no')), isNull);
      expect(readLink(with_('name', 7)), isNull);
      expect(readLink(Uint8List((16 << 10) + 1)), isNull);
    });
  });

  test('the television\'s name is one line of 64 characters at the most, and never nothing', () {
    expect(deviceName('Google TV Streamer'), 'Google TV Streamer');
    expect(deviceName('  BRAVIA\n4K\tVH2 '), 'BRAVIA 4K VH2');
    expect(deviceName(null), 'Android TV');
    expect(deviceName(' \n '), 'Android TV');
    expect(deviceName('x' * 100), 'x' * 64);
  });

  test('the version the app says is the one its pubspec has', () {
    final line = File('pubspec.yaml').readAsLinesSync().singleWhere((l) => l.startsWith('version: '));
    expect(line.substring('version: '.length).split('+').first, appVersion);
  });

  test('the brand\'s colours are the brand\'s own', () {
    final brand = jsonDecode(File('../../../packages/brand/brand.json').readAsStringSync()) as Map<String, dynamic>;
    Color of(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
    expect(Look.violet, of((brand['colours'] as Map<String, dynamic>)['violet'] as String));
    expect(Look.fault, of(((brand['states'] as Map<String, dynamic>)['fault'] as Map<String, dynamic>)['onDark'] as String));
  });
}
