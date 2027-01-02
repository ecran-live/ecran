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
}
