import 'dart:async';

import '../domain/address.dart';
import '../domain/ports.dart';
import '../domain/server.dart';
import '../phrasebook/phrasebook.dart';
import 'find_server.dart';
import 'model.dart';

/// The page that shows a code, until somebody typed it at the server's
/// own pages. Nothing is typed here, and the page says where it is typed
/// (`CodePlace`): a view draws what that says and decides nothing.
class PairModel extends Model {
  /// `own`: this machine's own addresses, handed on a device a server can
  /// run on; a television is handed none.
  PairModel({
    required this.server,
    required ServerJoining joining,
    required Phrasebook phrases,
    OwnAddresses? own,
  })  : _joining = joining,
        _phrases = phrases,
        place = CodePlace(server.address, own: own),
        status = phrases.setup.waitingForTheCode;

  final Chosen server;
  final ServerJoining _joining;
  final Phrasebook _phrases;
  StreamSubscription<PairingStep>? _pairing;

  /// Where the code is typed: the server's page at a name with a
  /// certificate; at an address of the home's, the ways to the server's
  /// pages that are open.
  final CodePlace place;

  /// "1234 5678"; null for the moment before there is one.
  String? code;

  /// What the page says under the code.
  String status;

  /// The server is there and waited for: the page shows that it waits.
  bool isAnswering = true;
  bool _afterAnother = false;

  /// For as long as the page shows. The server, once it is joined; null
  /// where the page was left before.
  Future<ServerLink?> run() {
    final done = Completer<ServerLink?>();
    _pairing = _joining.pair(server.address, name: server.name).listen(
      (step) {
        switch (step) {
          case CodeShown(:final shown, :final afterAnother):
            code = shown;
            _afterAnother = afterAnother;
          case Answering(:final now):
            isAnswering = now;
          case Joined(:final link):
            if (!done.isCompleted) done.complete(link);
            return;
        }
        status = !isAnswering
            ? _phrases.setup.notAnswering(server.called)
            : _afterAnother
                ? _phrases.setup.thatWasAnotherCode
                : _phrases.setup.waitingForTheCode;
        changed();
      },
      onDone: () {
        if (!done.isCompleted) done.complete(null);
      },
    );
    _left = () {
      if (!done.isCompleted) done.complete(null);
    };
    return done.future;
  }

  void Function()? _left;

  @override
  void leave() {
    unawaited(_pairing?.cancel());
    _pairing = null;
    _left?.call();
    super.leave();
  }
}
