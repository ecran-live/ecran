import 'dart:async';

import '../domain/address.dart';
import '../domain/ports.dart';
import '../domain/server.dart';
import '../phrasebook/phrasebook.dart';
import '../picture/picture.dart';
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
///
/// **An address is typed on a phone where the device can serve a page**
/// (`another`): the door is open from that press until the page is left,
/// and at no other time. **What a phone sent is shown and asked about
/// before anything is sent to it** (`sent`, `connect`, `notThisOne`):
/// anybody on the home's network who learns the door's address can send
/// one. While one is asked about, or asked, no second one takes its
/// place.
class FindServerModel extends Model {
  FindServerModel({
    required ServerFinding finder,
    required ServerJoining joining,
    required EventLog log,
    required Phrasebook phrases,
    PhoneDoor? door,
    Future<void> Function()? settle,
  })  : _finder = finder,
        _joining = joining,
        _log = log,
        _phrases = phrases,
        _door = door,
        _settle = settle ?? (() => Future<void>.delayed(const Duration(seconds: 2)));

  final ServerFinding _finder;
  final ServerJoining _joining;
  final PhoneDoor? _door;
  bool _isOpening = false;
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

  /// The door a phone comes in by, while it is open, and the picture of
  /// its address; null: it is shut. A picture may be none where the
  /// address is longer than one holds: the address in words is there.
  OpenDoor? door;
  PhonePicture? picture;

  /// The address a phone sent, which the page shows and asks about.
  /// Nothing was sent to it.
  ServerAddress? sent;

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
    // The door is shut with the page, whichever way the page went.
    final open = door;
    door = null;
    picture = null;
    sent = null;
    if (open != null) {
      unawaited(open.close());
      _log.note('the door: shut');
    }
    super.leave();
  }

  /// "Another server": opens the door. False where this device cannot:
  /// the page then has the remote's way alone.
  Future<bool> another() async {
    if (door != null) return true;
    final way = _door;
    if (way == null || _isOpening || hasLeft) return false;
    _isOpening = true;
    final OpenDoor? open;
    try {
      open = await way.open(page: _phonesPage(), onSent: _sentByAPhone);
    } finally {
      _isOpening = false;
    }
    if (open == null) {
      _log.note('the door: this device cannot listen');
      return false;
    }
    // The page went while the door was opened: nothing is left listening.
    if (hasLeft) {
      unawaited(open.close());
      return false;
    }
    door = open;
    picture = PhonePicture.of(open.address);
    problem = null;
    _log.note('the door: open');
    changed();
    return true;
  }

  /// Shuts the door: the remote's way was chosen, or the page with the
  /// picture was left.
  void shut() {
    final open = door;
    if (open == null) return;
    door = null;
    picture = null;
    sent = null;
    unawaited(open.close());
    _log.note('the door: shut');
    changed();
  }

  /// "Connect", of the address a phone sent: asked as one that was typed.
  Future<Chosen?> connect() async {
    final address = sent;
    if (address == null || asking != null) return null;
    sent = null;
    return _ask(Chosen(address: address));
  }

  /// "Not this one": the address is let go, and nobody was asked.
  void notThisOne() {
    if (sent == null) return;
    sent = null;
    _log.note('the door: what a phone sent was not taken');
    changed();
  }

  /// What a phone typed at the door. Null: it is taken, which is to say
  /// shown and asked about; else what the phone is told.
  String? _sentByAPhone(String typed) {
    final setup = _phrases.setup;
    // The address under the question is the one that is asked: a second
    // one does not take its place.
    if (door == null || sent != null || asking != null) return setup.phoneAskingAboutAnother;
    final ServerAddress address;
    try {
      address = ServerAddress.typed(typed);
    } on NeedsHttps catch (fault) {
      return setup.needsHttps(fault.host);
    } on AddressFault {
      return setup.notAnAddress;
    }
    sent = address;
    problem = null;
    _log.note('the door: a phone sent an address');
    changed();
    return null;
  }

  DoorPage _phonesPage() {
    final setup = _phrases.setup;
    return DoorPage(
      language: _phrases.language.code,
      asks: setup.phoneAsksTheAddress,
      send: setup.phoneSends,
      hint: setup.phoneOnlyTheAddress,
      sent: setup.phoneSent,
      then: setup.phoneThenTheDevice,
      another: setup.phoneSendsAnother,
    );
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
