import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/music/notes.dart';
import 'package:maxi_tuner/core/pitch/window_assembler.dart';
import 'package:maxi_tuner/core/pitch/yin_pitch_detector.dart';

import '../../support/signals.dart';

PitchAnalysis run(Float64List samples, int rate) => const YinPitchDetector()
    .analyze(AudioWindow(samples: samples, sampleRate: rate));

int windowLength(int rate) => (4096 * rate / 44100).round();

const spectra = {
  'pure': [1.0],
  'harmonic': [1.0, 0.6, 0.4, 0.25],
  'weak fundamental': [0.1, 1.0, 0.8, 0.5],
};

void main() {
  for (final rate in [44100, 48000]) {
    for (final MapEntry(key: name, value: amps) in spectra.entries) {
      test('meets accuracy: $name at $rate Hz', () {
        for (var hz = 50.0; hz <= 1400; hz *= pow(2, 37 / 1200)) {
          for (final phase in [0.0, 0.7, 1.9]) {
            final reason = '$hz Hz, phase $phase';
            final result = run(
              tone(hz, rate, windowLength(rate), amps: amps, phase: phase),
              rate,
            ).estimate;
            expect(result, isNotNull, reason: reason);
            expect(
              centsBetween(result!.frequencyHz, hz).abs(),
              lessThanOrEqualTo(hz <= 700 ? 1 : 3),
              reason: reason,
            );
            expect(result.confidence, inInclusiveRange(0.85, 1));
          }
        }
      });
    }

    test('rejects out-of-range tones at $rate Hz', () {
      for (final hz in [30.0, 40.0, 48.0, 1500.0, 2000.0, 3000.0, 5000.0]) {
        expect(
          run(tone(hz, rate, windowLength(rate)), rate).estimate,
          isNull,
          reason: '$hz Hz',
        );
      }
    });
  }

  test('accepts both range limits', () {
    for (final hz in [50.0, 1400.0]) {
      expect(
        run(tone(hz, 44100, 4096), 44100).estimate,
        isNotNull,
        reason: '$hz Hz',
      );
    }
  });

  test('rejects silence, DC, quiet input and noise', () {
    final dc = Float64List(4096)..fillRange(0, 4096, 0.5);
    for (final samples in [Float64List(4096), dc]) {
      final result = run(samples, 44100);
      expect(result.estimate, isNull);
      expect(result.levelDbfs, -120);
    }
    expect(run(tone(110, 44100, 4096, peak: 0.0001), 44100).estimate, isNull);
    for (var seed = 1; seed <= 100; seed++) {
      expect(
        run(whiteNoise(seed, 4096), 44100).estimate,
        isNull,
        reason: 'seed $seed',
      );
    }
  });

  test('rejects empty and too-short windows', () {
    expect(run(Float64List(0), 44100).levelDbfs, -120);
    expect(run(Float64List(0), 44100).estimate, isNull);
    expect(run(tone(440, 44100, 500), 44100).estimate, isNull);
  });

  test('ignores a DC offset, reports RMS level and keeps its input', () {
    final samples = tone(110, 44100, 4096);
    for (var i = 0; i < samples.length; i++) {
      samples[i] += 0.3;
    }
    final original = Float64List.fromList(samples);
    final result = run(samples, 44100);
    expect(
      centsBetween(result.estimate!.frequencyHz, 110).abs(),
      lessThan(1),
    );
    expect(result.levelDbfs, closeTo(-9.03, 0.1));
    expect(samples, original);
  });
}
