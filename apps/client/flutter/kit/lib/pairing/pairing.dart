// The device's side of a pairing (ecran's docs/spec/pairing.md): CPace on
// X25519 with SHA-512, the device asking and the server answering, a
// proof from each side, and what each then says sealed in the session
// they share. Held to the contract's vectors (test/pairing), the same
// files the server's side is held to. It knows no address and keeps
// nothing.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'curve.dart';
import 'seal.dart' as sealing;
import 'strings.dart';

/// The suite's name, in everything that is hashed.
final List<int> dsi = utf8.encode('CPace255');

/// What a pairing of Ecran's is, said the same by both sides.
final List<int> channel = utf8.encode('ecran pairing 1: a device asks, a server answers');

const int _sha512Block = 128;

/// What ends a pairing on the device's side. None says more than which.
enum PairingFault implements Exception {
  /// What came is no message of a pairing's: its length, or a point that
  /// gives the same result whatever the code.
  notAMessage,

  /// The server's proof is not the one due: it was given another code.
  notTheProofDue,

  /// What was handed over was not sealed in this session.
  notSealedHere,
}

/// The point both sides start from: the code, the channel and the session
/// hashed, and the hash mapped onto the curve.
Uint8List generator(List<int> prs, List<int> ci, List<int> sid) =>
    elligator2(sha512.convert(generatorString(dsi, prs, ci, sid, _sha512Block)).bytes.sublist(0, 32));

/// The draft's ISK: the shared point hashed with the session and with both
/// messages as they were seen.
Uint8List intermediateKey(List<int> sid, List<int> k, List<int> ya, List<int> ada, List<int> yb, List<int> adb) =>
    Uint8List.fromList(sha512.convert([
      ...lvCat([
        [...dsi, ...utf8.encode('_ISK')],
        sid,
        k,
      ]),
      ...transcript(ya, ada, yb, adb),
    ]).bytes);

Uint8List _random(int count) {
  final random = Random.secure();
  return Uint8List.fromList(List.generate(count, (_) => random.nextInt(256)));
}

/// The device's side, from a code to the server's answer.
class PairingAsk {
  /// `code` is the eight digits alone. The session and the scalar are
  /// given only by the vectors' test.
  PairingAsk(String code, {Uint8List? session, Uint8List? scalar})
      : session = session ?? _random(16),
        _scalar = scalar ?? _random(32) {
    final share = x25519(_scalar, generator(utf8.encode(code), channel, this.session));
    if (share == null) throw PairingFault.notAMessage;
    message = share;
  }

  /// The session's id: random, sent in the clear with the message.
  final Uint8List session;
  final Uint8List _scalar;

  /// What the device sends. It tells the code to nobody.
  late final Uint8List message;

  /// The server's message and its proof, as they came: the session the two
  /// share, if the server was given this code. There is no session without
  /// the proof.
  PairingSession hear(List<int> answer, List<int> proof) {
    final k = x25519(_scalar, answer);
    if (k == null) throw PairingFault.notAMessage;
    final session = PairingSession._(this.session, k, message, answer);
    if (!session.isServerProof(proof)) throw PairingFault.notTheProofDue;
    return session;
  }
}

/// What the device and the server share once each has the other's message.
class PairingSession {
  PairingSession._(this._sid, List<int> k, List<int> asked, List<int> answered)
      : key = intermediateKey(_sid, k, asked, const [], answered, const []),
        _asked = lvCat([asked, const []]),
        _answered = lvCat([answered, const []]);

  final Uint8List _sid;

  /// The draft's ISK. Nothing is sealed or proved with it itself.
  final Uint8List key;
  final Uint8List _asked;
  final Uint8List _answered;

  List<int> get _proofKey => sha512.convert([...utf8.encode('CPaceMac'), ..._sid, ...key]).bytes;

  /// What the device sends to show it holds the key.
  Uint8List get deviceProof => Uint8List.fromList(Hmac(sha512, _proofKey).convert(_asked).bytes);

  bool isServerProof(List<int> proof) => sealing.same(Hmac(sha512, _proofKey).convert(_answered).bytes, proof);

  Uint8List sealingKey(String label) => sealing.hkdf(key, _sid, utf8.encode(label), 32);

  /// Seals what the device says of itself. Once a session.
  Uint8List seal(List<int> plain) => sealing.seal(sealingKey('ecran pairing 1: the device, sealed'), plain);

  /// Opens what the server handed over.
  Uint8List open(List<int> sealed) {
    final plain = sealing.open(sealingKey('ecran pairing 1: the server, sealed'), sealed);
    if (plain == null) throw PairingFault.notSealedHere;
    return plain;
  }
}
