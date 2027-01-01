// Curve25519 as a pairing needs it: X25519 (RFC 7748) and the draft's map
// onto the curve (draft-irtf-cfrg-cpace, appendix A.5: RFC 9380's
// Elligator 2 with the non-square 2, giving the u-coordinate alone).
//
// Both are written over the field's fixed-size numbers (`field.dart`) and
// take the same steps whatever they are given: the ladder chooses by a
// swap that is always made, and the map by one too. Held to the
// contract's vectors, the same files the server's arithmetic is held to.

import 'dart:typed_data';

import 'field.dart';

/// The map onto the curve: 32 bytes in, a point's u-coordinate out.
/// Whatever it is given, it gives a point of the curve.
Uint8List elligator2(List<int> r32) {
  if (r32.length != 32) throw ArgumentError('the map takes 32 bytes');
  final r = unpack(r32);
  // v = -A / (1 + 2 r^2). The divisor is never zero: -1/2 is no square.
  final rr = square(r);
  final v = sub(fe(), mul(curveA, invert(add(fe(1), add(rr, rr)))));
  // gx = v^3 + A v^2 + v, the curve's right-hand side at v. It is never
  // zero: v is not, and v^2 + A v + 1 has no root.
  final gx = add(mul(mul(add(v, curveA), v), v), v);
  // u = v where gx is a square, and -v - A where it is not.
  final other = sub(fe(), add(v, curveA));
  swap(v, other, 1 - isOne(legendre(gx)));
  return pack(v);
}

/// A scalar times a point, as X25519 does it: the scalar is made a
/// multiple of the curve's cofactor. Null where the result is the neutral
/// element: the point was of low order, and would give the same result
/// whatever the scalar.
Uint8List? x25519(List<int> scalar, List<int> point) {
  if (scalar.length != 32 || point.length != 32) return null;
  final k = Uint8List.fromList(scalar);
  k[0] &= 248;
  k[31] &= 127;
  k[31] |= 64;
  final x = unpack(point);
  var a = fe(1), b = copyOf(x), c = fe(), d = fe(1);
  for (var i = 254; i >= 0; i--) {
    final bit = (k[i >> 3] >> (i & 7)) & 1;
    swap(a, b, bit);
    swap(c, d, bit);
    var e = add(a, c);
    a = sub(a, c);
    c = add(b, d);
    b = sub(b, d);
    d = square(e);
    final f = square(a);
    a = mul(c, a);
    c = mul(b, e);
    e = add(a, c);
    a = sub(a, c);
    b = square(a);
    c = sub(d, f);
    a = mul(c, a24);
    a = add(a, d);
    c = mul(c, a);
    a = mul(d, f);
    d = mul(b, x);
    b = square(e);
    swap(a, b, bit);
    swap(c, d, bit);
  }
  final out = pack(mul(a, invert(c)));
  var any = 0;
  for (var i = 0; i < 32; i++) {
    any |= out[i];
  }
  // Whether it is the neutral element is no secret: the pairing ends on it.
  return any == 0 ? null : out;
}
