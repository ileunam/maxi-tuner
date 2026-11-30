import 'dart:math' as math;
import 'dart:ui';

/// Where the needle rests, just below the scale, when there is no reading.
const double restPosition = -57;

/// The needle's pivot on the 360 × 560 dial canvas.
const Offset dialPivot = Offset(30, 330);

const double _maxCents = 50;
const double _sweepRadians = 48 * math.pi / 180;
const double _tauMicroseconds = 95000;
const double _snapDistance = 0.05;

/// Limits only the needle's travel. The reading itself is not changed.
double needleTarget(double? cents) =>
    cents?.clamp(-_maxCents, _maxCents) ?? restPosition;

/// Canvas angle in radians. Negative points up, toward sharp notes.
double needleAngle(double position) => -position / _maxCents * _sweepRadians;

Offset dialPoint(double radius, double position) =>
    dialPivot + Offset.fromDirection(needleAngle(position), radius);

/// Exponential smoothing that does not depend on the frame rate.
double advanceNeedle(double position, double target, Duration dt) {
  final blend = 1 - math.exp(-dt.inMicroseconds / _tauMicroseconds);
  final next = position + (target - position) * blend;
  return (target - next).abs() < _snapDistance ? target : next;
}
