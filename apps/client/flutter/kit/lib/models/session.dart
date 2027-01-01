import '../domain/ports.dart';
import '../domain/server.dart';
import 'model.dart';

/// Which server the app talks to, kept between launches. With none, the
/// app shows the page that joins one; with one that no longer takes this
/// device, or at whose address another answers, the page that says so.
class SessionModel extends Model {
  SessionModel({required ServerLinkStore store, required EventLog log})
      : _store = store,
        _log = log;

  final ServerLinkStore _store;
  final EventLog _log;

  /// What was kept was read: until then the app shows nothing.
  bool hasBegun = false;

  ServerLink? link;

  /// The server that no longer takes this device, until it is joined
  /// again or another is.
  ServerLink? parted;

  /// The server this device was paired with, while another answers at its
  /// address. It is kept as it was: the app looks again at its next
  /// start, and when somebody asks it to.
  ServerLink? strange;

  /// Reads what was kept, as the app starts.
  Future<void> begin() async {
    final kept = await _store.load();
    if (kept != null && kept.isParted) {
      parted = kept;
      _log.note('session: $kept no longer takes this device');
    } else {
      link = kept;
      _log.note(kept == null ? 'session: no server yet' : 'session: $kept');
    }
    hasBegun = true;
    changed();
  }

  /// The app is joined to this server from now on.
  Future<void> connect(ServerLink joined) async {
    link = joined;
    parted = null;
    strange = null;
    _log.note('session: $joined');
    changed();
    if (!await _store.save(joined)) {
      _log.note('session: the server could not be kept; it holds for this launch only');
    }
  }

  Future<void> forget() async {
    link = null;
    parted = null;
    strange = null;
    _log.note('session: the server is forgotten');
    changed();
    await _store.save(null);
  }

  /// The server asked on `from` no longer takes this device: what opened
  /// it is forgotten at once, and the page that says so comes. An answer
  /// to a link the app has left since changes nothing.
  Future<void> part(ServerLink from) async {
    if (link != from) return;
    final left = from.parted;
    link = null;
    parted = left;
    _log.note('session: $left no longer takes this device');
    changed();
    await _store.save(left);
  }

  /// Another server answers where the one asked on `on` did: the page
  /// that says so comes. **Nothing is forgotten**, since it may be the
  /// network somebody is on, and pass.
  void anotherAnswers(ServerLink on) {
    if (link != on) return;
    _log.note('session: another server answers where $on did; nothing was sent to it');
    link = null;
    strange = on;
    changed();
  }

  /// Somebody came back to the app: the server is asked again, where
  /// another had answered.
  void lookAgain() {
    final back = strange;
    if (back == null) return;
    _log.note('session: $back is looked for again');
    link = back;
    strange = null;
    changed();
  }
}
