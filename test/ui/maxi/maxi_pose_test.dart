import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/maxi/maxi_pose.dart';

MaxiPose pose(double ear, double head, double tail) =>
    MaxiPose(earDegrees: ear, headDegrees: head, tailAmplitude: tail);

MaxiPose run(MaxiPose from, MaxiPose to, int steps, Duration step) {
  var current = from;
  for (var i = 0; i < steps; i++) {
    current = advancePose(current, to, step);
  }
  return current;
}

void main() {
  test('el ánimo sigue a la lectura y al verde', () {
    expect(maxiMood(hasReading: false, inTune: false), MaxiMood.calm);
    expect(maxiMood(hasReading: false, inTune: true), MaxiMood.calm);
    expect(maxiMood(hasReading: true, inTune: false), MaxiMood.attentive);
    expect(maxiMood(hasReading: true, inTune: true), MaxiMood.happy);
  });

  test('poses objetivo', () {
    expect(targetPose(MaxiMood.calm), MaxiPose.calm);
    expect(targetPose(MaxiMood.calm), pose(0, 0, 0));
    expect(targetPose(MaxiMood.happy, cents: 3), pose(-30, 0, 1));
    expect(targetPose(MaxiMood.attentive, cents: 10), pose(-16, -4.5, 0));
    expect(targetPose(MaxiMood.attentive, cents: 40).headDegrees, -14);
    expect(targetPose(MaxiMood.attentive, cents: -40).headDegrees, 14);
    expect(targetPose(MaxiMood.attentive).headDegrees, 0);
  });

  test('el suavizado no depende de los fotogramas', () {
    final happy = targetPose(MaxiMood.happy);
    final at60 = run(
      MaxiPose.calm,
      happy,
      30,
      const Duration(microseconds: 16667),
    );
    final at120 = run(
      MaxiPose.calm,
      happy,
      60,
      const Duration(microseconds: 8333),
    );
    expect(at60.earDegrees, closeTo(at120.earDegrees, 1e-3));
    expect(at60.headDegrees, closeTo(at120.headDegrees, 1e-3));
    expect(at60.tailAmplitude, closeTo(at120.tailAmplitude, 1e-4));

    final after100ms = advancePose(
      MaxiPose.calm,
      pose(-100, 100, 1),
      const Duration(milliseconds: 100),
    );
    final part = 1 - math.exp(-1);
    expect(after100ms.earDegrees, closeTo(-100 * part, 1e-9));
    expect(
      after100ms.headDegrees,
      closeTo(100 * (1 - math.exp(-100 / 130)), 1e-9),
    );
    expect(after100ms.tailAmplitude, closeTo(1 - math.exp(-100 / 160), 1e-9));
  });

  test('llega exactamente al destino', () {
    final happy = targetPose(MaxiMood.happy);
    expect(
      run(MaxiPose.calm, happy, 180, const Duration(microseconds: 16667)),
      happy,
    );
  });

  test('cola y salto', () {
    expect(
      tailDegrees(1, const Duration(microseconds: 104167)),
      closeTo(28, 0.01),
    );
    expect(tailDegrees(0, const Duration(milliseconds: 1234)), 0);
    expect(hopHeight(const Duration(milliseconds: 300)), closeTo(10, 1e-9));
    expect(hopHeight(Duration.zero), 0);
    expect(hopHeight(const Duration(milliseconds: 600)), 0);
    expect(hopHeight(const Duration(seconds: 2)), 0);
  });
}
