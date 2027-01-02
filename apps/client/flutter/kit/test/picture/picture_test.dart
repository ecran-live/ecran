// The picture a phone's camera reads, held to pictures that another
// encoder made: macOS's own, once, of made-up addresses
// (`known/`, written by `tool/known_pictures.swift`). They are names:
// macOS writes a run of digits in the standard's shorter way for them,
// which this encoder does not have.

import 'dart:io';

import 'package:ecran_kit/picture/picture.dart';
import 'package:flutter_test/flutter_test.dart';

/// A known picture: the text, and its rows.
({String text, List<String> rows}) known(File file) {
  final lines = file.readAsLinesSync();
  return (text: lines.first, rows: lines.skip(1).where((line) => line.isNotEmpty).toList());
}

/// Which pattern a picture says was laid over it, and that its level is
/// M: the first five of the format's bits, beside the top left square.
int maskOf(List<String> rows) {
  var bits = 0;
  for (var column = 0; column < 5; column++) {
    bits = (bits << 1) | (rows[8][column] == '#' ? 1 : 0);
  }
  bits ^= 0x15;
  expect(bits >> 3, 0, reason: 'the level M');
  return bits & 7;
}

void main() {
  final files = Directory('test/picture/known').listSync().whereType<File>().toList()..sort((a, b) => a.path.compareTo(b.path));

  test('every known picture is made module for module, the pattern chosen as its maker chose it', () {
    expect(files.length, 10);
    final sides = <int>{};
    for (final file in files) {
      final it = known(file);
      final made = PhonePicture.of(it.text)!;
      expect(made.side, it.rows.length, reason: it.text);
      expect(made.mask, maskOf(it.rows), reason: 'the pattern of ${it.text}');
      expect(made.rows, it.rows, reason: it.text);
      sides.add(made.side);
    }
    expect(sides, {21, 25, 29, 33, 37, 41}, reason: 'each of the six sizes is among them');
  });

  test('a pattern that is named is the one laid over it', () {
    final it = known(files.first);
    final theirs = maskOf(it.rows);
    for (var mask = 0; mask < 8; mask++) {
      final made = PhonePicture.of(it.text, mask: mask)!;
      expect(made.mask, mask);
      expect(maskOf(made.rows), mask, reason: 'the picture says which');
      expect(made.rows, mask == theirs ? it.rows : isNot(it.rows));
    }
    expect(PhonePicture.of(it.text, mask: 8), isNull);
  });

  test('a size holds as many characters as the standard says, and the next one more', () {
    const room = [14, 26, 42, 62, 84, 106];
    for (final (at, most) in room.indexed) {
      expect(PhonePicture.of('a' * most)!.side, 21 + 4 * at);
      if (at + 1 < room.length) expect(PhonePicture.of('a' * (most + 1))!.side, 25 + 4 * at);
    }
    expect(PhonePicture.longest, room.last);
  });

  test('what is empty, too long or no plain character has no picture', () {
    expect(PhonePicture.of(''), isNull);
    expect(PhonePicture.of('a' * (PhonePicture.longest + 1)), isNull);
    expect(PhonePicture.of('http://192.168.1.57/a b'), isNull);
    expect(PhonePicture.of('http://192.168.1.57/ă'), isNull);
    expect(PhonePicture.of('http://192.168.1.57/\n'), isNull);
  });

  test('a picture is a square with the three corners\' squares, and says each module', () {
    final made = PhonePicture.of('http://192.168.1.57:41873/k7m2q9xt')!;
    expect(made.rows.length, made.side);
    expect(made.rows.every((row) => row.length == made.side), isTrue);
    for (final (row, column) in [(3, 3), (3, made.side - 4), (made.side - 4, 3)]) {
      expect(made.isDark(row, column), isTrue);
      expect(made.isDark(row == 3 ? 1 : made.side - 2, column == 3 ? 1 : made.side - 2), isFalse);
    }
    expect(made.isDark(made.side - 4, made.side - 4) && made.isDark(made.side - 2, made.side - 2), isFalse, reason: 'no square in the fourth corner');
    expect(made.rows[0][0], '#');
    expect(made.isDark(0, 0), isTrue);
    expect(PhonePicture.quiet, 4);
  });
}
