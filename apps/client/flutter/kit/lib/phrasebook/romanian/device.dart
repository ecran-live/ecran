import '../device.dart';

/// How Romanian names the device the app runs on, in its sentences.
class RomanianDevice {
  const RomanianDevice(this.kind);
  final Device kind;

  /// "acest televizor", inside a sentence.
  String get acest => switch (kind) { Device.tv => 'acest televizor' };

  /// "Acest televizor", at a sentence's beginning.
  String get acestFirst => switch (kind) { Device.tv => 'Acest televizor' };

  /// What goes back: the remote's "Înapoi".
  String get back => switch (kind) { Device.tv => 'Înapoi' };
}
