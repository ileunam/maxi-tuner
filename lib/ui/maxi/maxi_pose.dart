import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// How Maxi reacts to the tuner.
enum MaxiMood {
  /// No reading.
  calm,

  /// A note that is not in tune.
  attentive,

  /// A note in tune: the same condition as the green zone.
  happy,
}

MaxiMood maxiMood({required bool hasReading, required bool inTune}) {
  if (!hasReading) return MaxiMood.calm;
  return inTune ? MaxiMood.happy : MaxiMood.attentive;
}

/// Angles in Maxi's own coordinates, where negative lifts the ear and raises
/// the snout. The tail amplitude goes from 0 (still) to 1 (wagging).
@immutable
class MaxiPose {
  const MaxiPose({
    required this.earDegrees,
    required this.headDegrees,
    required this.tailAmplitude,
  });

  static const MaxiPose calm = MaxiPose(
    earDegrees: 0,
    headDegrees: 0,
    tailAmplitude: 0,
  );

  final double earDegrees;
  final double headDegrees;
  final double tailAmplitude;

  @override
  bool operator ==(Object other) =>
      other is MaxiPose &&
      other.earDegrees == earDegrees &&
      other.headDegrees == headDegrees &&
      other.tailAmplitude == tailAmplitude;

  @override
  int get hashCode => Object.hash(earDegrees, headDegrees, tailAmplitude);

  @override
  String toString() =>
      'MaxiPose(ear: $earDegrees, head: $headDegrees, tail: $tailAmplitude)';
}

/// The head tilts toward the note: up when it is sharp.
MaxiPose targetPose(MaxiMood mood, {double? cents}) => switch (mood) {
  MaxiMood.calm => MaxiPose.calm,
  MaxiMood.attentive => MaxiPose(
    earDegrees: -16,
    headDegrees: (-(cents ?? 0) * 0.45).clamp(-14.0, 14.0),
    tailAmplitude: 0,
  ),
  MaxiMood.happy => const MaxiPose(
    earDegrees: -30,
    headDegrees: 0,
    tailAmplitude: 1,
  ),
};

const double _earTauMs = 100;
const double _headTauMs = 130;
const double _tailTauMs = 160;
const double _angleSnap = 0.05;
const double _amplitudeSnap = 0.005;

/// Same frame-rate-independent smoothing as the needle, per part.
MaxiPose advancePose(MaxiPose current, MaxiPose target, Duration dt) {
  double step(double value, double goal, double tauMs, double snap) {
    final blend = 1 - math.exp(-dt.inMicroseconds / 1000 / tauMs);
    final next = value + (goal - value) * blend;
    return (goal - next).abs() < snap ? goal : next;
  }

  return MaxiPose(
    earDegrees: step(
      current.earDegrees,
      target.earDegrees,
      _earTauMs,
      _angleSnap,
    ),
    headDegrees: step(
      current.headDegrees,
      target.headDegrees,
      _headTauMs,
      _angleSnap,
    ),
    tailAmplitude: step(
      current.tailAmplitude,
      target.tailAmplitude,
      _tailTauMs,
      _amplitudeSnap,
    ),
  );
}

/// Wags 2.4 times per second, up to 28° each way.
double tailDegrees(double amplitude, Duration elapsed) =>
    amplitude * 28 * math.sin(2 * math.pi * 2.4 * elapsed.inMicroseconds / 1e6);

const Duration hopDuration = Duration(milliseconds: 600);

/// How high the head jumps after Maxi becomes happy. The body uses 0.6 ×.
double hopHeight(Duration sinceHappy) {
  if (sinceHappy <= Duration.zero || sinceHappy >= hopDuration) return 0;
  return 10 *
      math.sin(
        math.pi * sinceHappy.inMicroseconds / hopDuration.inMicroseconds,
      );
}
