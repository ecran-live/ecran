// Why a server could not be asked, or what it answered in place of an
// answer: as a value, so that a page says it in its viewer's language.
// It holds no address's path, no credential and no byte of an answer.

/// The kinds of failure the app has words for.
enum FailureKind {
  /// The server did not answer within `number` seconds.
  timedOut,

  /// Nothing answers there.
  unreachable,

  /// No secure connection could be made to `host`, a name with a
  /// certificate: the certificate is not in order.
  notSecure,

  /// The server answered the status `number`, with no word the app knows.
  status,

  /// What came is not what the contract says it is.
  unreadable,

  /// The server no longer takes this device.
  notPaired,

  /// A guest's last day at the server is over.
  guestOver,

  /// A guest asked too much in a row.
  askedTooMuch,

  /// Whoever answers at the address does not show the pairing's key:
  /// nothing was sent to it.
  anotherServer,

  /// The server knows no such title.
  unknownTitle,
}

class Failure implements Exception {
  const Failure(this.kind, {this.number, this.host});
  final FailureKind kind;

  /// The seconds of `timedOut`, the status of `status`.
  final int? number;

  /// The name of `notSecure`.
  final String? host;

  @override
  bool operator ==(Object other) => other is Failure && other.kind == kind && other.number == number && other.host == host;

  @override
  int get hashCode => Object.hash(kind, number, host);

  /// For the log, which is English whatever the app speaks.
  @override
  String toString() => switch (kind) {
        FailureKind.timedOut => 'no answer within $number s',
        FailureKind.unreachable => 'the server could not be reached',
        FailureKind.notSecure => 'no secure connection to $host',
        FailureKind.status => 'HTTP $number',
        FailureKind.unreadable => 'an answer that cannot be read',
        FailureKind.notPaired => 'the server no longer takes this device',
        FailureKind.guestOver => 'the guest\'s time is over',
        FailureKind.askedTooMuch => 'too much was asked in a row',
        FailureKind.anotherServer => 'another server answers there',
        FailureKind.unknownTitle => 'the server does not know the title',
      };
}

/// The server keeps no catalogue: its owner gave it no key. A page says
/// one sentence, and nobody is asked in its place.
class NoCatalogue implements Exception {
  const NoCatalogue();
}
