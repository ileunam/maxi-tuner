import 'dart:math';

import '../music/notes.dart';
import '../pitch/yin_pitch_detector.dart';
import 'tuner_contract.dart';

/// Filters brief errors and keeps the displayed note stable.
class ReadingStabilizer {
  static const int _medianSize = 5;
  static const int _firstReadingCount = 2;
  static const int _noteChangeCount = 3;
  static const double _noteChangeCents = 60;
  static const double _compatibleCents = 50;
  static const Duration _timeout = Duration(milliseconds: 300);

  final List<double> _accepted = [];

  /// Consecutive estimates that may become the first reading or a new note.
  List<double> _pending = [];
  TunerReading? _reading;

  TunerReading? get reading => _reading;

  void addEstimate(PitchEstimate estimate, Duration now) {
    final frequency = estimate.frequencyHz;
    final current = _reading;

    if (current != null) {
      // Compare with the displayed note, not the median, to add hysteresis.
      final noteFrequency = midiToFrequency(current.midiNote);
      if (centsBetween(frequency, noteFrequency).abs() <= _noteChangeCents) {
        _pending = [];
        _accepted.add(frequency);
        if (_accepted.length > _medianSize) _accepted.removeAt(0);
        _update(estimate, now, midiNote: current.midiNote);
        return;
      }
    }

    final candidates = [..._pending, frequency];
    _pending = _areCompatible(candidates) ? candidates : [frequency];
    final required = current == null ? _firstReadingCount : _noteChangeCount;
    if (_pending.length < required) return;

    _accepted
      ..clear()
      ..addAll(_pending);
    _pending = [];
    _update(estimate, now, midiNote: nearestMidi(_median(_accepted)));
  }

  /// A window without an estimate breaks any pending confirmation.
  void addMiss(Duration now) => _pending = [];

  /// Clears the reading 300 ms after the last accepted estimate.
  ///
  /// Estimates that are valid but not accepted do not extend this time.
  void tick(Duration now) {
    final current = _reading;
    if (current != null && now - current.timestamp >= _timeout) reset();
  }

  void reset() {
    _accepted.clear();
    _pending = [];
    _reading = null;
  }

  void _update(
    PitchEstimate estimate,
    Duration now, {
    required int midiNote,
  }) {
    final frequency = _median(_accepted);
    _reading = TunerReading(
      frequencyHz: frequency,
      midiNote: midiNote,
      cents: centsBetween(frequency, midiToFrequency(midiNote)),
      confidence: estimate.confidence,
      timestamp: now,
    );
  }

  static bool _areCompatible(List<double> frequencies) =>
      centsBetween(frequencies.reduce(max), frequencies.reduce(min)) <
      _compatibleCents;

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}
