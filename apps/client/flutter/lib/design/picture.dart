// The picture a phone's camera reads, drawn: the kit works out which
// modules are dark, and this paints them, with the light ones a camera
// needs around them.

import 'package:ecran_kit/picture/picture.dart';
import 'package:flutter/widgets.dart';

import 'look.dart';

class PhonePictureView extends StatelessWidget {
  const PhonePictureView({super.key, required this.picture, required this.side});

  final PhonePicture picture;

  /// How wide and high it is drawn, the light modules around it counted.
  final double side;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: side, child: CustomPaint(painter: _Modules(picture)));
}

class _Modules extends CustomPainter {
  const _Modules(this.picture);

  final PhonePicture picture;

  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = Look.ink;
    final dark = Paint()
      ..color = Look.ground
      ..isAntiAlias = false;
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)), light);
    final module = size.width / (picture.side + 2 * PhonePicture.quiet);
    for (var row = 0; row < picture.side; row++) {
      // A run of dark modules is one rectangle: no line shows between two.
      var from = -1;
      for (var column = 0; column <= picture.side; column++) {
        final isDark = column < picture.side && picture.isDark(row, column);
        if (isDark && from < 0) from = column;
        if (!isDark && from >= 0) {
          canvas.drawRect(
            Rect.fromLTRB(
              (from + PhonePicture.quiet) * module,
              (row + PhonePicture.quiet) * module,
              (column + PhonePicture.quiet) * module,
              (row + 1 + PhonePicture.quiet) * module,
            ),
            dark,
          );
          from = -1;
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Modules old) => !identical(old.picture, picture);
}
