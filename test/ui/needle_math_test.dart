import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/needle_math.dart';

void main() {
  test('limita el destino y usa el reposo sin lectura', () {
    expect(needleTarget(null), -57);
    expect([-60.0, -50.0, 0.0, 50.0, 60.0].map(needleTarget), [
      -50,
      -50,
      0,
      50,
      50,
    ]);
  });

  test('convierte la posición en ángulo, con la nota alta hacia arriba', () {
    const rad = math.pi / 180;
    expect(needleAngle(0), closeTo(0, 1e-9));
    expect(needleAngle(50), closeTo(-48 * rad, 1e-9));
    expect(needleAngle(-50), closeTo(48 * rad, 1e-9));
    expect(needleAngle(-57), closeTo(54.72 * rad, 1e-9));
    expect(dialPoint(276, 0), const Offset(306, 330));
    expect(dialPoint(276, 50).dy, lessThan(330));
  });

  test('el movimiento es equivalente a 60 y 120 Hz', () {
    double run(int frames, int micros) {
      var p = -50.0;
      for (var i = 0; i < frames; i++) {
        p = advanceNeedle(p, 0, Duration(microseconds: micros));
      }
      return p;
    }

    expect(run(6, 16667), closeTo(run(12, 8333), 0.01));
    expect(
      advanceNeedle(-50, 0, const Duration(milliseconds: 95)),
      closeTo(-18.394, 0.001),
    );
  });

  test('llega exactamente al destino', () {
    expect(advanceNeedle(0.04, 0, Duration.zero), 0);
  });
}
