// ChaCha20-Poly1305 (RFC 8439) as a pairing seals with it: a counter of
// twelve zero bytes and no added data, since a key seals one message and
// no other. And HKDF with SHA-512 (RFC 5869), which makes that key.
//
// The tag is worked out over fixed-size numbers, five limbs of 26 bits,
// by steps that are the same whatever the key and the message are; two
// tags are compared to their end.

import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const int _mask = 0xffffffff;

int _rotl(int v, int n) => ((v << n) & _mask) | (v >> (32 - n));

void _quarter(Uint32List s, int a, int b, int c, int d) {
  s[a] = (s[a] + s[b]) & _mask;
  s[d] = _rotl(s[d] ^ s[a], 16);
  s[c] = (s[c] + s[d]) & _mask;
  s[b] = _rotl(s[b] ^ s[c], 12);
  s[a] = (s[a] + s[b]) & _mask;
  s[d] = _rotl(s[d] ^ s[a], 8);
  s[c] = (s[c] + s[d]) & _mask;
  s[b] = _rotl(s[b] ^ s[c], 7);
}

Uint8List _block(Uint8List key, int counter, Uint8List nonce) {
  final start = Uint32List(16);
  start[0] = 0x61707865;
  start[1] = 0x3320646e;
  start[2] = 0x79622d32;
  start[3] = 0x6b206574;
  final k = ByteData.sublistView(key), n = ByteData.sublistView(nonce);
  for (var i = 0; i < 8; i++) {
    start[4 + i] = k.getUint32(4 * i, Endian.little);
  }
  start[12] = counter;
  for (var i = 0; i < 3; i++) {
    start[13 + i] = n.getUint32(4 * i, Endian.little);
  }
  final s = Uint32List.fromList(start);
  for (var round = 0; round < 10; round++) {
    _quarter(s, 0, 4, 8, 12);
    _quarter(s, 1, 5, 9, 13);
    _quarter(s, 2, 6, 10, 14);
    _quarter(s, 3, 7, 11, 15);
    _quarter(s, 0, 5, 10, 15);
    _quarter(s, 1, 6, 11, 12);
    _quarter(s, 2, 7, 8, 13);
    _quarter(s, 3, 4, 9, 14);
  }
  final out = ByteData(64);
  for (var i = 0; i < 16; i++) {
    out.setUint32(4 * i, (s[i] + start[i]) & _mask, Endian.little);
  }
  return out.buffer.asUint8List();
}

Uint8List _stream(Uint8List key, Uint8List nonce, List<int> data) {
  final out = Uint8List(data.length);
  for (var at = 0, counter = 1; at < data.length; at += 64, counter++) {
    final block = _block(key, counter, nonce);
    for (var i = 0; i < 64 && at + i < data.length; i++) {
      out[at + i] = data[at + i] ^ block[i];
    }
  }
  return out;
}

Uint8List _tag(Uint8List key, Uint8List nonce, Uint8List sealed) {
  // No added data; what is sealed, filled to sixteen; the two lengths.
  final filled = (16 - sealed.length % 16) % 16;
  final said = ByteData(sealed.length + filled + 16);
  said.buffer.asUint8List().setAll(0, sealed);
  said.setUint64(sealed.length + filled + 8, sealed.length, Endian.little);
  return poly1305(_block(key, 0, nonce), said.buffer.asUint8List());
}

/// Poly1305 of whole blocks of sixteen bytes, under the key that is the
/// first 32 bytes of `key`. What seals calls it with a key used once; it
/// is open to the tests, which try it where the sum passes 2^130 - 5.
Uint8List poly1305(Uint8List key, Uint8List blocks) {
  if (key.length < 32 || blocks.length % 16 != 0) throw ArgumentError('a key of 32 bytes, and whole blocks');
  final one = ByteData.sublistView(key);
  final said = ByteData.sublistView(blocks);
  int at(int offset) => one.getUint32(offset, Endian.little);
  const m = 0x3ffffff;
  // The key's first half, with the bits RFC 8439 clears.
  final r0 = at(0) & 0x3ffffff;
  final r1 = (at(3) >> 2) & 0x3ffff03;
  final r2 = (at(6) >> 4) & 0x3ffc0ff;
  final r3 = (at(9) >> 6) & 0x3f03fff;
  final r4 = (at(12) >> 8) & 0x00fffff;
  final s1 = r1 * 5, s2 = r2 * 5, s3 = r3 * 5, s4 = r4 * 5;

  var h0 = 0, h1 = 0, h2 = 0, h3 = 0, h4 = 0;
  for (var block = 0; block < said.lengthInBytes; block += 16) {
    h0 += said.getUint32(block, Endian.little) & m;
    h1 += (said.getUint32(block + 3, Endian.little) >> 2) & m;
    h2 += (said.getUint32(block + 6, Endian.little) >> 4) & m;
    h3 += (said.getUint32(block + 9, Endian.little) >> 6) & m;
    h4 += (said.getUint32(block + 12, Endian.little) >> 8) | (1 << 24);
    final d0 = h0 * r0 + h1 * s4 + h2 * s3 + h3 * s2 + h4 * s1;
    var d1 = h0 * r1 + h1 * r0 + h2 * s4 + h3 * s3 + h4 * s2;
    var d2 = h0 * r2 + h1 * r1 + h2 * r0 + h3 * s4 + h4 * s3;
    var d3 = h0 * r3 + h1 * r2 + h2 * r1 + h3 * r0 + h4 * s4;
    var d4 = h0 * r4 + h1 * r3 + h2 * r2 + h3 * r1 + h4 * r0;
    var c = d0 >> 26;
    h0 = d0 & m;
    d1 += c;
    c = d1 >> 26;
    h1 = d1 & m;
    d2 += c;
    c = d2 >> 26;
    h2 = d2 & m;
    d3 += c;
    c = d3 >> 26;
    h3 = d3 & m;
    d4 += c;
    c = d4 >> 26;
    h4 = d4 & m;
    h0 += c * 5;
    c = h0 >> 26;
    h0 &= m;
    h1 += c;
  }

  // The one number below 2^130 - 5 that it is.
  var c = h1 >> 26;
  h1 &= m;
  h2 += c;
  c = h2 >> 26;
  h2 &= m;
  h3 += c;
  c = h3 >> 26;
  h3 &= m;
  h4 += c;
  c = h4 >> 26;
  h4 &= m;
  h0 += c * 5;
  c = h0 >> 26;
  h0 &= m;
  h1 += c;
  var g0 = h0 + 5;
  c = g0 >> 26;
  g0 &= m;
  var g1 = h1 + c;
  c = g1 >> 26;
  g1 &= m;
  var g2 = h2 + c;
  c = g2 >> 26;
  g2 &= m;
  var g3 = h3 + c;
  c = g3 >> 26;
  g3 &= m;
  final g4 = h4 + c - (1 << 26);
  // All ones where it was below already, and the number stays.
  final stays = g4 >> 63;
  h0 = (h0 & stays) | (g0 & ~stays);
  h1 = (h1 & stays) | (g1 & ~stays);
  h2 = (h2 & stays) | (g2 & ~stays);
  h3 = (h3 & stays) | (g3 & ~stays);
  h4 = (h4 & stays) | (g4 & ~stays & m);

  // Its lowest 128 bits, and the key's second half added.
  const w = 0xffffffff;
  final f0 = ((h0 | (h1 << 26)) & w) + at(16);
  final f1 = (((h1 >> 6) | (h2 << 20)) & w) + at(20) + (f0 >> 32);
  final f2 = (((h2 >> 12) | (h3 << 14)) & w) + at(24) + (f1 >> 32);
  final f3 = (((h3 >> 18) | (h4 << 8)) & w) + at(28) + (f2 >> 32);
  final out = ByteData(16)
    ..setUint32(0, f0 & w, Endian.little)
    ..setUint32(4, f1 & w, Endian.little)
    ..setUint32(8, f2 & w, Endian.little)
    ..setUint32(12, f3 & w, Endian.little);
  return out.buffer.asUint8List();
}

final Uint8List _nothing = Uint8List(12);

/// What is sealed, and its tag after it.
Uint8List seal(Uint8List key, List<int> plain) {
  final sealed = _stream(key, _nothing, plain);
  return Uint8List.fromList([...sealed, ..._tag(key, _nothing, sealed)]);
}

/// Null where it was not sealed under this key.
Uint8List? open(Uint8List key, List<int> sealed) {
  if (sealed.length < 16) return null;
  final body = Uint8List.fromList(sealed.sublist(0, sealed.length - 16));
  if (!same(_tag(key, _nothing, body), sealed.sublist(sealed.length - 16))) return null;
  return _stream(key, _nothing, body);
}

/// Whether two strings of bytes are the same, looked at to their end
/// wherever they differ.
bool same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var differ = 0;
  for (var i = 0; i < a.length; i++) {
    differ |= a[i] ^ b[i];
  }
  return differ == 0;
}

/// HKDF with SHA-512.
Uint8List hkdf(List<int> secret, List<int> salt, List<int> info, int bytes) {
  final prk = Hmac(sha512, salt).convert(secret).bytes;
  final out = BytesBuilder();
  var last = <int>[];
  for (var i = 1; out.length < bytes; i++) {
    last = Hmac(sha512, prk).convert([...last, ...info, i]).bytes;
    out.add(last);
  }
  return Uint8List.sublistView(out.toBytes(), 0, bytes);
}
