// Bytes as the contract writes them: base64 in the alphabet that is safe
// in an address, without padding.

import 'dart:convert';
import 'dart:typed_data';

final RegExp _alphabet = RegExp(r'^[A-Za-z0-9_-]*$');

String wire(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Null for what is not written so.
Uint8List? unwire(String text) {
  if (!_alphabet.hasMatch(text) || text.length % 4 == 1) return null;
  try {
    return base64Url.decode(base64Url.normalize(text));
  } on FormatException {
    return null;
  }
}
