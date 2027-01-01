// The ways to an Ecran server over the contract: what is asked before a
// device is paired, the pairing's two steps, and what a paired device
// asks. JSON both ways, a failure read as its word, the device's
// credential in one header and never in an address.
//
// **At an address of the home's everything a paired device asks is over
// TLS held to the key its pairing handed over**, on the port it was
// paired at, and never goes back to plain HTTP. At a name with a
// certificate the system judges the certificate.

import 'dart:convert';
import 'dart:typed_data';

import '../domain/address.dart';
import '../domain/failure.dart';
import '../domain/server.dart';
import '../domain/titles.dart';
import '../pairing/pairing.dart';
import 'exchange.dart';
import 'wire.dart';

export '../domain/failure.dart' show NoCatalogue;
export '../domain/server.dart' show ServerLink;

/// An answer that is not the one asked for.
class Refusal implements Exception {
  const Refusal(this.status, this.word);
  final int status;

  /// Null where the answer was no failure of the contract's: something
  /// else answers there, or something between.
  final String? word;

  @override
  String toString() => 'HTTP $status${word == null ? '' : ', "$word"'}';
}

/// What answers at an address is no Ecran server.
class NoServerThere implements Exception {
  const NoServerThere();
}

/// An Ecran server answers, and not to the name it was asked by: one is
/// asked by its address in numbers unless its operator named it otherwise.
class NotByThatName implements Exception {
  const NotByThatName();
}

/// How long an answer is waited for, by what is asked. A server asks its
/// plugins for its rows, and its source for what its catalogue has not
/// kept, before it answers.
abstract final class Patience {
  /// What a server is, where it stands, a pairing's steps.
  static const joining = Duration(seconds: 8);
  static const device = Duration(seconds: 15);
  static const catalogue = Duration(seconds: 30);
  static const rows = Duration(seconds: 65);
}

/// An Ecran server answers, of a contract this app does not speak.
class SpeaksAnother implements Exception {
  const SpeaksAnother();
}

typedef HeldExchange = Exchange Function(Uint8List key);

class EcranWays {
  EcranWays({required this.open, required this.held});

  /// The ways over Dart's own sockets, saying what the app is.
  factory EcranWays.overSockets({required String userAgent}) => EcranWays(
        open: SocketExchange(userAgent: userAgent),
        held: (key) => SocketExchange.heldTo(key, userAgent: userAgent),
      );

  /// The contract's version this app speaks.
  static const String contract = 'v1';

  /// For what is asked of a server a device is not paired with, and at a
  /// name with a certificate.
  final Exchange open;

  /// For a paired device at an address of the home's.
  final HeldExchange held;

  /// Whether an Ecran server that speaks this contract answers there. It
  /// throws [NoServerThere], [NotByThatName], [SpeaksAnother] or an
  /// [AskFault].
  Future<void> look(ServerAddress at) async {
    final Answer answer;
    try {
      answer = await open.send('GET', at.url('/v1/server'), headers: _json, timeout: Patience.joining);
    } on TooLarge {
      throw const NoServerThere();
    }
    // The one thing a server refuses of that question is the name it was
    // asked by.
    if (answer.status != 200) throw _word(answer) == ServerWord.refused ? const NotByThatName() : const NoServerThere();
    final bool speaks;
    try {
      speaks = readServerSpeaks(_text(answer), contract);
    } on NotTheContract {
      throw const NoServerThere();
    }
    if (!speaks) throw const SpeaksAnother();
  }

  /// Where a server stands with its owner. Asked of a server that was
  /// chosen, at home, and of no other.
  Future<FirstStart> firstStart(ServerAddress at) async =>
      readFirstStart(_text(await _answered(open, 'GET', at.url('/v1/first-start'))));

  /// The first step of a pairing, sent again every few seconds with the
  /// same message while the code stands.
  Future<PairingAnswer> ask(ServerAddress at, PairingAsk ask) async => readPairingAnswer(_text(await _answered(
        open,
        'POST',
        at.url('/v1/pairing'),
        body: writePairingAsk(session: ask.session, message: ask.message),
      )));

  /// The second step, sent once: the device's proof and what it says of
  /// itself, sealed; and what the server hands over, opened.
  Future<ServerLink> prove(
    ServerAddress at,
    PairingAsk ask,
    PairingSession session, {
    required String name,
    required String platform,
  }) async {
    final done = await _answered(
      open,
      'POST',
      at.url('/v1/pairing/proof'),
      body: writePairingProof(
        session: ask.session,
        proof: session.deviceProof,
        sealed: session.seal(utf8.encode(writeIntroduction(name: name, platform: platform))),
      ),
    );
    final Handover handover;
    try {
      handover = readHandover(utf8.decode(session.open(readPairingDone(_text(done)))));
    } on FormatException {
      throw const NotTheContract('the handover is no text');
    }
    return ServerLink(address: at, key: handover.key, credential: handover.credential);
  }

  /// What a paired device asks. `parted` is told when the server says the
  /// credential is no device's; `another` when another server answers at
  /// the address.
  PairedWays on(ServerLink link, {void Function()? parted, void Function()? another}) => PairedWays._(
        link,
        link.address.isPlain ? held(link.key) : open,
        closes: link.address.isPlain,
        parted: parted,
        another: another,
      );
}

const Map<String, String> _json = {'Accept': 'application/json'};

String _text(Answer answer) {
  try {
    return utf8.decode(answer.body);
  } on FormatException {
    throw const NotTheContract('the answer is no text');
  }
}

Future<Answer> _answered(Exchange over, String method, Uri url, {String? body}) async {
  final answer = await over.send(
    method,
    url,
    headers: {
      ..._json,
      if (body != null) 'Content-Type': 'application/json',
    },
    body: body == null ? null : utf8.encode(body),
    timeout: Patience.joining,
  );
  if (answer.status != 200) throw Refusal(answer.status, _word(answer));
  return answer;
}

String? _word(Answer answer) {
  try {
    return readFailureWord(utf8.decode(answer.body));
  } on FormatException {
    return null;
  }
}

/// A picture's bytes, and which of the three kinds it says it is.
class PictureBytes {
  const PictureBytes(this.type, this.bytes);
  final String type;
  final Uint8List bytes;
}

class PairedWays {
  PairedWays._(this.link, this._over, {required bool closes, this.parted, this.another}) : _closes = closes;

  final ServerLink link;
  final Exchange _over;
  final bool _closes;
  final void Function()? parted;
  final void Function()? another;

  static const List<String> _pictureTypes = ['image/jpeg', 'image/png', 'image/webp'];
  static final RegExp _language = RegExp(r'^[a-z]{2}$');
  static final RegExp _imdb = RegExp(r'^tt[0-9]{7,10}$');
  static final RegExp _shelf = RegExp(r'^[a-z][a-z0-9-]{1,63}$');

  Uri _url(String path, [Map<String, String>? query]) {
    final url = link.address.encrypted.url(path);
    return query == null ? url : url.replace(queryParameters: query);
  }

  Future<Answer> _ask(Uri url, {Map<String, String> headers = _json, int most = 4 << 20, Duration timeout = Patience.catalogue}) async {
    final Answer answer;
    try {
      answer = await _over.send('GET', url,
          headers: {...headers, 'Authorization': 'Bearer ${link.credential}'}, most: most, timeout: timeout);
    } on AnotherKey {
      another?.call();
      rethrow;
    }
    if (answer.status != 200) {
      final word = _word(answer);
      // The word and its status together: a page in between that asks
      // for a sign-in of its own says nothing of this device.
      if (answer.status == 401 && word == ServerWord.notPaired) parted?.call();
      if (word == ServerWord.noCatalogue) throw const NoCatalogue();
      throw Refusal(answer.status, word);
    }
    return answer;
  }

  /// Who this device is to its server: asked to learn whether its
  /// credential still stands.
  Future<KnownDevice> device() async => readDevice(_text(await _ask(_url('/v1/device'), timeout: Patience.device)));

  /// The server's own rows: its collection's, and those its plugins bring.
  Future<ServerRows> rows() async => readRows(_text(await _ask(_url('/v1/rows'), timeout: Patience.rows)));

  /// Which shelves of the catalogue a page has.
  Future<List<NamedShelf>> shelves(ShelfPage page) async =>
      readShelves(_text(await _ask(_url('/v1/shelves', {'page': page.word}))));

  /// A shelf's titles, by the server's own word for it. A word that is
  /// none is sent to nobody.
  Future<Shelf> shelf(String id, {required String language}) async {
    if (!_shelf.hasMatch(id) || !_language.hasMatch(language)) throw const NotTheContract('a shelf is asked by its id');
    return readShelf(_text(await _ask(_url('/v1/shelves/$id', {'language': language}))));
  }

  /// What the server says of one title.
  Future<TitleDetail> title(String id, TitleKind kind, {required String language}) async {
    if (!_imdb.hasMatch(id) || !_language.hasMatch(language)) throw const NotTheContract('a title is asked by its id');
    return readTitle(_text(await _ask(_url('/v1/titles/$id', {'kind': kind.word, 'language': language}))));
  }

  /// A picture of a title's: its bytes, asked for with the credential as
  /// everything is, where the server says it is a picture.
  Future<PictureBytes> picture(String id, Picture which, {required String language}) async {
    if (!_imdb.hasMatch(id) || !_language.hasMatch(language)) throw const NotTheContract('a picture is asked by its title');
    final answer = await _ask(
      _url('/v1/pictures/$id/${which.name}', {'language': language}),
      headers: {'Accept': _pictureTypes.join(', ')},
      most: 16 << 20,
    );
    if (!_pictureTypes.contains(answer.type)) throw Refusal(answer.status, null);
    return PictureBytes(answer.type, answer.body);
  }

  /// Ends the connections that were this link's alone.
  void close() {
    if (_closes) _over.close();
  }
}
