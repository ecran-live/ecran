// What a page's model asks for, each as an interface: the ways to a
// server, the home's network, where a server is kept, the log. A model
// sees these and no adapter; the app's root hands it one.

import 'dart:typed_data';

import 'address.dart';
import 'language.dart';
import 'server.dart';
import 'titles.dart';

/// A server that says on the home's network that it is there.
class FoundServer {
  const FoundServer({required this.name, this.address});

  /// What it calls itself. It proves nothing: whoever is on the network
  /// may say any name. The pairing proves the server. The network holds
  /// each name once.
  final String name;

  /// Null while it is not known, or where what the server said is no
  /// address: one that lost its power may stay in the list a while.
  final ServerAddress? address;

  @override
  bool operator ==(Object other) => other is FoundServer && other.name == name && other.address == address;

  @override
  int get hashCode => Object.hash(name, address);
}

/// Where the servers of the home's network are found.
abstract interface class ServerFinding {
  /// The whole list each time it changes, for as long as it is listened
  /// to. A network that cannot be looked through gives an empty list.
  Stream<List<FoundServer>> servers();
}

/// What the page a phone is shown says, in the device's language. They
/// are words and nothing else: whatever serves the page draws each as
/// text.
class DoorPage {
  const DoorPage({
    required this.language,
    required this.asks,
    required this.send,
    required this.hint,
    required this.sent,
    required this.then,
    required this.another,
  });

  /// Two letters: the language the page says it is in.
  final String language;

  /// What the one field is for, over it.
  final String asks;

  /// The button.
  final String send;

  /// Under the button: what an address is.
  final String hint;

  /// Once an address was taken: that it was, what the device does with
  /// it, and the way back to the field.
  final String sent;
  final String then;
  final String another;
}

/// A page this device serves on the home's network while one of its own
/// pages shows, so that an address is typed on a phone and not with a
/// remote. It takes one text, and hands it on as it was typed.
abstract interface class PhoneDoor {
  /// Opens it. Null where this device cannot listen, or has no address
  /// of a home's network.
  ///
  /// `onSent` is told what a phone typed. It gives back null where that
  /// is taken, and else the sentence the phone is shown over its field.
  Future<OpenDoor?> open({required DoorPage page, required String? Function(String typed) onSent});
}

/// The door, while it is open.
abstract interface class OpenDoor {
  /// What a phone opens, whole: `http://192.168.1.57:41873/k7m2q9xt`.
  /// Its last part is made anew at every opening.
  String get address;

  /// The same as it is typed on a phone: without its scheme.
  String get shown;

  /// Shuts it: nothing listens after, and a phone that is still there is
  /// cut off.
  Future<void> close();
}

/// Why a server cannot be joined at an address.
enum JoiningFault implements Exception {
  /// Nothing answers there, or something that is no Ecran server.
  noServer,

  /// A server that speaks no contract this app speaks.
  speaksAnother,

  /// A server that does not go by that name: one is asked by its address
  /// in numbers unless its operator named it otherwise.
  notByThatName,
}

/// What a pairing has to say while it goes on.
sealed class PairingStep {
  const PairingStep();
}

/// The code to show. `afterAnother`: the one before it was spent on a
/// server that was given another code.
final class CodeShown extends PairingStep {
  const CodeShown(this.shown, {required this.afterAnother});

  /// `1234 5678`.
  final String shown;
  final bool afterAnother;
}

/// The server did not answer, or does again. The code stands.
final class Answering extends PairingStep {
  const Answering(this.now);
  final bool now;
}

/// The device is paired, and this is what is kept of the server.
final class Joined extends PairingStep {
  const Joined(this.link);
  final ServerLink link;
}

/// How a server is joined: what answers at an address, where it stands
/// with its owner, and the pairing by a code shown here and typed at the
/// server's own pages.
abstract interface class ServerJoining {
  /// Whether a server this app can speak to answers there. It throws a
  /// [JoiningFault] and nothing else.
  Future<void> look(ServerAddress at);

  /// Where a server that was chosen stands with its owner, as it says at
  /// home. Null where it does not say: it cannot be asked, or is asked
  /// from outside its home.
  Future<FirstStart?> stands(ServerAddress at);

  /// Shows codes and asks until the device is paired, or until nobody
  /// listens any longer. `name`: what the server calls itself, where it
  /// was found by it.
  Stream<PairingStep> pair(ServerAddress at, {String? name});
}

/// Where the server the app is paired with is kept between launches:
/// where the system keeps a secret, and in no backup.
abstract interface class ServerLinkStore {
  Future<ServerLink?> load();

  /// False where it could not be kept: it then holds for this launch.
  Future<bool> save(ServerLink? link);
}

/// What a paired device asks of its server to show its library, in the
/// language the app speaks. Each throws a `Failure`, or `NoCatalogue`
/// where the server keeps none, and nothing else.
abstract interface class Library {
  /// The server's own rows: its collection's, and those its plugins bring.
  Future<ServerRows> rows();

  /// Which shelves of the catalogue a page has.
  Future<List<NamedShelf>> shelves(ShelfPage page);

  /// A shelf's titles, by the server's word for it.
  Future<Shelf> shelf(String id);

  /// What the server says of one title.
  Future<TitleDetail> title(String id, TitleKind kind);

  /// A picture's bytes, asked for with the device's credential as
  /// everything is. Null where there is none, or it cannot be asked now.
  Future<Uint8List?> picture(String id, Picture which);

  /// Ends the connections that were this library's alone.
  void close();
}

/// The pictures of a server's catalogue, as a page asks for them: each
/// as its bytes, from what this device kept where it has it, and from
/// the server with the device's credential where it has not. **A page is
/// handed no address of a picture's.**
abstract interface class TitlePictures {
  /// The server the pictures are asked of, from now on, and the language
  /// they are asked in; null: none is.
  void use(Library? library, {AppLanguage language = AppLanguage.english});

  /// Null where there is none, or the server cannot be asked now and
  /// nothing was kept.
  Future<Uint8List?> picture(String id, Picture which);

  /// Everything kept here is thrown away: the app is joined to another
  /// server, whose pictures are another's.
  Future<void> forget();
}

/// The app's log: English, for whoever reads it. No line holds a
/// credential, a code or what somebody typed.
abstract interface class EventLog {
  void note(String line);
}
