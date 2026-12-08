import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../tuner_style.dart';
import 'maxi_pose.dart';
import 'maxi_shapes.dart';

/// Everything needed to draw one frame of Maxi.
@immutable
class MaxiFrame {
  const MaxiFrame({
    required this.pose,
    required this.tailDegrees,
    required this.hop,
    required this.happyEyes,
  });

  static const MaxiFrame calm = MaxiFrame(
    pose: MaxiPose.calm,
    tailDegrees: 0,
    hop: 0,
    happyEyes: false,
  );

  final MaxiPose pose;
  final double tailDegrees;

  /// How high the head is lifted. The body rises 0.6 × as much.
  final double hop;
  final bool happyEyes;

  @override
  bool operator ==(Object other) =>
      other is MaxiFrame &&
      other.pose == pose &&
      other.tailDegrees == tailDegrees &&
      other.hop == hop &&
      other.happyEyes == happyEyes;

  @override
  int get hashCode => Object.hash(pose, tailDegrees, hop, happyEyes);
}

/// Maxi's origin on the 360 × 200 panel. He is mirrored to face the needle.
const Offset _panelOrigin = Offset(330, 30);

/// Everything Maxi can cover in his own coordinates, including the tail,
/// head tilt and hop at their widest.
const Rect _localReach = Rect.fromLTRB(-15, 5, 130, 157);

/// Where Maxi can draw on the panel, already multiplied by [scale].
Rect maxiPanelBounds(double scale) => Rect.fromLTRB(
  (_panelOrigin.dx - _localReach.right) * scale,
  (_panelOrigin.dy + _localReach.top) * scale,
  (_panelOrigin.dx - _localReach.left) * scale,
  (_panelOrigin.dy + _localReach.bottom) * scale,
);

class MaxiPainter extends CustomPainter {
  MaxiPainter({required this.frame, required this.scale})
    : super(repaint: frame);

  final ValueListenable<MaxiFrame> frame;

  /// The panel's scale, `s` in the design.
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame.value;
    canvas
      ..save()
      ..scale(scale)
      ..translate(_panelOrigin.dx, _panelOrigin.dy)
      ..scale(-1, 1)
      ..translate(0, -f.hop * 0.6);

    canvas.save();
    rotateAround(canvas, maxiTailPivot, f.tailDegrees);
    canvas.drawLine(
      const Offset(26, 112),
      const Offset(12, 96),
      Paint()
        ..color = TunerColors.ink
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    paintFur(canvas, maxiTailTuft);
    canvas.restore();

    paintFur(canvas, maxiBody);

    canvas.translate(0, -f.hop * 0.4);
    rotateAround(canvas, maxiHeadPivot, f.pose.headDegrees);
    paintMaxiHead(
      canvas,
      earDegrees: f.pose.earDegrees,
      happyEyes: f.happyEyes,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MaxiPainter oldDelegate) =>
      frame != oldDelegate.frame || scale != oldDelegate.scale;
}
