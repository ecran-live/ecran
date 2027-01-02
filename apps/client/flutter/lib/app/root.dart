// The app's composition root: what the pages are handed. It is made of
// ports, and the one place that names an adapter is what makes it for a
// device (`on_android.dart`); a test makes it of its own.

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/models/no_owner.dart';
import 'package:ecran_kit/models/pair.dart';
import 'package:ecran_kit/models/session.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';

class Root {
  Root({
    required this.finder,
    required this.joining,
    required ServerLinkStore store,
    required this.log,
    required AppLanguage language,
  })  : phrases = Phrasebook.of(language, device: Device.tv),
        session = SessionModel(store: store, log: log);

  final ServerFinding finder;
  final ServerJoining joining;
  final EventLog log;

  /// The television's own language where the app speaks it, English
  /// where it does not.
  final Phrasebook phrases;

  /// Which server the app is joined to.
  final SessionModel session;

  FindServerModel finding() => FindServerModel(finder: finder, joining: joining, log: log, phrases: phrases);

  /// A television is handed none of its own addresses: no server runs
  /// on one.
  PairModel pairing(Chosen server) => PairModel(server: server, joining: joining, phrases: phrases);

  NoOwnerModel noOwner(Chosen server) => NoOwnerModel(server: server, joining: joining, log: log);
}
