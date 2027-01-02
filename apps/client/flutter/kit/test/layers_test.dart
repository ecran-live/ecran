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

  /// The lines of a folder's files that bring something in, each with
  /// its file.
  Iterable<(String, String)> imports(String folder) sync* {
    final files = Directory(folder).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty, reason: folder);
    for (final file in files) {
      for (final line in file.readAsLinesSync().where((l) => l.startsWith('import ') || l.startsWith('export '))) {
        yield (file.path, line);
      }
    }
  }

  /// Whether a line brings in a folder of the kit's, from a file beside
  /// `lib/<folder>` or one under it.
  bool brings(String line, String folder) => line.contains("'../$folder/") || line.contains("'../../$folder/");

  test('the phrasebook knows the app\'s own words and nothing else: no server, no system, no package', () {
    for (final (file, line) in imports('lib/phrasebook')) {
      final beside = RegExp(r"'(\.\./)?((pages|english|romanian)/)?[a-z_]+\.dart'").hasMatch(line);
      expect(beside || brings(line, 'domain'), isTrue, reason: '$file: $line');
    }
  });

  test('the picture for a phone\'s camera knows nothing of the app: it is worked out of a text', () {
    for (final (file, line) in imports('lib/picture')) {
      expect(line, "import 'dart:typed_data';", reason: file);
    }
  });

  test('a page\'s model sees the domain, the phrasebook and the picture, and no adapter: no server\'s ways, no file, no socket', () {
    for (final (file, line) in imports('lib/models')) {
      final beside = RegExp(r"^import '[a-z_]+\.dart'").hasMatch(line);
      final own = line == "import 'dart:async';";
      expect(beside || own || brings(line, 'domain') || brings(line, 'phrasebook') || brings(line, 'picture'), isTrue, reason: '$file: $line');
    }
  });

  test('what keeps things on the device knows the domain, and no server\'s ways and no page', () {
    for (final (file, line) in imports('lib/storage')) {
      final own = line.startsWith("import 'dart:") || line == "import 'package:crypto/crypto.dart';";
      expect(own || brings(line, 'domain'), isTrue, reason: '$file: $line');
    }
  });

  test('the ways to a server know the domain and the pairing, and no page, no words and no keeping', () {
    for (final (file, line) in imports('lib/server')) {
      final own = line.startsWith("import 'dart:");
      final beside = RegExp(r"^import '[a-z_]+\.dart'").hasMatch(line);
      expect(own || beside || brings(line, 'domain') || brings(line, 'pairing'), isTrue, reason: '$file: $line');
    }
  });

  test('the app\'s own words import nothing of a server, a system or a package', () {
    for (final file in Directory('lib/domain').listSync().whereType<File>()) {
      for (final line in file.readAsLinesSync().where((l) => l.startsWith('import '))) {
        final own = line.startsWith("import 'dart:") && !line.contains('dart:io');
        final beside = RegExp(r"^import '[a-z_]+\.dart'").hasMatch(line);
        expect(own || beside, isTrue, reason: '${file.path}: $line');
      }
    }
  });
}
