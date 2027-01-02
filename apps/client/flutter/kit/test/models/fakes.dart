// What the models' tests hand a model in the ports' places: each does
// what a test tells it to, and keeps what it was asked.

import 'dart:async';
import 'dart:typed_data';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/failure.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:ecran_kit/domain/titles.dart';

class Lines implements EventLog {
  final List<String> lines = [];
  @override
  void note(String line) => lines.add(line);
}

/// A pause a test ends by its own hand: a loop that waits on it takes one
/// turn each time.
class Pauses {
  final List<Completer<void>> _waiting = [];
  int asked = 0;

  Future<void> call() {
    asked++;
    final one = Completer<void>();
    _waiting.add(one);
    return one.future;
  }

  /// Ends the pause that is waited on, and lets what follows it run.
  Future<void> end() async {
    _waiting.removeAt(0).complete();
    await settled();
  }
}

/// Lets everything that is due run.
Future<void> settled() => Future<void>.delayed(Duration.zero);

class FakeFinding implements ServerFinding {
  // A test's own, ended with the test.
  // ignore: close_sinks
  late StreamController<List<FoundServer>> found;
  int listeners = 0;

  @override
  Stream<List<FoundServer>> servers() {
    found = StreamController<List<FoundServer>>(onListen: () => listeners++, onCancel: () => listeners--);
    return found.stream;
  }
}

class FakeJoining implements ServerJoining {
  /// What `look` throws; null: the server is taken.
  JoiningFault? fault;

  /// What a server says of its owner, one answer an ask, the last one
  /// again after it; empty: it does not say.
  List<FirstStart?> says = [];
  final List<String> looked = [];
  final List<String> stood = [];

  /// A look that a test ends itself.
  Completer<void>? held;

  // ignore: close_sinks
  StreamController<PairingStep>? pairing;
  int pairings = 0;
  bool pairingLeft = false;
  String? pairedAs;

  @override
  Future<void> look(ServerAddress at) async {
    looked.add(at.text);
    if (held != null) await held!.future;
    if (fault != null) throw fault!;
  }

  @override
  Future<FirstStart?> stands(ServerAddress at) async {
    stood.add(at.text);
    if (says.isEmpty) return null;
    return says.length > 1 ? says.removeAt(0) : says.first;
  }

  @override
  Stream<PairingStep> pair(ServerAddress at, {String? name}) {
    pairings++;
    pairedAs = name;
    pairing = StreamController<PairingStep>(onCancel: () => pairingLeft = true);
    return pairing!.stream;
  }
}

/// A door a test opens, and sends through as a phone would.
class FakeDoor implements PhoneDoor {
  /// Whether this device can listen.
  bool opens = true;

  /// An opening that a test ends itself.
  Completer<void>? held;
  int opened = 0;
  int closed = 0;
  DoorPage? page;
  String? Function(String typed)? _onSent;

  @override
  Future<OpenDoor?> open({required DoorPage page, required String? Function(String typed) onSent}) async {
    if (held != null) await held!.future;
    if (!opens) return null;
    opened++;
    this.page = page;
    _onSent = onSent;
    return _FakeOpen(this, 'k7m2q9x$opened');
  }

  /// A phone sends what it typed; what it is told of it.
  String? phoneSends(String typed) => _onSent!(typed);
}

class _FakeOpen implements OpenDoor {
  _FakeOpen(this._door, this._word);
  final FakeDoor _door;
  final String _word;

  @override
  String get address => 'http://$shown';
  @override
  String get shown => '192.168.1.57:41873/$_word';

  @override
  Future<void> close() async => _door.closed++;
}

class FakeStore implements ServerLinkStore {
  FakeStore([this.kept]);
  ServerLink? kept;
  bool keeps = true;
  final List<ServerLink?> saved = [];

  @override
  Future<ServerLink?> load() async => kept;

  @override
  Future<bool> save(ServerLink? link) async {
    saved.add(link);
    if (keeps) kept = link;
    return keeps;
  }
}

ServerLink linkTo(String address, {String? name, String credential = 'AAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB'}) =>
    ServerLink(address: ServerAddress.typed(address), key: Uint8List.fromList(List.generate(91, (i) => i)), credential: credential, name: name);

ListedTitle film(String id, {String? name, int? year, bool? here, Set<Picture> pictures = const {}}) =>
    ListedTitle(id: id, kind: TitleKind.film, name: name, year: year, here: here, pictures: pictures);

/// A library that answers what a test tells it to. An answer that is an
/// `Exception` is thrown.
class FakeLibrary implements Library {
  Object serverRows = const ServerRows(rows: [], partial: false);
  final Map<ShelfPage, Object> named = {};
  final Map<String, Object> shelfTitles = {};
  final Map<String, Object> details = {};
  final Map<String, Uint8List?> pictures = {};
  final List<String> asked = [];
  bool closed = false;

  T _answer<T>(Object? said) => said is Exception ? throw said : said as T;

  @override
  Future<ServerRows> rows() async {
    asked.add('rows');
    return _answer(serverRows);
  }

  @override
  Future<List<NamedShelf>> shelves(ShelfPage page) async {
    asked.add('shelves ${page.name}');
    return _answer(named[page] ?? const NoCatalogue());
  }

  @override
  Future<Shelf> shelf(String id) async {
    asked.add('shelf $id');
    final said = shelfTitles[id] ?? const Failure(FailureKind.status, number: 404);
    return said is List<ListedTitle> ? Shelf(id: id, titles: said) : _answer(said);
  }

  @override
  Future<TitleDetail> title(String id, TitleKind kind) async {
    asked.add('title $id');
    final said = details[id] ?? const Failure(FailureKind.unknownTitle);
    return said is ListedTitle ? TitleDetail(title: said) : _answer(said);
  }

  @override
  Future<Uint8List?> picture(String id, Picture which) async {
    asked.add('picture $id ${which.name}');
    return pictures['$id ${which.name}'];
  }

  @override
  void close() => closed = true;
}
