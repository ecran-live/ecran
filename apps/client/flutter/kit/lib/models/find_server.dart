import 'dart:async';

import '../domain/address.dart';
import '../domain/ports.dart';
import '../domain/server.dart';
import '../phrasebook/phrasebook.dart';
import 'model.dart';

/// The server to pair with.
class Chosen {
  const Chosen({required this.address, this.name, this.stands = FirstStart.owned});
  final ServerAddress address;
  final String? name;

  /// Where it stands with its owner, as it said when it was chosen: one
  /// with none is made somebody's before any device is paired by a code.
  /// `owned` where it did not say.
  final FirstStart stands;

  /// What the pages call it: its name, or its address.
  String get called => name ?? address.shown;
}

/// The page that finds a server: those of the home's network by their
/// names, and an address typed where the one wanted is not among them. A
/// server is asked what it is before it is taken, and whether it has an
/// owner; which one it is, the pairing then proves.
class FindServerModel extends Model {
  FindServerModel({
    required ServerFinding finder,
    required ServerJoining joining,
    required EventLog log,
    required Phrasebook phrases,
    Future<void> Function()? settle,
  })  : _finder = finder,
        _joining = joining,
        _log = log,
        _phrases = phrases,
        _settle = settle ?? (() => Future<void>.delayed(const Duration(seconds: 2)));

  final ServerFinding _finder;
  final ServerJoining _joining;
  final EventLog _log;
  final Phrasebook _phrases;
  final Future<void> Function() _settle;
  StreamSubscription<List<FoundServer>>? _looking;

  List<FoundServer> servers = const [];

  /// What is being asked, in words; null: nothing is.
  String? asking;

  /// Why the last one chosen was not taken.
  String? problem;

  /// The network was looked through for a moment: a page with no server
  /// by then says so, and one found later leaves the focus where it is.
  bool hasSettled = false;

  /// Begins to look, for as long as the page shows.
  void look() {
    if (_looking != null || hasLeft) return;
    unawaited(_settle().then((_) {
      hasSettled = true;
      changed();
    }));
    _looking = _finder.servers().listen((list) {
      if (list.length != servers.length) _log.note('finding: ${list.length} server(s) on the network');
      servers = List.unmodifiable(list);
      changed();
    });
  }

  @override
  void leave() {
    unawaited(_looking?.cancel());
    _looking = null;
    super.leave();
  }

  /// One of the list, pressed. Null: it is not taken, and the page says
  /// why (`problem`).
  Future<Chosen?> choose(FoundServer server) async {
    if (asking != null) return null;
    final address = server.address;
    if (address == null) {
      problem = _phrases.setup.noServerAt(server.name);
      changed();
      return null;
    }
    return _ask(Chosen(address: address, name: server.name));
  }

  /// An address, as it was typed.
  Future<Chosen?> chooseTyped(String typed) async {
    if (asking != null) return null;
    final ServerAddress address;
    try {
      address = ServerAddress.typed(typed);
    } on NeedsHttps catch (fault) {
      problem = _phrases.setup.needsHttps(fault.host);
      changed();
      return null;
    } on AddressFault {
      problem = _phrases.setup.notAnAddress;
      changed();
      return null;
    }
    return _ask(Chosen(address: address));
  }

  Future<Chosen?> _ask(Chosen chosen) async {
    problem = null;
    asking = _phrases.setup.asking(chosen.called);
    changed();
    try {
      await _joining.look(chosen.address);
      // Only the one that was pressed is asked, and only once it is known
      // for a server. One that does not say is paired by a code.
      final stands = await _joining.stands(chosen.address) ?? FirstStart.owned;
      if (stands != FirstStart.owned) _log.note('joining: ${chosen.address.shown} says that it has no owner yet');
      return hasLeft ? null : Chosen(address: chosen.address, name: chosen.name, stands: stands);
    } on JoiningFault catch (fault) {
      _log.note('joining: ${chosen.address.shown} was not taken: ${fault.name}');
      problem = switch (fault) {
        JoiningFault.noServer => _phrases.setup.noServerAt(chosen.called),
        JoiningFault.speaksAnother => _phrases.setup.speaksAnotherAt(chosen.called),
        JoiningFault.notByThatName => _phrases.setup.notByThatName(chosen.address.shown),
      };
      return null;
    } finally {
      asking = null;
      changed();
    }
  }
}
