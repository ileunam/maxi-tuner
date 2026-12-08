import 'dart:math' as math;
import 'dart:ui';

import '../tuner_style.dart';

/// A piece of Maxi's coat, in his own coordinates (see the design, §4).
sealed class FurShape {
  const FurShape();

  /// Draws the shape grown by [grow] on every side.
  void paint(Canvas canvas, Paint paint, {double grow = 0});
}

class FurCircle extends FurShape {
  const FurCircle(this.x, this.y, this.radius);

  final double x;
  final double y;
  final double radius;

  @override
  void paint(Canvas canvas, Paint paint, {double grow = 0}) =>
      canvas.drawCircle(Offset(x, y), radius + grow, paint);
}

class FurEllipse extends FurShape {
  const FurEllipse(this.x, this.y, this.radiusX, this.radiusY);

  final double x;
  final double y;
  final double radiusX;
  final double radiusY;

  @override
  void paint(Canvas canvas, Paint paint, {double grow = 0}) => canvas.drawOval(
    Rect.fromCenter(
      center: Offset(x, y),
      width: 2 * (radiusX + grow),
      height: 2 * (radiusY + grow),
    ),
    paint,
  );
}

class FurRect extends FurShape {
  const FurRect(this.left, this.top, this.width, this.height, this.radius);

  final double left;
  final double top;
  final double width;
  final double height;
  final double radius;

  @override
  void paint(Canvas canvas, Paint paint, {double grow = 0}) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height).inflate(grow),
      Radius.circular(radius + grow),
    ),
    paint,
  );
}

const List<FurShape> maxiTailTuft = [FurCircle(9, 91, 10)];

const List<FurShape> maxiBody = [
  FurEllipse(52, 120, 31, 22),
  FurCircle(37, 124, 19),
  FurCircle(80, 102, 17),
  FurRect(74, 108, 12, 36, 6),
  FurCircle(81, 145, 8),
  FurCircle(53, 146, 8),
  FurRect(70, 66, 20, 44, 8),
];

const List<FurShape> maxiHead = [
  FurCircle(74, 40, 12),
  FurCircle(87, 32, 13),
  FurCircle(99, 41, 10),
  FurCircle(86, 60, 20),
  FurRect(96, 54, 27, 14, 7),
];

const List<FurShape> maxiEar = [
  FurEllipse(73, 70, 9, 18),
  FurCircle(73, 88, 9),
];

const Offset maxiTailPivot = Offset(26, 112);
const Offset maxiHeadPivot = Offset(80, 80);
const Offset maxiEarPivot = Offset(73, 54);

/// The outline is 5 wide, so each shape grows by half of it.
const double _outlineGrow = 2.5;

/// Draws every outline first and every fill after, so the curls merge into
/// one silhouette.
void paintFur(
  Canvas canvas,
  List<FurShape> shapes, {
  Color fill = TunerColors.fur,
  Color outline = TunerColors.ink,
}) {
  final outlinePaint = Paint()..color = outline;
  final fillPaint = Paint()..color = fill;
  for (final shape in shapes) {
    shape.paint(canvas, outlinePaint, grow: _outlineGrow);
  }
  for (final shape in shapes) {
    shape.paint(canvas, fillPaint);
  }
}

/// Rotates [canvas] by [degrees] around [pivot]. Negative is
/// counterclockwise in Maxi's coordinates.
void rotateAround(Canvas canvas, Offset pivot, double degrees) {
  canvas
    ..translate(pivot.dx, pivot.dy)
    ..rotate(degrees * math.pi / 180)
    ..translate(-pivot.dx, -pivot.dy);
}

/// The head, nose, eye and ear, facing right. Shared with the app icon.
void paintMaxiHead(
  Canvas canvas, {
  required double earDegrees,
  required bool happyEyes,
}) {
  final ink = Paint()..color = TunerColors.ink;
  paintFur(canvas, maxiHead);
  canvas.drawCircle(const Offset(122, 60), 4.3, ink);
  if (happyEyes) {
    canvas.drawPath(
      Path()
        ..moveTo(87.5, 56)
        ..quadraticBezierTo(92, 50.5, 96.5, 56),
      Paint()
        ..color = TunerColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  } else {
    canvas.drawCircle(const Offset(92, 54), 2.9, ink);
  }
  canvas.save();
  rotateAround(canvas, maxiEarPivot, earDegrees);
  paintFur(canvas, maxiEar);
  canvas.restore();
}
