// The app's colours and sizes, said once. A television is drawn on a
// dark ground whatever the system is set to; a size is a number of
// Flutter's own pixels, of which a television has 960 by 540.

import 'package:flutter/widgets.dart';

abstract final class Look {
  static const Color ground = Color(0xFF0E0C13);
  static const Color ink = Color(0xFFF1EEF7);
  static const Color soft = Color(0xFFA8A2B8);
  static const Color line = Color(0xFF4A4558);

  /// What is under the focus is drawn the other way round: the ink as
  /// its ground, and these on it.
  static const Color onFocus = Color(0xFF14121A);
  static const Color softOnFocus = Color(0xFF4A4558);

  /// The brand's violet and its colour of a fault on a dark ground
  /// (`packages/brand/brand.json`), held equal to that file by a test.
  static const Color violet = Color(0xFF8B5CF6);
  static const Color fault = Color(0xFFF87171);

  static const TextStyle words = TextStyle(color: ink, fontSize: 18, height: 1.35, fontWeight: FontWeight.w400);
  static const TextStyle quiet = TextStyle(color: soft, fontSize: 18, height: 1.35, fontWeight: FontWeight.w400);
  static const TextStyle title = TextStyle(color: ink, fontSize: 30, height: 1.2, fontWeight: FontWeight.w700);
  static const TextStyle address = TextStyle(color: ink, fontSize: 24, height: 1.25, fontWeight: FontWeight.w600);
  static const TextStyle code =
      TextStyle(color: ink, fontSize: 50, height: 1.15, fontWeight: FontWeight.w800, fontFamily: 'monospace', letterSpacing: 2);

  /// How much of the screen's width a page of words and a list take.
  static const double pageWidth = 0.62;
  static const double gap = 14;

  /// How far from the screen's top a page begins that stands there.
  static const double top = 48;

  // The library.

  /// The side bar's ground while it is open, and a card's where it has
  /// no picture.
  static const Color bar = Color(0xFF17141F);
  static const Color card = Color(0xFF1E1B27);

  /// Over a page while the side bar is open over it.
  static const Color scrim = Color(0x990E0C13);

  static const TextStyle heading = TextStyle(color: ink, fontSize: 15, height: 1.3, fontWeight: FontWeight.w600);
  static const TextStyle small = TextStyle(color: soft, fontSize: 12, height: 1.3, fontWeight: FontWeight.w400);
  static const TextStyle facts = TextStyle(color: soft, fontSize: 15, height: 1.35, fontWeight: FontWeight.w400);

  /// How wide the side bar is, closed and open.
  static const double rail = 64;
  static const double railOpen = 236;

  /// How far a page's words and its rows begin from its left edge, and
  /// how far from the screen's edges anything is that has to be read: a
  /// television may cut its picture's edges off.
  static const double pageLeft = 24;
  static const double edge = 48;
  static const double edgeTop = 27;

  /// How much of a page's height its large preview takes.
  static const double preview = 250;

  /// A poster, the room between two, and a row: its heading, its
  /// posters and the room under them.
  static const double poster = 100;
  static const double posterHeight = 150;
  static const double posterGap = 12;
  static const double rowHeading = 28;
  static const double rowGap = 14;
  static const double row = rowHeading + posterHeight + rowGap;

  /// How many rows a page draws from the one under the focus, and how
  /// many posters of each from the one it is drawn from: what is on the
  /// screen, and one more that comes into it.
  static const int rowsInView = 3;
  static const int postersInView = 9;

  /// How long a row or a page takes to come to where the focus went.
  static const Duration glide = Duration(milliseconds: 140);
}
