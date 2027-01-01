// The contract's reader, held to the contract's own example files, which
// the server's tests and the Swift kit's read too: every good one is
// read, every bad one refused.

import 'dart:convert';
import 'dart:io';

import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/domain/titles.dart';
import 'package:ecran_kit/server/wire.dart';
import 'package:flutter_test/flutter_test.dart';

import '../contract.dart';

/// The kinds the kit reads, each by its reader.
final Map<String, Object? Function(String)> readers = {
  'server': (json) => readServerSpeaks(json, 'v1'),
  'first-start': readFirstStart,
  'pairing-answer': readPairingAnswer,
  'pairing-done': readPairingDone,
  'handover': readHandover,
  'device': readDevice,
  'rows': readRows,
  'shelves': readShelves,
  'shelf': readShelf,
  'title': readTitle,
};

void main() {
  for (final MapEntry(key: kind, value: read) in readers.entries) {
    test('every good $kind is read, and every bad one refused', () {
      final good = examples(kind, 'good'), bad = examples(kind, 'bad');
      expect(good, isNotEmpty);
      expect(bad, isNotEmpty);
      for (final MapEntry(key: name, value: json) in good.entries) {
        expect(() => read(json), returnsNormally, reason: '$kind/good/$name');
      }
      for (final MapEntry(key: name, value: json) in bad.entries) {
        expect(() => read(json), throwsA(isA<NotTheContract>()), reason: '$kind/bad/$name');
      }
    });
  }

  test('a failure is read as its word, and what is none has no word', () {
    for (final MapEntry(key: name, value: json) in examples('failure', 'good').entries) {
      expect(readFailureWord(json), isNotNull, reason: name);
    }
    for (final MapEntry(key: name, value: json) in examples('failure', 'bad').entries) {
      expect(readFailureWord(json), isNull, reason: name);
    }
    expect(readFailureWord(examples('failure', 'good')['not-paired']!), ServerWord.notPaired);
    expect(readFailureWord(examples('failure', 'good')['no-catalogue']!), ServerWord.noCatalogue);
    expect(readFailureWord('<html>Sign in</html>'), isNull);
  });

  test('what is read is what the examples say', () {
    expect(readServerSpeaks(examples('server', 'good')['a-server']!, 'v1'), isTrue);
    expect(readServerSpeaks(examples('server', 'good')['a-server']!, 'v9'), isFalse);
    expect(readFirstStart(examples('first-start', 'good')['open']!), FirstStart.open);
    expect(readPairingAnswer(examples('pairing-answer', 'good')['waiting']!), isA<PairingWaits>());
    final answered = readPairingAnswer(examples('pairing-answer', 'good')['answered']!) as PairingAnswered;
    expect(answered.message.length, 32);
    expect(answered.proof.length, 64);
    expect(readDevice(examples('device', 'good')['a-guests']!).isAGuests, isTrue);
    expect(readDevice(examples('device', 'good')['a-television']!).isAGuests, isFalse);

    final rows = readRows(examples('rows', 'good')['a-row']!);
    final said = jsonDecode(examples('rows', 'good')['a-row']!) as Map<String, dynamic>;
    expect(rows.rows.length, (said['rows'] as List<dynamic>).length);
    expect(rows.rows.first.id, ((said['rows'] as List<dynamic>).first as Map<String, dynamic>)['id']);
    expect(readRows(examples('rows', 'good')['no-rows']!).rows, isEmpty);

    final home = readShelves(examples('shelves', 'good')['the-home-page']!);
    expect(home, isNotEmpty);
    expect(home.map((s) => s.order).toSet(), contains('trending'));
    expect(readShelves(examples('shelves', 'good')['the-anime-page']!).every((s) => s.anime), isTrue);

    final shelf = readShelf(examples('shelf', 'good')['a-shelf']!);
    expect(shelf.titles, isNotEmpty);
    expect(shelf.titles.first.name, isNotNull);
    expect(shelf.titles.expand((t) => t.pictures), isNot(contains(Picture.logo)));

    final series = readTitle(examples('title', 'good')['a-series-with-its-episodes']!);
    expect(series.title.kind, TitleKind.series);
    expect(series.seasons, isNotEmpty);
    expect(series.seasons.first.episodes, isNotEmpty);
    final bare = readTitle(examples('title', 'good')['a-name-and-nothing-else']!);
    expect(bare.title.pictures, isEmpty);
    expect(bare.title.words, isNull);
  });

  test('a handover says nothing of itself in a line', () {
    final handover = readHandover(examples('handover', 'good')['a-key-and-a-credential']!);
    expect('$handover', isNot(contains(handover.credential)));
  });

  test('what the kit writes is what the contract takes', () {
    void held(String kind, String written) {
      final schema = jsonDecode(File('${contract.path}/schemas/$kind.json').readAsStringSync()) as Map<String, dynamic>;
      final members = jsonDecode(written) as Map<String, dynamic>;
      final properties = schema['properties'] as Map<String, dynamic>;
      for (final name in (schema['required'] as List<dynamic>).cast<String>()) {
        expect(members.containsKey(name), isTrue, reason: '$kind.$name');
      }
      for (final MapEntry(key: name, value: value) in members.entries) {
        final rule = properties[name] as Map<String, dynamic>?;
        expect(rule, isNotNull, reason: '$kind.$name is no member of the contract\'s');
        final text = value as String;
        if (rule!['pattern'] case final String pattern) {
          expect(RegExp(pattern).hasMatch(text), isTrue, reason: '$kind.$name');
        }
        if (rule['minLength'] case final int min) expect(text.length, greaterThanOrEqualTo(min), reason: '$kind.$name');
        if (rule['maxLength'] case final int max) expect(text.length, lessThanOrEqualTo(max), reason: '$kind.$name');
      }
    }

    final session = List.filled(16, 7), message = List.filled(32, 9), proof = List.filled(64, 1);
    held('pairing-ask', writePairingAsk(session: session, message: message));
    held('pairing-proof', writePairingProof(session: session, proof: proof, sealed: List.filled(40, 3)));
    held('introduction', writeIntroduction(name: 'The television', platform: 'androidtv'));
  });
}
