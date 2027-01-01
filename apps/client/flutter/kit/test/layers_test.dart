// The kit is everything that is not a page: nothing in it names Flutter,
// so that it runs wherever Dart does and is tested without a device.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nothing in the kit imports Flutter or draws', () {
    final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final file in files) {
      for (final line in file.readAsLinesSync().where((l) => l.startsWith('import ') || l.startsWith('export '))) {
        expect(line.contains('package:flutter') || line.contains('dart:ui'), isFalse, reason: '${file.path}: $line');
      }
    }
  });

  test('the pairing knows no address and keeps nothing', () {
    for (final file in Directory('lib/pairing').listSync().whereType<File>()) {
      for (final line in file.readAsLinesSync().where((l) => l.startsWith('import '))) {
        expect(line.contains('dart:io') || line.contains('../'), isFalse, reason: '${file.path}: $line');
      }
    }
  });
}
