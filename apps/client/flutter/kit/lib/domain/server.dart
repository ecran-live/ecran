// What the app holds of a server, and what a server says of itself and of
// a device before and after a pairing.

import 'dart:typed_data';

import 'address.dart';

/// Where a server stands with its owner, as it says at home.
enum FirstStart {
  /// No owner, and the word it said as it started is taken.
  open,

  /// No owner, and no word is taken until it is started again.
  closed,

  /// It has its owner: a device is paired by a code.
  owned,
}

/// The server's answer to a device that asks to be paired.
sealed class PairingAnswer {
  const PairingAnswer();
}

/// Nobody typed a code that answers this device yet.
final class PairingWaits extends PairingAnswer {
  const PairingWaits();
}

/// The server's message and its proof.
final class PairingAnswered extends PairingAnswer {
  const PairingAnswered(this.message, this.proof);
  final Uint8List message;
  final Uint8List proof;

  /// The same answer again: what a server tells the same ask while what
  /// its owner typed stands.
  bool isTheSameAs(PairingAnswer other) =>
      other is PairingAnswered && sameBytes(other.message, message) && sameBytes(other.proof, proof);
}

/// Whether two runs of bytes are the same. For what is no secret: a
/// server's public key, an answer that anybody on the network saw.
bool sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// What a pairing hands a device. Kept where the system keeps a secret,
/// shown nowhere.
class Handover {
  const Handover({required this.key, required this.credential});

  /// The server's public key, as a certificate carries one.
  final Uint8List key;

  /// `<id>.<secret>`: in one header, never in an address or a line.
  final String credential;

  @override
  String toString() => 'a handover';
}

/// What the app holds of a server it is paired with: where it was paired,
/// the key the pairing handed over, and the device's credential. It
/// prints as the host alone: no line and no failure holds more.
class ServerLink {
  const ServerLink({required this.address, required this.key, required this.credential, this.name, this.isParted = false});

  /// The address the device was paired at.
  final ServerAddress address;

  /// What the server calls itself, where it was found by its name. It
  /// proves nothing.
  final String? name;
  final Uint8List key;

  /// Empty once the server took the device back.
  final String credential;

  /// The server no longer takes this device: what opened it is gone, and
  /// what is left is enough to say which server it was and to pair with
  /// it again. Nothing is asked of a server on such a link.
  final bool isParted;

  /// What the pages call it: its name, or its address.
  String get called => name ?? address.shown;

  /// The same server, without what opened it.
  ServerLink get parted => ServerLink(address: address, key: key, credential: '', name: name, isParted: true);

  @override
  bool operator ==(Object other) =>
      other is ServerLink &&
      other.address == address &&
      other.name == name &&
      other.credential == credential &&
      other.isParted == isParted &&
      sameBytes(other.key, key);

  @override
  int get hashCode => Object.hash(address, name, credential, isParted);

  @override
  String toString() => 'server ${address.shown}';
}

/// A paired device, as its server knows it.
class KnownDevice {
  const KnownDevice({required this.name, required this.since, this.platform, this.isAGuests = false});
  final String name;
  final String? platform;
  final DateTime since;
  final bool isAGuests;
}

/// The words a server answers with in place of what was asked for. One
/// the app does not know is a failure like any other.
abstract final class ServerWord {
  static const notPaired = 'not-paired';
  static const notEncrypted = 'not-encrypted';
  static const guestOver = 'guest-over';
  static const busy = 'busy';
  static const noCatalogue = 'no-catalogue';
  static const unavailable = 'unavailable';
  static const refused = 'refused';
  static const notFound = 'not-found';
}
