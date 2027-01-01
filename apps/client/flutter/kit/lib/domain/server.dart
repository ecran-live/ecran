// What the app holds of a server, and what a server says of itself and of
// a device before and after a pairing.

import 'dart:typed_data';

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
}
