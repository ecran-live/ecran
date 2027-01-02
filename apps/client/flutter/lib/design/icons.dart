// The side bar's icons, drawn here: a few lines each, in one weight, and
// no set of somebody else's. Each is drawn in a square of twenty, and
// takes the colour it is handed.

import 'dart:math' as math;

import 'package:ecran_kit/models/library.dart';
import 'package:flutter/widgets.dart';

class SectionIcon extends StatelessWidget {
  const SectionIcon(this.section, {super.key, required this.color, this.size = 20});

  final AppSection section;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _Drawn(section, color));
}

class _Drawn extends CustomPainter {
  const _Drawn(this.section, this.color);

  final AppSection section;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final full = Paint()..color = color;
    RRect box(double left, double top, double right, double bottom, double corner) =>
        RRect.fromLTRBR(left, top, right, bottom, Radius.circular(corner));
    switch (section) {
      case AppSection.search:
        // A glass and its handle.
        canvas.drawCircle(const Offset(8.5, 8.5), 5.5, line);
        canvas.drawLine(const Offset(12.6, 12.6), const Offset(17, 17), line);
      case AppSection.home:
        // A roof over a house.
        canvas.drawPath(
          Path()
            ..moveTo(2.5, 9.5)
            ..lineTo(10, 3)
            ..lineTo(17.5, 9.5),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 8.5)
            ..lineTo(4.5, 17)
            ..lineTo(15.5, 17)
            ..lineTo(15.5, 8.5),
          line,
        );
      case AppSection.series:
        // A screen on its foot.
        canvas.drawRRect(box(2.5, 3.5, 17.5, 13.5, 2), line);
        canvas.drawLine(const Offset(6.5, 17), const Offset(13.5, 17), line);
      case AppSection.films:
        // A frame of film: its two edges, and the holes along them.
        canvas.drawRRect(box(2.5, 3, 17.5, 17, 2), line);
        canvas.drawLine(const Offset(6.5, 3), const Offset(6.5, 17), line);
        canvas.drawLine(const Offset(13.5, 3), const Offset(13.5, 17), line);
        for (final y in const [6.5, 10.0, 13.5]) {
          canvas.drawCircle(Offset(4.5, y), 0.7, full);
          canvas.drawCircle(Offset(15.5, y), 0.7, full);
        }
      case AppSection.anime:
        // A star of four points.
        final star = Path()..moveTo(10, 2.5);
        for (var point = 1; point < 8; point++) {
          final far = point.isEven ? 7.5 : 2.6;
          final turn = point * math.pi / 4;
          star.lineTo(10 + far * math.sin(turn), 10 - far * math.cos(turn));
        }
        canvas.drawPath(star..close(), line);
      case AppSection.settings:
        // Three sliders, each with its knob.
        for (final (y, knob) in const [(5.0, 12.5), (10.0, 6.5), (15.0, 11.0)]) {
          canvas.drawLine(Offset(3, y), Offset(17, y), line);
          canvas.drawCircle(Offset(knob, y), 2, full);
        }
      case AppSection.whoIsWatching:
        // A head over its shoulders.
        canvas.drawCircle(const Offset(10, 6.8), 3.3, line);
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 17)
            ..cubicTo(3.5, 10.5, 16.5, 10.5, 16.5, 17),
          line,
        );
    }
  }

  @override
  bool shouldRepaint(_Drawn old) => old.section != section || old.color != color;
}
