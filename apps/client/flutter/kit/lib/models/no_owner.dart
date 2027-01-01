import '../domain/ports.dart';
import '../domain/server.dart';
import 'find_server.dart';
import 'model.dart';

/// The page of a server that has no owner yet, on a device that shows no
/// page to make it somebody's at: one sentence in the code's place, and
/// the server asked where it stands again by itself, so that its code
/// shows once it has an owner. No word is typed here, and none is proved
/// from here.
class NoOwnerModel extends Model {
  NoOwnerModel({
    required this.server,
    required ServerJoining joining,
    required EventLog log,
    Future<void> Function()? pause,
  })  : _joining = joining,
        _log = log,
        _pause = pause ?? (() => Future<void>.delayed(const Duration(seconds: 5))),
        state = server.stands;

  final Chosen server;
  final ServerJoining _joining;
  final EventLog _log;
  final Future<void> Function() _pause;

  /// Where the server stands, as it last said.
  FirstStart state;

  /// For as long as the page shows, or until the server has its owner:
  /// true once it has, and the page gives way to the code.
  Future<bool> watch() async {
    while (!hasLeft && state != FirstStart.owned) {
      await _pause();
      if (hasLeft) break;
      final now = await _joining.stands(server.address);
      if (hasLeft) break;
      if (now == null || now == state) continue;
      _log.note('first start: ${server.address.shown} says that it is ${now.name}');
      state = now;
      changed();
    }
    return state == FirstStart.owned;
  }
}
