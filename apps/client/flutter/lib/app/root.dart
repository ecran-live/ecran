// The app's composition root: what the pages are handed. It is made of
// ports, and the one place that names an adapter is what makes it for a
// device (`on_android.dart`); a test makes it of its own.

import 'dart:async';

import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/models/find_server.dart';
import 'package:ecran_kit/models/library.dart';
import 'package:ecran_kit/models/no_owner.dart';
import 'package:ecran_kit/models/pair.dart';
import 'package:ecran_kit/models/session.dart';
import 'package:ecran_kit/phrasebook/phrasebook.dart';

/// What a paired device asks its server through, made for the server
/// it is joined to. `parted` is told when that server says this device
/// is none of its own any longer, `another` when another server answers
/// at its address.
typedef LibraryFor = Library Function(ServerLink link, {required void Function() parted, required void Function() another});

/// The library of the server the app is joined to, for as long as it is:
/// made with what is kept of the server, and ended with it.
class Joined {
  Joined._(this._library, this.model, this.pictures);

  final Library _library;

  /// The library under a remote: its pages are asked of this server.
  final LibraryModel model;

  /// That server's pictures.
  final TitlePictures pictures;

  /// The app is no longer joined to it: its pages are left, no picture
  /// is asked of it, and its connections are ended.
  void leave() {
    model.leave();
    pictures.use(null);
    _library.close();
  }
}

class Root {
  Root({
    required this.finder,
    required this.joining,
    required ServerLinkStore store,
    required this.log,
    required AppLanguage language,
    required this.libraryFor,
    required this.pictures,
    this.door,
  })  : phrases = Phrasebook.of(language, device: Device.tv),
        session = SessionModel(store: store, log: log);

  final ServerFinding finder;
  final ServerJoining joining;
  final EventLog log;

  final LibraryFor libraryFor;

  /// The pictures of the catalogue of whichever server the app is joined
  /// to, and where this device keeps them.
  final TitlePictures pictures;

  /// The page the television serves for a phone; null where a device
  /// has none.
  final PhoneDoor? door;

  /// The television's own language where the app speaks it, English
  /// where it does not.
  final Phrasebook phrases;

  /// Which server the app is joined to.
  final SessionModel session;

  FindServerModel finding() => FindServerModel(finder: finder, joining: joining, log: log, phrases: phrases, door: door);

  /// A television is handed none of its own addresses: no server runs
  /// on one.
  PairModel pairing(Chosen server) => PairModel(server: server, joining: joining, phrases: phrases);

  NoOwnerModel noOwner(Chosen server) => NoOwnerModel(server: server, joining: joining, log: log);

  /// A pairing was made: the app is joined to that server from now on.
  /// **What was kept of another server's pictures goes first.**
  Future<void> connect(ServerLink joined) async {
    await pictures.forget();
    await session.connect(joined);
  }

  /// The library of the server the app is joined to. **A server that
  /// takes this television back, or at whose address another answers,
  /// is told to the session by whichever ask met it.**
  Joined joined(ServerLink link) {
    final library = libraryFor(
      link,
      parted: () => unawaited(session.part(link)),
      another: () => session.anotherAnswers(link),
    );
    pictures.use(library, language: phrases.language);
    return Joined._(library, LibraryModel(library: library, log: log, phrases: phrases), pictures);
  }
}
