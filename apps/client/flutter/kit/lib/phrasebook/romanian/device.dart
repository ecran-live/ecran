import '../device.dart';

/// How Romanian names the device the app runs on, in its sentences.
class RomanianDevice {
  const RomanianDevice(this.kind);
  final Device kind;

  /// "acest televizor", inside a sentence.
  String get acest => switch (kind) { Device.tv => 'acest televizor' };

  /// "Acest televizor", at a sentence's beginning.
  String get acestFirst => switch (kind) { Device.tv => 'Acest televizor' };

  /// "televizor", as somebody beside it says it after a word that takes
  /// it bare, and "Televizorul" at a sentence's beginning.
  String get unul => switch (kind) { Device.tv => 'televizor' };
  String get celFirst => switch (kind) { Device.tv => 'Televizorul' };

  /// What goes back: the remote's "Înapoi".
  String get back => switch (kind) { Device.tv => 'Înapoi' };
}
