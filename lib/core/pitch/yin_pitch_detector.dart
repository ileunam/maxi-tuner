import 'dart:math';
import 'dart:typed_data';

import 'window_assembler.dart';

class PitchEstimate {
  const PitchEstimate({required this.frequencyHz, required this.confidence});

  final double frequencyHz;

  /// Algorithm score from 0 to 1. This is not a probability.
  final double confidence;
}

class PitchAnalysis {
  const PitchAnalysis({required this.levelDbfs, required this.estimate});

  /// RMS level without the DC offset. Never lower than -120.
  final double levelDbfs;

  /// Null when the window has no reliable pitch.
  final PitchEstimate? estimate;
}

/// Asynchronous so the analysis can move to another isolate.
typedef WindowAnalyzer = Future<PitchAnalysis> Function(AudioWindow window);

/// YIN pitch detection for single notes between 50 and 1400 Hz.
class YinPitchDetector {
  const YinPitchDetector();

  static const double _minFrequency = 50;
  static const double _maxFrequency = 1400;
  static const double _threshold = 0.15;
  static const double _minLevelDbfs = -60;
  static const double _floorDbfs = -120;

  /// Does not modify the window's samples.
  PitchAnalysis analyze(AudioWindow window) {
    final samples = _withoutDcOffset(window.samples);
    final level = _levelDbfs(samples);
    return PitchAnalysis(
      levelDbfs: level,
      estimate: level < _minLevelDbfs
          ? null
          : _estimate(samples, window.sampleRate),
    );
  }

  static PitchEstimate? _estimate(Float64List samples, int sampleRate) {
    final maxLag = (sampleRate / _minFrequency).ceil() + 1;
    final width = samples.length - (maxLag + 1);
    if (width <= 0) return null;

    // Only the last three lags are needed, so the search can stop early.
    var sum = 0.0;
    var beforeDifference = 0.0;
    var difference = 0.0;
    var normalized = 1.0;
    var descending = false;

    // Start at the shortest lags, not at the 1400 Hz limit. Otherwise, a
    // higher tone would match at a multiple of its period and look like a
    // lower note. Out-of-range results are rejected after the search.
    for (var lag = 1; lag <= maxLag + 1; lag++) {
      final nextDifference = _difference(samples, lag, width);
      sum += nextDifference;
      final nextNormalized = sum > 0 ? nextDifference * lag / sum : 1.0;

      if (descending && nextNormalized >= normalized) {
        return _refine(
          sampleRate: sampleRate,
          lag: lag - 1,
          before: beforeDifference,
          at: difference,
          after: nextDifference,
          normalized: normalized,
        );
      }
      if (lag >= 2 && lag <= maxLag && nextNormalized < _threshold) {
        descending = true;
      }

      beforeDifference = difference;
      difference = nextDifference;
      normalized = nextNormalized;
    }
    return null;
  }

  /// Uses a parabola to find the minimum between samples.
  static PitchEstimate? _refine({
    required int sampleRate,
    required int lag,
    required double before,
    required double at,
    required double after,
    required double normalized,
  }) {
    final curvature = before - 2 * at + after;
    final offset = curvature > 0
        ? (0.5 * (before - after) / curvature).clamp(-1.0, 1.0)
        : 0.0;
    final frequency = sampleRate / (lag + offset);

    // Allow for numerical error at the range limits: 1 cent low, 3 cents high.
    if (frequency < _minFrequency * pow(2, -1 / 1200) ||
        frequency > _maxFrequency * pow(2, 3 / 1200)) {
      return null;
    }
    return PitchEstimate(
      frequencyHz: frequency,
      confidence: (1 - normalized).clamp(0.0, 1.0),
    );
  }

  static double _difference(Float64List samples, int lag, int width) {
    var sum = 0.0;
    for (var i = 0; i < width; i++) {
      final delta = samples[i] - samples[i + lag];
      sum += delta * delta;
    }
    return sum;
  }

  static Float64List _withoutDcOffset(Float64List samples) {
    final result = Float64List(samples.length);
    if (samples.isEmpty) return result;
    var sum = 0.0;
    for (final sample in samples) {
      sum += sample;
    }
    final mean = sum / samples.length;
    for (var i = 0; i < samples.length; i++) {
      result[i] = samples[i] - mean;
    }
    return result;
  }

  static double _levelDbfs(Float64List samples) {
    var energy = 0.0;
    for (final sample in samples) {
      energy += sample * sample;
    }
    if (energy == 0) return _floorDbfs;
    return max(_floorDbfs, 10 * log(energy / samples.length) / ln10);
  }
}
