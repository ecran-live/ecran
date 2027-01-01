// Joining a server, against the server's side in the tests' own code:
// what answers at an address, and a pairing from its first code to the
// device paired, with the owner typing the right code, a wrong one, and
// the server gone for a while. Nothing waits on a clock: a pause is a
// turn of the loop.

import 'dart:async';
import 'dart:convert';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/code.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/server/joining.dart';
import 'package:ecran_kit/server/ways.dart';
import 'package:flutter_test/flutter_test.dart';

import 'servers_side.dart';

class Lines implements EventLog {
  final List<String> lines = [];
  @override
  void note(String line) => lines.add(line);
}

void main() {
  final home = ServerAddress.typed('192.168.1.20');

  /// The codes a test's device shows, in their order.
  ({EcranJoining joining, ServersSide server, List<String> codes, Lines log}) made({int pauses = 200}) {
    final server = ServersSide();
    final codes = <String>[];
    final log = Lines();
    var paused = 0;
    final joining = EcranJoining(
      EcranWays(open: server, held: (_) => server),
      device: 'Google TV Streamer',
      platform: 'androidtv',
      log: log,
      // A loop that nothing ends is ended here, and its test fails.
      pause: () async => ++paused > pauses ? throw StateError('the pairing went on for $pauses pauses') : null,
      code: () {
        final code = PairingCode.make();
        codes.add(code.digits);
        return code;
      },
    );
    return (joining: joining, server: server, codes: codes, log: log);
  }

  group('what answers at an address', () {
    test('an Ecran server of this contract is taken', () async {
      final it = made();
      await it.joining.look(home);
      expect(it.server.asked, ['/v1/server']);
    });

    test('what is no Ecran server, and what does not answer, is none', () async {
      final it = made();
      it.server.server = '{ "product": "another" }';
      await expectLater(it.joining.look(home), throwsA(JoiningFault.noServer));
      it.server.server = '<html>';
      await expectLater(it.joining.look(home), throwsA(JoiningFault.noServer));
      it.server.down = true;
      await expectLater(it.joining.look(home), throwsA(JoiningFault.noServer));
    });

    test('a server of another contract says so', () async {
      final it = made()..server.server = '{ "product": "ecran", "contract": ["v9"] }';
      await expectLater(it.joining.look(home), throwsA(JoiningFault.speaksAnother));
    });

    test('a server that refuses the name it was asked by says that, and not that nothing answers', () async {
      final it = made()
        ..server.serverStatus = 403
        ..server.server = '{ "error": { "word": "refused", "message": "Not by that name." } }';
      await expectLater(it.joining.look(ServerAddress.typed('the-server.local')), throwsA(JoiningFault.notByThatName));
      it.server.server = '{ "error": { "word": "busy", "message": "Later." } }';
      await expectLater(it.joining.look(home), throwsA(JoiningFault.noServer));
    });

    test('where it stands with its owner, and nothing where it does not say', () async {
      final it = made()..server.stands = 'open';
      expect(await it.joining.stands(home), FirstStart.open);
      it.server.stands = 'a word of a later contract';
      expect(await it.joining.stands(home), isNull);
      it.server.down = true;
      expect(await it.joining.stands(home), isNull);
    });
  });

  group('a pairing', () {
    test('one code, asked with one message until its owner typed it; then the device is paired', () async {
      final it = made();
      // The owner types the code after the device asked three times.
      it.server.onAsk = (before, _) {
        if (before == 3) it.server.typed = it.codes.single;
      };
      final steps = await it.joining.pair(home, name: 'Ecran').toList();

      expect(steps, hasLength(2));
      final shown = steps[0] as CodeShown;
      expect(shown.shown, '${it.codes.single.substring(0, 4)} ${it.codes.single.substring(4)}');
      expect(shown.afterAnother, isFalse);
      final link = (steps[1] as Joined).link;
      expect(link.address, home);
      expect(link.name, 'Ecran');
      expect(link.key, it.server.key);
      expect(link.credential, ServersSide.credential);
      expect(link.isParted, isFalse);

      // One session for the code's life, and the proof once.
      expect(it.server.sessions.toSet(), hasLength(1));
      expect(it.server.asked, ['/v1/pairing', '/v1/pairing', '/v1/pairing', '/v1/pairing', '/v1/pairing/proof']);
      expect(jsonDecode(it.server.introduction!), {'name': 'Google TV Streamer', 'platform': 'androidtv'});
    });

    test('no line of the log has the code or the credential', () async {
      final it = made();
      it.server.onAsk = (before, _) => it.server.typed = it.codes.single;
      await it.joining.pair(home).toList();
      expect(it.log.lines, isNotEmpty);
      for (final line in it.log.lines) {
        expect(line, isNot(contains(it.codes.single)));
        expect(line, isNot(contains(ServersSide.credential.split('.').last)));
      }
    });

    test('a mistyped code is followed by one new code, which is asked with only once the old answer is gone', () async {
      final it = made();
      it.server.onAsk = (before, _) {
        // The owner mistypes; what they typed stands at the server for
        // eight asks more, and then the right code of the new one is typed.
        if (before == 1) it.server.typed = '11112222';
        if (before == 10) it.server.typed = null;
        if (before == 13) it.server.typed = it.codes.last;
      };
      final steps = await it.joining.pair(home).toList();

      final codes = steps.whereType<CodeShown>().toList();
      expect(codes, hasLength(2), reason: 'one new code, not one for each ask the mistyped code answered');
      expect(codes.map((c) => c.afterAnother), [false, true]);
      expect(it.codes, hasLength(2));
      expect(steps.last, isA<Joined>());

      // While what was typed stood, only the spent ask went out.
      final first = it.server.sessions.first;
      expect(it.server.sessions.sublist(0, 10).toSet(), {first});
      expect(it.server.sessions.toSet(), hasLength(2));
      expect(it.log.lines, contains('pairing: the server was given another code; a new one is shown'));
    });

    test('a server that stops answering is said once, and once that it answers again; the code stands', () async {
      final it = made();
      it.server.onAsk = (before, _) {
        if (before == 1) it.server.down = true;
        if (before == 5) it.server.down = false;
        if (before == 7) it.server.typed = it.codes.single;
      };
      final steps = await it.joining.pair(home).toList();
      expect(steps.map((s) => s.runtimeType), [CodeShown, Answering, Answering, Joined]);
      expect(steps.whereType<Answering>().map((a) => a.now), [false, true]);
      expect(it.codes, hasLength(1));
      expect(it.server.sessions.toSet(), hasLength(1));
    });

    test('a proof the server does not take spends the code, and another is shown', () async {
      final it = made();
      it.server.proofAnswer = (403, '{ "error": { "word": "refused", "message": "No." } }');
      it.server.onAsk = (before, path) {
        if (before == 0) it.server.typed = it.codes.single;
        if (path == '/v1/pairing' && it.codes.length == 2) {
          it.server.proofAnswer = null;
          it.server.typed = it.codes.last;
        }
      };
      final steps = await it.joining.pair(home).toList();
      expect(steps.whereType<CodeShown>().map((c) => c.afterAnother), [false, true]);
      expect(steps.last, isA<Joined>());
      expect(it.server.asked.where((p) => p == '/v1/pairing/proof'), hasLength(2));
    });

    test('a handover that cannot be read spends the code too', () async {
      final it = made();
      it.server.proofAnswer = (200, '{ "sealed": "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA" }');
      it.server.onAsk = (before, path) {
        if (before == 0) it.server.typed = it.codes.single;
        if (path == '/v1/pairing' && it.codes.length == 2) {
          it.server.proofAnswer = null;
          it.server.typed = it.codes.last;
        }
      };
      final steps = await it.joining.pair(home).toList();
      expect(steps.whereType<CodeShown>(), hasLength(2));
      expect(steps.last, isA<Joined>());
    });

    test('once nobody listens, nothing more is asked', () async {
      final it = made();
      final heard = <PairingStep>[];
      late final StreamSubscription<PairingStep> listening;
      final left = Completer<void>();
      it.server.onAsk = (before, _) {
        if (before == 4) {
          unawaited(listening.cancel());
          left.complete();
        }
      };
      listening = it.joining.pair(home).listen(heard.add);
      await left.future;
      final asked = it.server.asked.length;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(it.server.asked.length, lessThanOrEqualTo(asked + 1));
      expect(heard.whereType<Joined>(), isEmpty);
    });
  });
}
