// What the television is called on its server's list of devices: the
// maker's own name for the model, never the name its owner gave it.

import 'package:flutter/services.dart';

import 'channels.dart';

abstract final class AndroidDevice {
  static const MethodChannel _device = MethodChannel(Channels.device);

  static Future<String> name() async {
    try {
      return deviceName(await _device.invokeMethod<String>('name'));
    } on PlatformException {
      return deviceName(null);
    } on MissingPluginException {
      return deviceName(null);
    }
  }
}

/// A name as a server takes one: one line, 64 characters at the most;
/// "Android TV" where the maker said nothing.
String deviceName(String? said) {
  final line = (said ?? '').replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ').trim();
  if (line.isEmpty) return 'Android TV';
  final characters = line.runes.toList();
  return characters.length <= 64 ? line : String.fromCharCodes(characters.take(64)).trim();
}
