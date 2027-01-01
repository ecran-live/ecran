// The draft's ways of putting strings together (draft-irtf-cfrg-cpace,
// its section 6.3 and appendix A): each part goes with its length before
// it, so that no two lists of parts are written the same.

import 'dart:math';
import 'dart:typed_data';

/// A string with its length before it, seven bits a byte, the least first.
Uint8List prependLen(List<int> data) {
  final out = BytesBuilder();
  var n = data.length;
  do {
    out.addByte(n < 128 ? n : (n & 0x7f) | 0x80);
    n >>= 7;
  } while (n != 0);
  out.add(data);
  return out.toBytes();
}

/// The parts one after another, each with its length.
Uint8List lvCat(List<List<int>> parts) {
  final out = BytesBuilder();
  for (final part in parts) {
    out.add(prependLen(part));
  }
  return out.toBytes();
}

/// What the generator is hashed from. The zeros fill the hash's first
/// block, so that the code's length does not show in how much is hashed.
Uint8List generatorString(List<int> dsi, List<int> prs, List<int> ci, List<int> sid, int blockBytes) {
  final zeros = max(0, blockBytes - 1 - prependLen(prs).length - prependLen(dsi).length);
  return lvCat([dsi, prs, Uint8List(zeros), ci, sid]);
}

/// The two messages as both sides saw them, the one that asks first.
Uint8List transcript(List<int> ya, List<int> ada, List<int> yb, List<int> adb) =>
    Uint8List.fromList([...lvCat([ya, ada]), ...lvCat([yb, adb])]);
