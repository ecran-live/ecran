// A pairing's code: eight digits of the device's making, shown in two
// groups. The device shows it and tells it to nobody.

import 'dart:math';

class PairingCode {
  const PairingCode._(this.digits);

  /// A new one, and never one of those a person would try first: a digit
  /// eight times, or the digits in their order either way.
  factory PairingCode.make([Random? random]) {
    final dice = random ?? Random.secure();
    while (true) {
      final digits = List.generate(8, (_) => dice.nextInt(10)).join();
      if (!isTooPlain(digits)) return PairingCode._(digits);
    }
  }

  static bool isTooPlain(String digits) =>
      digits.split('').toSet().length == 1 || digits == '12345678' || digits == '87654321';

  /// The eight digits alone, as the proof is made from them.
  final String digits;

  /// `1234 5678`.
  String get shown => '${digits.substring(0, 4)} ${digits.substring(4)}';

  @override
  String toString() => 'a code';
}
