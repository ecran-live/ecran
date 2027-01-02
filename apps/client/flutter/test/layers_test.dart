// The app over the kit is views and wiring. A page sees its model and
// the words, and no adapter; one file names the adapters.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Iterable<(String, String)> imports(String folder) sync* {
  final files = Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  expect(files, isNotEmpty, reason: folder);
  for (final file in files) {
    for (final line in file.readAsLinesSync().where((l) => l.startsWith('import ') || l.startsWith('export '))) {
      yield (file.path, line);
    }
  }
}

void main() {
  test('a page sees no adapter: nothing of Android\'s, no server\'s ways, no file and no socket', () {
    for (final folder in ['lib/setup', 'lib/library', 'lib/design']) {
      for (final (file, line) in imports(folder)) {
        final off = line.contains('/system/') || line.contains('ecran_kit/server/') || line.contains('ecran_kit/storage/') || line.contains('ecran_kit/pairing/') || line.contains("'dart:io'") || line.contains('on_android');
        expect(off, isFalse, reason: '$file: $line');
      }
    }
  });

  test('one file of the app names the adapters, and the entry point is the one that asks for it', () {
    for (final (file, line) in imports('lib')) {
      if (file.endsWith('app/on_android.dart') || file.contains('lib/system/')) continue;
      final names = line.contains('/system/') || line.contains('ecran_kit/server/') || line.contains("'system/");
      expect(names, isFalse, reason: '$file: $line');
      if (line.contains('on_android.dart')) expect(file, endsWith('lib/main.dart'), reason: line);
    }
  });

  test('what speaks to Android knows no page and no model', () {
    for (final (file, line) in imports('lib/system')) {
      final off = line.contains('/setup/') || line.contains('/app/') || line.contains('/design/') || line.contains('ecran_kit/models/') || line.contains('ecran_kit/phrasebook/');
      expect(off, isFalse, reason: '$file: $line');
    }
  });

  test('no page draws with Material\'s widgets', () {
    for (final (file, line) in imports('lib')) {
      expect(line.contains('material.dart') || line.contains('cupertino.dart'), isFalse, reason: '$file: $line');
    }
  });
}
