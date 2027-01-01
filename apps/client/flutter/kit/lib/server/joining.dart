// Joining an Ecran server: what answers at an address, where it stands
// with its owner, and the pairing by a code (docs/spec/pairing.md), the
// device's side of it.
//
// - **One ask for a code's life.** The device sends the same message
//   every few seconds until it is answered, so that the server, which
//   keeps nothing of it, tells it the same again.
// - **One answer for a code.** An answer that does not prove that the
//   server holds the code spends it, and another is made.
// - **The new code waits for the old answer to go.** What the owner typed
//   stands at the server for a minute and would spend the new code as it
//   did the one before. The same ask is told the same while it stands,
//   and is no new answer, so the spent ask is sent on until it is told
//   something else; the new code is asked with from then.
// - **The proof is sent again as it was** where its answer was lost on
//   the way: the server then says the same, and nothing is made twice.

import 'dart:async';

import '../domain/address.dart';
import '../domain/code.dart';
import '../domain/ports.dart';
import '../domain/server.dart';
import '../pairing/pairing.dart';
import 'exchange.dart';
import 'ways.dart';
import 'wire.dart';

class EcranJoining implements ServerJoining {
  /// `device`: what this one is called in the server's list. `platform`:
  /// one of the contract's words for what it runs on. `pause`: between
  /// two asks of a pairing. `code`: where a new code comes from.
  EcranJoining(
    this._ways, {
    required this.device,
    required this.platform,
    required this.log,
    Future<void> Function()? pause,
    PairingCode Function()? code,
  })  : _pause = pause ?? (() => Future<void>.delayed(const Duration(seconds: 3))),
        _code = code ?? PairingCode.make;

  final EcranWays _ways;
  final String device;
  final String platform;
  final EventLog log;
  final Future<void> Function() _pause;
  final PairingCode Function() _code;

  @override
  Future<void> look(ServerAddress at) async {
    try {
      await _ways.look(at);
    } on SpeaksAnother {
      throw JoiningFault.speaksAnother;
    } on NotByThatName {
      throw JoiningFault.notByThatName;
    } on NoServerThere {
      throw JoiningFault.noServer;
    } on AskFault {
      throw JoiningFault.noServer;
    }
  }

  @override
  Future<FirstStart?> stands(ServerAddress at) async {
    try {
      return await _ways.firstStart(at);
    } on AskFault {
      return null;
    } on Refusal {
      return null;
    } on NotTheContract {
      return null;
    }
  }

  @override
  Stream<PairingStep> pair(ServerAddress at, {String? name}) {
    final pairing = _Pairing(this, at, name);
    return pairing.steps.stream;
  }
}

/// Nobody listens any longer.
class _Left implements Exception {
  const _Left();
}

/// A code that paired nothing: what was asked with it, and what the
/// server told it, where that was the answer of another code.
class _Spent {
  const _Spent(this.ask, this.answer);
  final PairingAsk ask;
  final PairingAnswered? answer;
}

/// One pairing, from its first code to the device joined, or to nobody
/// listening.
class _Pairing {
  _Pairing(this._joining, this._at, this._name) {
    steps = StreamController<PairingStep>(onListen: _run, onCancel: () => _left = true);
  }

  final EcranJoining _joining;
  final ServerAddress _at;
  final String? _name;
  late final StreamController<PairingStep> steps;
  bool _left = false;
  bool _answers = true;

  void _say(PairingStep step) {
    if (!_left) steps.add(step);
  }

  Future<void> _run() async {
    _joining.log.note('pairing: a code is on the screen for ${_at.shown}');
    _Spent? before;
    try {
      while (true) {
        final (link, spent) = await _oneCode(before);
        if (link != null) {
          _joining.log.note('pairing: this device is paired with $link');
          _say(Joined(link));
          break;
        }
        before = spent;
        await _wait();
      }
    } on _Left {
      // The page was left: the code is nobody's.
    }
    if (!_left) await steps.close();
  }

  Future<void> _wait() async {
    await _joining._pause();
    if (_left) throw const _Left();
  }

  /// A code from its making to its end: the server joined, or what was
  /// spent.
  Future<(ServerLink?, _Spent?)> _oneCode(_Spent? before) async {
    final code = _joining._code();
    final ask = PairingAsk(code.digits);
    _say(CodeShown(code.shown, afterAnother: before != null));
    final told = before?.answer;
    if (before != null && told != null) {
      await _untilAnswered(() => _joining._ways.ask(_at, before.ask), will: (answer) => !told.isTheSameAs(answer));
    }
    final answer = await _untilAnswered(() => _joining._ways.ask(_at, ask), will: (answer) => answer is PairingAnswered);
    if (answer is! PairingAnswered) return (null, _Spent(ask, null));
    final PairingSession session;
    try {
      session = ask.hear(answer.message, answer.proof);
    } on PairingFault {
      _joining.log.note('pairing: the server was given another code; a new one is shown');
      return (null, _Spent(ask, answer));
    }
    try {
      final link = await _untilAnswered(
        () => _joining._ways.prove(_at, ask, session, name: _joining.device, platform: _joining.platform),
        will: (_) => true,
        isTheProof: true,
      );
      return (ServerLink(address: link.address, key: link.key, credential: link.credential, name: _name), null);
    } on Refusal catch (refusal) {
      _joining.log.note('pairing: the server did not take the proof (HTTP ${refusal.status}); a new code is shown');
    } on NotTheContract {
      _joining.log.note('pairing: what the server handed over could not be read; a new code is shown');
    } on PairingFault {
      _joining.log.note('pairing: what the server handed over could not be read; a new code is shown');
    }
    return (null, _Spent(ask, null));
  }

  /// Asks the same until there is an answer that will do, and says when
  /// the server stops answering and when it does again. What the server
  /// refuses of the first step is its trouble and passes; of the second,
  /// it is the answer, as is a handover that cannot be read.
  Future<T> _untilAnswered<T>(Future<T> Function() ask, {required bool Function(T) will, bool isTheProof = false}) async {
    void answering(bool now) {
      if (now == _answers) return;
      _answers = now;
      _say(Answering(now));
    }

    while (true) {
      if (_left) throw const _Left();
      try {
        final answer = await ask();
        answering(true);
        if (will(answer)) return answer;
      } on Refusal catch (refusal) {
        if (isTheProof && refusal.word == ServerWord.refused) rethrow;
        answering(false);
      } on NotTheContract {
        if (isTheProof) rethrow;
        answering(false);
      } on PairingFault {
        if (isTheProof) rethrow;
        answering(false);
      } on AskFault {
        answering(false);
      }
      await _wait();
    }
  }
}
