import '../device.dart';

/// How English names the device the app runs on, in its sentences.
class EnglishDevice {
  const EnglishDevice(this.kind);
  final Device kind;

  /// "this TV", inside a sentence.
  String get thisOne => switch (kind) { Device.tv => 'this TV' };

  /// "This TV", at a sentence's beginning.
  String get thisFirst => switch (kind) { Device.tv => 'This TV' };

  /// What goes back: the remote's "Back".
  String get back => switch (kind) { Device.tv => 'Back' };
}
