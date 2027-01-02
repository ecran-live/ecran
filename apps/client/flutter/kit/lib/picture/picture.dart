// The picture a phone's camera reads: a QR code (ISO/IEC 18004), worked
// out here. It is for a short address alone, so it has one way of each
// thing the standard has several of: the text as bytes, the level of
// correction M, and the six smallest sizes, which need none of the
// larger ones' own marks.
//
// Nothing secret is in a picture, and a wrong one is seen at once: a
// phone then opens nothing. Its tests hold it to pictures that another
// encoder made.

import 'dart:typed_data';

/// A square of dark and light modules.
class PhonePicture {
  PhonePicture._(this.side, this._dark, this.mask);

  /// The picture of a text, or null where it is none this makes one of:
  /// empty, longer than [longest], or with a character that is no plain
  /// one of an address.
  ///
  /// `mask`: which of the standard's eight patterns is laid over it. It
  /// is chosen by the standard's own count of what a camera reads badly
  /// where none is named; a test names one.
  static PhonePicture? of(String text, {int? mask}) {
    final bytes = text.codeUnits;
    if (bytes.isEmpty || bytes.length > longest || bytes.any((b) => b < 0x21 || b > 0x7e)) return null;
    if (mask != null && (mask < 0 || mask > 7)) return null;
    final version = _room.indexWhere((room) => bytes.length <= room) + 1;
    final words = _interleaved(_codewords(bytes, version), version);

    final side = 17 + 4 * version;
    final dark = Uint8List(side * side);
    final fixed = Uint8List(side * side);
    _drawWhatIsFixed(dark, fixed, side, version);
    _lay(words, dark, fixed, side);

    var best = mask ?? 0;
    if (mask == null) {
      var least = -1;
      for (var one = 0; one < 8; one++) {
        _cover(dark, fixed, side, one);
        _drawFormat(dark, fixed, side, one);
        final count = _penalty(dark, side);
        if (least < 0 || count < least) {
          least = count;
          best = one;
        }
        // Covering twice uncovers.
        _cover(dark, fixed, side, one);
      }
    }
    _cover(dark, fixed, side, best);
    _drawFormat(dark, fixed, side, best);
    return PhonePicture._(side, dark, best);
  }

  /// How many characters a text has at the most.
  static const int longest = 106;

  /// How many light modules a picture needs around it to be read.
  static const int quiet = 4;

  /// How many modules a side has, the light ones around it not counted.
  final int side;

  /// Which pattern was laid over it.
  final int mask;

  final Uint8List _dark;

  bool isDark(int row, int column) => _dark[row * side + column] == 1;

  /// Its rows as text, a dark module a `#` and a light one a `.`.
  List<String> get rows => [
        for (var row = 0; row < side; row++)
          String.fromCharCodes([for (var column = 0; column < side; column++) isDark(row, column) ? 0x23 : 0x2e]),
      ];

  // How many bytes of a text a size holds, the sizes 1 to 6 at the level
  // M: its data codewords less the two that say what follows.
  static const List<int> _room = [14, 26, 42, 62, 84, 106];

  // The data codewords of each block of a size, and the correction's
  // codewords a block has.
  static const List<List<int>> _blocks = [
    [16],
    [28],
    [44],
    [32, 32],
    [43, 43],
    [27, 27, 27, 27],
  ];
  static const List<int> _correction = [10, 16, 26, 18, 24, 16];

  /// The text as the standard's data codewords: that bytes follow, how
  /// many, the bytes, an end, and the filling.
  static Uint8List _codewords(List<int> bytes, int version) {
    final room = _blocks[version - 1].fold(0, (sum, block) => sum + block) * 8;
    final bits = <int>[];
    void put(int value, int count) {
      for (var at = count - 1; at >= 0; at--) {
        bits.add((value >> at) & 1);
      }
    }

    put(4, 4);
    put(bytes.length, 8);
    for (final byte in bytes) {
      put(byte, 8);
    }
    put(0, room - bits.length < 4 ? room - bits.length : 4);
    while (bits.length % 8 != 0) {
      bits.add(0);
    }
    for (var filling = 0xec; bits.length < room; filling ^= 0xec ^ 0x11) {
      put(filling, 8);
    }
    final words = Uint8List(room ~/ 8);
    for (var at = 0; at < bits.length; at++) {
      words[at >> 3] |= bits[at] << (7 - (at & 7));
    }
    return words;
  }

  /// The blocks' data, a codeword of each in turn, and then their
  /// correction the same way.
  static Uint8List _interleaved(Uint8List data, int version) {
    final sizes = _blocks[version - 1];
    final degree = _correction[version - 1];
    final generator = _generator(degree);
    final blocks = <Uint8List>[];
    final corrections = <Uint8List>[];
    var from = 0;
    for (final size in sizes) {
      final block = Uint8List.sublistView(data, from, from + size);
      from += size;
      blocks.add(block);
      corrections.add(_rest(block, generator));
    }
    final out = BytesBuilder();
    final longestBlock = sizes.reduce((a, b) => a > b ? a : b);
    for (var at = 0; at < longestBlock; at++) {
      for (final block in blocks) {
        if (at < block.length) out.addByte(block[at]);
      }
    }
    for (var at = 0; at < degree; at++) {
      for (final correction in corrections) {
        out.addByte(correction[at]);
      }
    }
    return out.toBytes();
  }

  // Reed and Solomon's correction, over the field of 256 numbers that the
  // standard names (x^8 + x^4 + x^3 + x^2 + 1).

  static int _times(int a, int b) {
    var product = 0;
    for (var at = 7; at >= 0; at--) {
      product = (product << 1) ^ ((product >> 7) * 0x11d);
      product ^= ((b >> at) & 1) * a;
    }
    return product;
  }

  /// The polynomial a block is divided by: its coefficients from the
  /// highest down, the first one, which is 1, left out.
  static Uint8List _generator(int degree) {
    final generator = Uint8List(degree)..[degree - 1] = 1;
    var root = 1;
    for (var step = 0; step < degree; step++) {
      for (var at = 0; at < degree; at++) {
        generator[at] = _times(generator[at], root);
        if (at + 1 < degree) generator[at] ^= generator[at + 1];
      }
      root = _times(root, 2);
    }
    return generator;
  }

  /// What is left of a block divided by the generator: its correction.
  static Uint8List _rest(Uint8List block, Uint8List generator) {
    final degree = generator.length;
    final rest = Uint8List(degree);
    for (final byte in block) {
      final factor = byte ^ rest[0];
      rest.setRange(0, degree - 1, rest, 1);
      rest[degree - 1] = 0;
      for (var at = 0; at < degree; at++) {
        rest[at] ^= _times(generator[at], factor);
      }
    }
    return rest;
  }

  // The square. A module is at a row and a column, counted from the top
  // left.

  /// What every picture of a size has: the three corners' squares, the
  /// two dotted lines between them, the small square of a size from the
  /// second, and the places of the format's bits.
  static void _drawWhatIsFixed(Uint8List dark, Uint8List fixed, int side, int version) {
    void set(int row, int column, bool isDark) {
      dark[row * side + column] = isDark ? 1 : 0;
      fixed[row * side + column] = 1;
    }

    for (var at = 0; at < side; at++) {
      set(6, at, at.isEven);
      set(at, 6, at.isEven);
    }
    for (final (row, column) in [(3, 3), (3, side - 4), (side - 4, 3)]) {
      for (var down = -4; down <= 4; down++) {
        for (var across = -4; across <= 4; across++) {
          final r = row + down, c = column + across;
          if (r < 0 || r >= side || c < 0 || c >= side) continue;
          final far = down.abs() > across.abs() ? down.abs() : across.abs();
          set(r, c, far != 2 && far != 4);
        }
      }
    }
    if (version > 1) {
      for (var down = -2; down <= 2; down++) {
        for (var across = -2; across <= 2; across++) {
          final far = down.abs() > across.abs() ? down.abs() : across.abs();
          set(side - 7 + down, side - 7 + across, far != 1);
        }
      }
    }
    _drawFormat(dark, fixed, side, 0);
  }

  /// The format's fifteen bits, twice: the level and the mask, with the
  /// ten bits that mend them.
  static void _drawFormat(Uint8List dark, Uint8List fixed, int side, int mask) {
    // The level M is the two bits 00.
    final data = mask;
    var rest = data;
    for (var step = 0; step < 10; step++) {
      rest = (rest << 1) ^ ((rest >> 9) * 0x537);
    }
    final bits = ((data << 10) | rest) ^ 0x5412;
    void set(int row, int column, int at) {
      dark[row * side + column] = (bits >> at) & 1;
      fixed[row * side + column] = 1;
    }

    for (var at = 0; at <= 5; at++) {
      set(at, 8, at);
    }
    set(7, 8, 6);
    set(8, 8, 7);
    set(8, 7, 8);
    for (var at = 9; at < 15; at++) {
      set(8, 14 - at, at);
    }
    for (var at = 0; at < 8; at++) {
      set(8, side - 1 - at, at);
    }
    for (var at = 8; at < 15; at++) {
      set(side - 15 + at, 8, at);
    }
    // One module that is always dark.
    dark[(side - 8) * side + 8] = 1;
    fixed[(side - 8) * side + 8] = 1;
  }

  /// The codewords' bits, laid in columns of two from the bottom right,
  /// up and then down, past what is fixed.
  static void _lay(Uint8List words, Uint8List dark, Uint8List fixed, int side) {
    var at = 0;
    for (var right = side - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var step = 0; step < side; step++) {
        for (var back = 0; back < 2; back++) {
          final column = right - back;
          final goesUp = ((right + 1) & 2) == 0;
          final row = goesUp ? side - 1 - step : step;
          if (fixed[row * side + column] == 1 || at >= words.length * 8) continue;
          dark[row * side + column] = (words[at >> 3] >> (7 - (at & 7))) & 1;
          at++;
        }
      }
    }
  }

  /// Turns every module that is not fixed where a pattern says so.
  static void _cover(Uint8List dark, Uint8List fixed, int side, int mask) {
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        if (fixed[row * side + column] == 1) continue;
        final turns = switch (mask) {
          0 => (row + column) % 2 == 0,
          1 => row % 2 == 0,
          2 => column % 3 == 0,
          3 => (row + column) % 3 == 0,
          4 => (row ~/ 2 + column ~/ 3) % 2 == 0,
          5 => row * column % 2 + row * column % 3 == 0,
          6 => (row * column % 2 + row * column % 3) % 2 == 0,
          _ => ((row + column) % 2 + row * column % 3) % 2 == 0,
        };
        if (turns) dark[row * side + column] ^= 1;
      }
    }
  }

  /// The standard's count of what a camera reads badly: long runs of one
  /// colour, squares of one colour, what looks like a corner's square,
  /// and a picture that is far from half dark.
  static int _penalty(Uint8List dark, int side) {
    var count = 0;
    const like = [1, 0, 1, 1, 1, 0, 1];
    for (var way = 0; way < 2; way++) {
      int at(int line, int along) => way == 0 ? dark[line * side + along] : dark[along * side + line];
      for (var line = 0; line < side; line++) {
        var run = 1;
        for (var along = 1; along <= side; along++) {
          if (along < side && at(line, along) == at(line, along - 1)) {
            run++;
            continue;
          }
          if (run >= 5) count += 3 + (run - 5);
          run = 1;
        }
        for (var along = 0; along + 7 <= side; along++) {
          var isLike = true;
          for (var step = 0; step < 7 && isLike; step++) {
            isLike = at(line, along + step) == like[step];
          }
          if (!isLike) continue;
          // Four light modules before it, and four after it, each count:
          // those that are there, since nothing is beyond an edge.
          bool lightFrom(int from) {
            if (from < 0 || from + 4 > side) return false;
            for (var step = from; step < from + 4; step++) {
              if (at(line, step) == 1) return false;
            }
            return true;
          }

          if (lightFrom(along - 4)) count += 40;
          if (lightFrom(along + 7)) count += 40;
        }
      }
    }
    var all = 0;
    for (var row = 0; row < side; row++) {
      for (var column = 0; column < side; column++) {
        final one = dark[row * side + column];
        all += one;
        if (row + 1 < side &&
            column + 1 < side &&
            one == dark[row * side + column + 1] &&
            one == dark[(row + 1) * side + column] &&
            one == dark[(row + 1) * side + column + 1]) {
          count += 3;
        }
      }
    }
    final total = side * side;
    // Ten for each twentieth it is off from half dark, the first not counted.
    count += (((all * 20 - total * 10).abs() + total - 1) ~/ total - 1) * 10;
    return count;
  }
}
