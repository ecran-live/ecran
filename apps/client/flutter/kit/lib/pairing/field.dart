// The numbers a pairing's curve is made of: those below 2^255 - 19, each
// written as sixteen limbs of sixteen bits in sixteen 64-bit integers.
//
// **Nothing here branches on a number's value, and no number changes its
// size**: a loop runs its fixed count, a choice between two numbers is
// made by a mask, and the only `if`s are on a loop's own counter. What
// the map onto the curve is given is made from the code on the screen, so
// it has to take the same steps whatever it is given
// (draft-irtf-cfrg-cpace, its section on the map's timing). The server's
// arithmetic and the Swift kit's are written so too.
//
// **Dart promises nothing about time.** The steps are the same; whether
// the machine takes the same time for them is the compiler's, which is
// told of no secret. What stands behind it is one guess at a code that
// lives a minute (docs/spec/pairing.md).
//
// A limb needs integers that are 64 bits wide and wrap: Dart's own on
// every system but a browser, where this file gives wrong numbers. The
// app is built for none, and the vectors' test fails there.

import 'dart:typed_data';

/// A number of the field. Its limbs may stand a little over or under
/// sixteen bits between two steps; [pack] writes the one number it is.
typedef Fe = Int64List;

Fe fe([int small = 0]) => Int64List(16)..[0] = small;

Fe copyOf(Fe a) => Int64List.fromList(a);

/// 486662, the curve's A.
final Fe curveA = Int64List(16)
  ..[0] = 0x6d06
  ..[1] = 0x7;

/// 121665, which is (A - 2) / 4.
final Fe a24 = Int64List(16)
  ..[0] = 0xdb41
  ..[1] = 0x1;

void _carry(Fe o) {
  for (var i = 0; i < 16; i++) {
    o[i] += 1 << 16;
    final c = o[i] >> 16;
    if (i < 15) {
      o[i + 1] += c - 1;
    } else {
      // 2^256 is 38 in this field.
      o[0] += 38 * (c - 1);
    }
    o[i] -= c << 16;
  }
}

/// Swaps `p` and `q` where `bit` is one, and leaves them where it is
/// zero, by the same steps.
void swap(Fe p, Fe q, int bit) {
  final mask = ~(bit - 1);
  for (var i = 0; i < 16; i++) {
    final t = mask & (p[i] ^ q[i]);
    p[i] ^= t;
    q[i] ^= t;
  }
}

/// The number as its 32 bytes, the least first: the one number below
/// 2^255 - 19 that it is.
Uint8List pack(Fe n) {
  final t = copyOf(n);
  final m = Int64List(16);
  _carry(t);
  _carry(t);
  _carry(t);
  for (var j = 0; j < 2; j++) {
    m[0] = t[0] - 0xffed;
    for (var i = 1; i < 15; i++) {
      m[i] = t[i] - 0xffff - ((m[i - 1] >> 16) & 1);
      m[i - 1] &= 0xffff;
    }
    m[15] = t[15] - 0x7fff - ((m[14] >> 16) & 1);
    final borrowed = (m[15] >> 16) & 1;
    m[14] &= 0xffff;
    swap(t, m, 1 - borrowed);
  }
  final out = Uint8List(32);
  for (var i = 0; i < 16; i++) {
    out[2 * i] = t[i] & 0xff;
    out[2 * i + 1] = (t[i] >> 8) & 0xff;
  }
  return out;
}

/// 32 bytes as a number, the topmost bit passed over, as RFC 7748 reads a
/// u-coordinate. The caller sees to the length.
Fe unpack(List<int> bytes) {
  final o = Int64List(16);
  for (var i = 0; i < 16; i++) {
    o[i] = (bytes[2 * i] & 0xff) + ((bytes[2 * i + 1] & 0xff) << 8);
  }
  o[15] &= 0x7fff;
  return o;
}

Fe add(Fe a, Fe b) {
  final o = Int64List(16);
  for (var i = 0; i < 16; i++) {
    o[i] = a[i] + b[i];
  }
  return o;
}

Fe sub(Fe a, Fe b) {
  final o = Int64List(16);
  for (var i = 0; i < 16; i++) {
    o[i] = a[i] - b[i];
  }
  return o;
}

Fe mul(Fe a, Fe b) {
  final t = Int64List(31);
  for (var i = 0; i < 16; i++) {
    for (var j = 0; j < 16; j++) {
      t[i + j] += a[i] * b[j];
    }
  }
  for (var i = 0; i < 15; i++) {
    t[i] += 38 * t[i + 16];
  }
  final o = Int64List(16);
  for (var i = 0; i < 16; i++) {
    o[i] = t[i];
  }
  _carry(o);
  _carry(o);
  return o;
}

Fe square(Fe a) => mul(a, a);

/// One over `a`: `a` to the power 2^255 - 21, by a chain that is the same
/// for every `a`. Zero for zero.
Fe invert(Fe a) {
  var c = copyOf(a);
  for (var bit = 253; bit >= 0; bit--) {
    c = square(c);
    if (bit != 2 && bit != 4) c = mul(c, a);
  }
  return c;
}

/// `a` to the power (p - 1) / 2, which is 2^254 - 10: one where `a` is a
/// square that is not zero, and p - 1 where it is none. The same chain
/// for every `a`.
Fe legendre(Fe a) {
  var c = copyOf(a);
  // The power's bits, from the 252nd down: all ones down to the fourth,
  // then 0110.
  for (var bit = 252; bit >= 0; bit--) {
    c = square(c);
    if (bit >= 4 || bit == 2 || bit == 1) c = mul(c, a);
  }
  return c;
}

/// One where the number is one, zero where it is any other, by the same
/// steps.
int isOne(Fe a) {
  final bytes = pack(a);
  var differ = bytes[0] ^ 1;
  for (var i = 1; i < 32; i++) {
    differ |= bytes[i];
  }
  return ((differ - 1) >> 8) & 1;
}
