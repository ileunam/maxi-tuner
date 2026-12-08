import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import '../tuner_style.dart';
import 'maxi_shapes.dart';

const Color guitarBodyColor = Color(0xFFD9954A);
const Color guitarNeckColor = Color(0xFF6E4126);

/// The app icon (G3e): an arc of tuner marks, a guitar and Maxi's head.
///
/// Draws on a 108 × 108 canvas, the size of an adaptive icon layer, scaled to
/// the size it gets. Launchers show only the central 72 units, so the design's
/// drawing, made for a visible circle of radius 50, is shrunk by 0.72 around
/// the center to look the same.
class MaxiIconPainter extends CustomPainter {
  const MaxiIconPainter({this.background = true});

  /// False for the adaptive icon's foreground layer.
  final bool background;

  static const double _canvas = 108;

  /// How much the design is shrunk around the center.
  static const double designScale = 0.72;
  static const Offset _center = Offset(54, 54);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _canvas, size.height / _canvas);
    if (background) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, _canvas, _canvas),
        Paint()..color = TunerColors.background,
      );
    }
    canvas
      ..translate(_center.dx, _center.dy)
      ..scale(designScale)
      ..translate(-_center.dx, -_center.dy);
    _paintArc(canvas);
    _paintGuitar(canvas);
    canvas
      ..translate(22, 26)
      ..scale(0.6)
      ..translate(-50, -10);
    paintMaxiHead(canvas, earDegrees: -28, happyEyes: true);
    canvas.restore();
  }

  static void _paintArc(Canvas canvas) {
    const center = Offset(54, 64);
    const radius = 44.0;
    for (var degrees = 30; degrees <= 150; degrees += 10) {
      final top = degrees == 90;
      final length = degrees % 30 == 0 ? 7.0 : 4.0;
      final direction = Offset.fromDirection(-degrees * math.pi / 180);
      canvas.drawLine(
        center + direction * radius,
        center + direction * (radius + length),
        Paint()
          ..color = top ? TunerColors.needle : TunerColors.ink
          ..strokeWidth = top ? 3 : 1.6
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// An acoustic guitar with the lower bout at (0, 0) and the neck up.
  static void _paintGuitar(Canvas canvas) {
    canvas
      ..save()
      ..translate(73, 82)
      ..rotate(-38 * math.pi / 180)
      ..scale(0.46);
    paintFur(
      canvas,
      const [FurRect(-4, -92, 8, 62, 2), FurRect(-6.5, -108, 13, 19, 4)],
      fill: guitarNeckColor,
      outlineWidth: 4,
    );
    paintFur(canvas, const [
      FurCircle(0, 0, 21),
      FurCircle(0, -27, 16),
    ], fill: guitarBodyColor);
    final ink = Paint()..color = TunerColors.ink;
    canvas
      ..drawCircle(const Offset(0, -13), 6, ink)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-8, 6, 16, 4),
          const Radius.circular(2),
        ),
        ink,
      );
    final string = Paint()
      ..color = TunerColors.background
      ..strokeWidth = 0.7;
    for (final x in const [-2.0, 0.0, 2.0]) {
      canvas.drawLine(Offset(x, 8), Offset(x, -92), string);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MaxiIconPainter oldDelegate) =>
      background != oldDelegate.background;
}
