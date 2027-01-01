// The fixed-size arithmetic, held to the same sums worked out over Dart's
// own big numbers: the field, the map onto the curve, and the tag.

import 'dart:math';
import 'dart:typed_data';

import 'package:ecran_kit/pairing/curve.dart';
import 'package:ecran_kit/pairing/field.dart';
import 'package:ecran_kit/pairing/seal.dart' as sealing;
import 'package:flutter_test/flutter_test.dart';

import '../contract.dart';

final BigInt p = (BigInt.one << 255) - BigInt.from(19);
final BigInt a = BigInt.from(486662);

BigInt little(List<int> bytes) {
  var n = BigInt.zero;
  for (var i = bytes.length - 1; i >= 0; i--) {
    n = (n << 8) | BigInt.from(bytes[i]);
  }
  return n;
}

BigInt number(Fe n) => little(pack(n));

/// What the numbers are tried with: the edges, and many made at random
/// from a seed, so that a failure is found again.
List<Uint8List> samples(int count) {
  final random = Random(20270101);
  Uint8List filled(int byte) => Uint8List(32)..fillRange(0, 32, byte);
  return [
    filled(0),
    filled(0xff),
    Uint8List(32)..[0] = 1,
    // p - 1, p, p + 1, and 2^255 - 1: what is written past the field's end.
    unhex('ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f'),
    unhex('edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f'),
    unhex('eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f'),
    unhex('ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f'),
    for (var i = 0; i < count; i++) Uint8List.fromList(List.generate(32, (_) => random.nextInt(256))),
  ];
}

void main() {
  final mask = (BigInt.one << 255) - BigInt.one;

  test('a number is read and written as the one number below the field\'s end', () {
    for (final bytes in samples(200)) {
      expect(number(unpack(bytes)), (little(bytes) & mask) % p);
    }
  });

  test('sums, differences, products and inverses are the field\'s', () {
    final all = samples(60);
    for (var i = 0; i + 1 < all.length; i++) {
      final x = unpack(all[i]), y = unpack(all[i + 1]);
      final bx = (little(all[i]) & mask) % p, by = (little(all[i + 1]) & mask) % p;
      expect(number(add(x, y)), (bx + by) % p);
      expect(number(sub(x, y)), (bx - by) % p);
      expect(number(mul(x, y)), bx * by % p);
      expect(number(mul(sub(x, y), add(x, y))), (bx - by) * (bx + by) % p);
      expect(number(invert(x)), bx.modPow(p - BigInt.two, p));
      expect(number(legendre(x)), bx.modPow((p - BigInt.one) >> 1, p));
    }
  });

  test('only one is one', () {
    expect(isOne(fe(1)), 1);
    expect(isOne(fe()), 0);
    expect(isOne(fe(2)), 0);
    expect(isOne(sub(fe(), fe(1))), 0);
    // One, written past the field's end.
    expect(isOne(unpack(unhex('eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f'))), 1);
  });

  test('whatever the map is given, it gives a point of the curve, and the one the sums give', () {
    for (final bytes in samples(300)) {
      final u = little(elligator2(bytes));
      expect(u < p, isTrue);
      final gx = (u * u % p * u + a * u % p * u + u) % p;
      final r = (little(bytes) & mask) % p;
      // Zero is mapped to the point whose u is zero, where the curve's
      // right-hand side is zero; everything else to a point where it is
      // a square.
      expect(gx.modPow((p - BigInt.one) >> 1, p), r == BigInt.zero ? BigInt.zero : BigInt.one, reason: hex(bytes));
      final v = (-(a * (BigInt.two * r * r + BigInt.one).modPow(p - BigInt.two, p))) % p;
      final gv = ((v + a) * v % p * v + v) % p;
      final square = gv.modPow((p - BigInt.one) >> 1, p) == BigInt.one;
      expect(u, square ? v : (-(v + a)) % p, reason: hex(bytes));
    }
  });

  test('the map and the ladder take 32 bytes and nothing else', () {
    expect(() => elligator2(Uint8List(31)), throwsArgumentError);
    expect(x25519(Uint8List(32)..[0] = 8, Uint8List(33)..[0] = 9), isNull);
    expect(x25519(Uint8List(31), Uint8List(32)..[0] = 9), isNull);
  });

  test('a tag is the one RFC 8439\'s sums give, also where the sum passes the field\'s end', () {
    final random = Random(8439);
    final clamp = BigInt.parse('0ffffffc0ffffffc0ffffffc0fffffff', radix: 16);
    final prime = (BigInt.one << 130) - BigInt.from(5);
    BigInt sums(Uint8List key, Uint8List blocks) {
      final r = little(key.sublist(0, 16)) & clamp, s = little(key.sublist(16, 32));
      var acc = BigInt.zero;
      for (var at = 0; at < blocks.length; at += 16) {
        acc = (acc + little(blocks.sublist(at, at + 16)) + (BigInt.one << 128)) * r % prime;
      }
      return (acc + s) & ((BigInt.one << 128) - BigInt.one);
    }

    Uint8List filled(int length, int byte) => Uint8List(length)..fillRange(0, length, byte);
    final tried = <(Uint8List, Uint8List)>[
      // r is one: two blocks of ones sum to 2^130 - 2, past the end by three.
      (Uint8List(32)..[0] = 1, filled(32, 0xff)),
      (Uint8List(32)..[0] = 1, filled(16, 0xff)),
      (Uint8List(32)..[0] = 2, filled(48, 0xff)),
      (filled(32, 0xff), filled(64, 0xff)),
      (filled(32, 0xff), Uint8List(0)),
      (Uint8List(32), filled(32, 0x5a)),
      for (var i = 0; i < 300; i++)
        (
          Uint8List.fromList(List.generate(32, (_) => random.nextInt(256))),
          Uint8List.fromList(List.generate(16 * random.nextInt(9), (_) => random.nextInt(256))),
        ),
    ];
    for (final (key, blocks) in tried) {
      expect(little(sealing.poly1305(key, blocks)), sums(key, blocks), reason: '${hex(key)} over ${hex(blocks)}');
    }
    expect(() => sealing.poly1305(Uint8List(32), Uint8List(15)), throwsArgumentError);
  });

  test('what is sealed opens, whatever its length, and is sixteen bytes longer', () {
    final random = Random(20);
    for (var length = 0; length < 200; length += length < 40 ? 1 : 23) {
      final key = Uint8List.fromList(List.generate(32, (_) => random.nextInt(256)));
      final plain = Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
      final sealed = sealing.seal(key, plain);
      expect(sealed.length, length + 16);
      expect(sealing.open(key, sealed), plain);
      sealed[sealed.length - 1] ^= 0x80;
      expect(sealing.open(key, sealed), isNull);
    }
  });
}
