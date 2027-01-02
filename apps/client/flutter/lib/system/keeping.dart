// Where the server the television is paired with is kept between
// launches. The Kotlin side seals what it is handed with a key that
// never leaves Android's keystore, and writes it where no backup reads;
// this side says what is sealed, and reads it back strictly.

import 'dart:convert';

import 'package:ecran_kit/domain/address.dart';
import 'package:ecran_kit/domain/ports.dart';
import 'package:ecran_kit/domain/server.dart';
import 'package:flutter/services.dart';

import 'channels.dart';

class AndroidLinkStore implements ServerLinkStore {
  const AndroidLinkStore();

  static const MethodChannel _kept = MethodChannel(Channels.keeping);

  /// Nothing where nothing was kept, or where what was kept cannot be
  /// opened or read: the television then joins a server anew.
  @override
  Future<ServerLink?> load() async {
    try {
      return readLink(await _kept.invokeMethod<Uint8List>('load'));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> save(ServerLink? link) async {
    try {
      return await _kept.invokeMethod<bool>('save', link == null ? null : writeLink(link)) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// What is sealed: the address the television was paired at, the
/// server's name and key, and the television's credential.
Uint8List writeLink(ServerLink link) => utf8.encode(jsonEncode({
      'address': link.address.text,
      if (link.name != null) 'name': link.name,
      'key': base64.encode(link.key),
      'credential': link.credential,
      'parted': link.isParted,
    }));

/// The same, read back. Anything that is off gives nothing, and never a
/// link that is half of one.
ServerLink? readLink(Uint8List? sealed) {
  if (sealed == null || sealed.isEmpty || sealed.length > 16 << 10) return null;
  try {
    final said = jsonDecode(utf8.decode(sealed));
    if (said is! Map<String, dynamic>) return null;
    final address = said['address'], name = said['name'], key = said['key'], credential = said['credential'], parted = said['parted'];
    if (address is! String || key is! String || credential is! String || parted is! bool || (name != null && name is! String)) return null;
    final bytes = base64.decode(key);
    // A server that took the television back left no credential, and
    // only such a one has none.
    if (bytes.isEmpty || credential.isEmpty != parted) return null;
    final at = ServerAddress.typed(address);
    if (at.text != address) return null;
    return ServerLink(address: at, key: bytes, credential: credential, name: name as String?, isParted: parted);
  } on FormatException {
    return null;
  } on AddressFault {
    return null;
  }
}
