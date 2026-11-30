import 'dart:math';
import 'dart:typed_data';

/// Sum of harmonics of [hz]. `amps[0]` is the fundamental.
///
/// Harmonic amplitudes add up to [peak], so the signal never exceeds it.
Float64List tone(
  double hz,
  int sampleRate,
  int length, {
  List<double> amps = const [1],
  double peak = 0.5,
  double phase = 0,
}) {
  final total = amps.reduce((a, b) => a + b);
  final samples = Float64List(length);
  for (var i = 0; i < length; i++) {
    for (var h = 1; h <= amps.length; h++) {
      samples[i] +=
          peak *
          amps[h - 1] /
          total *
          sin(2 * pi * hz * h * i / sampleRate + h * phase);
    }
  }
  return samples;
}

Float64List whiteNoise(int seed, int length, {double peak = 0.3}) {
  final random = Random(seed);
  return Float64List.fromList(
    List.generate(length, (_) => peak * (2 * random.nextDouble() - 1)),
  );
}
