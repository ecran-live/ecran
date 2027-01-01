// The server's side of a pairing, in the tests' own code: an exchange
// that answers what a server would, with the arithmetic of the kit's own
// pairing turned round. It is told what its owner types, and keeps what
// it was asked.

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ecran_kit/pairing/curve.dart';
import 'package:ecran_kit/pairing/pairing.dart';
import 'package:ecran_kit/pairing/seal.dart' as sealing;
import 'package:ecran_kit/pairing/strings.dart';
import 'package:ecran_kit/server/bytes.dart';
import 'package:ecran_kit/server/exchange.dart';

class _Answered {
  _Answered(this.code, this.message, this.proof, this.deviceProof, this.isk);
  final String code;
  final Uint8List message;
  final Uint8List proof;
  final Uint8List deviceProof;
  final Uint8List isk;
}

class ServersSide implements Exchange {
  ServersSide({this.server = '{ "product": "ecran", "contract": ["v1"] }', this.stands = 'owned'});

  /// What `GET /v1/server` answers, and with which status.
  String server;
  int serverStatus = 200;

  /// What `GET /v1/first-start` says.
  String stands;

  /// The eight digits the owner typed, while they stand at the server.
  String? typed;

  /// Nothing answers.
  bool down = false;

  /// What the second step is answered with, in place of the handover.
  (int, String)? proofAnswer;

  /// Told before each request is answered, with how many came before it.
  void Function(int before, String path)? onAsk;

  final Uint8List key = Uint8List.fromList(List.generate(91, (i) => 255 - i));
  static const credential = 'AAAAAAAAAAAAAAAAAAAAAA.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';

  /// Every request, as a path; and each first step's session, in hex.
  final List<String> asked = [];
  final List<String> sessions = [];

  /// What the device said of itself in the step that paired it.
  String? introduction;
  final Map<String, _Answered> _answered = {};
  int _scalars = 0;

  static String _hex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  Answer _json(Object body, [int status = 200]) => Answer(status, 'application/json', utf8.encode(jsonEncode(body)));
  Answer _failure(String word, int status) => _json({
        'error': {'word': word, 'message': 'A test\'s.'}
      }, status);

  @override
  Future<Answer> send(String method, Uri url,
      {Map<String, String> headers = const {}, List<int>? body, Duration timeout = const Duration(seconds: 10), int most = 4 << 20}) async {
    onAsk?.call(asked.length, url.path);
    asked.add(url.path);
    if (down) throw const Unreachable();
    switch (url.path) {
      case '/v1/server':
        return Answer(serverStatus, 'application/json', utf8.encode(server));
      case '/v1/first-start':
        return _json({'state': stands});
      case '/v1/pairing':
        return _first(jsonDecode(utf8.decode(body!)) as Map<String, dynamic>);
      case '/v1/pairing/proof':
        return _second(jsonDecode(utf8.decode(body!)) as Map<String, dynamic>);
    }
    return _failure('not-found', 404);
  }

  Answer _first(Map<String, dynamic> ask) {
    final sid = unwire(ask['session'] as String)!;
    final ya = unwire(ask['message'] as String)!;
    sessions.add(_hex(sid));
    final code = typed;
    if (code == null) return _json({'state': 'waiting'});
    // The same ask is told the same again, while what was typed stands.
    final before = _answered[_hex(sid)];
    final said = before != null && before.code == code ? before : _answer(code, sid, ya);
    _answered[_hex(sid)] = said;
    return _json({'state': 'answered', 'message': wire(said.message), 'proof': wire(said.proof)});
  }

  _Answered _answer(String code, Uint8List sid, Uint8List ya) {
    final scalar = Uint8List.fromList(List.generate(32, (i) => (i * 7 + 11 + _scalars++) & 0xff));
    final yb = x25519(scalar, generator(utf8.encode(code), channel, sid))!;
    final k = x25519(scalar, ya)!;
    final isk = intermediateKey(sid, k, ya, const [], yb, const []);
    final proofKey = sha512.convert([...utf8.encode('CPaceMac'), ...sid, ...isk]).bytes;
    Uint8List proof(List<int> of) => Uint8List.fromList(Hmac(sha512, proofKey).convert(lvCat([of, const []])).bytes);
    return _Answered(code, yb, proof(yb), proof(ya), isk);
  }

  Answer _second(Map<String, dynamic> shown) {
    final refusal = proofAnswer;
    if (refusal != null) return Answer(refusal.$1, 'application/json', utf8.encode(refusal.$2));
    final sid = unwire(shown['session'] as String)!;
    final said = _answered[_hex(sid)];
    if (said == null || !sealing.same(said.deviceProof, unwire(shown['proof'] as String)!)) return _failure('refused', 403);
    Uint8List sealKey(String label) => sealing.hkdf(said.isk, sid, utf8.encode(label), 32);
    final opened = sealing.open(sealKey('ecran pairing 1: the device, sealed'), unwire(shown['sealed'] as String)!);
    if (opened == null) return _failure('refused', 403);
    introduction = utf8.decode(opened);
    final handover = jsonEncode({
      'server': {'key': wire(key)},
      'credential': credential,
    });
    return _json({'sealed': wire(sealing.seal(sealKey('ecran pairing 1: the server, sealed'), utf8.encode(handover)))});
  }

  @override
  void close() {}
}
