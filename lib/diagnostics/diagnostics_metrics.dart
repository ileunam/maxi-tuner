import '../core/tuner/tuner_contract.dart';

/// Capture and analysis measurements for the phone tests.
class DiagnosticsMetrics {
  final List<Duration> _analyses = [];
  final Set<Duration> _readingTimes = {};
  Duration? _lastBlock;
  Duration _maxBlockGap = Duration.zero;

  Duration get maxBlockGap => _maxBlockGap;

  Duration get analysisP95 {
    if (_analyses.isEmpty) return Duration.zero;
    final sorted = [..._analyses]..sort();
    return sorted[(sorted.length * 0.95).ceil() - 1];
  }

  /// Based on distinct reading times. Zero with fewer than two.
  double get readingsPerSecond {
    if (_readingTimes.length < 2) return 0;
    final elapsed = _readingTimes.last - _readingTimes.first;
    return (_readingTimes.length - 1) *
        Duration.microsecondsPerSecond /
        elapsed.inMicroseconds;
  }

  void recordBlock(Duration now) {
    if (_lastBlock case final last? when now - last > _maxBlockGap) {
      _maxBlockGap = now - last;
    }
    _lastBlock = now;
  }

  void recordAnalysis(Duration elapsed) => _analyses.add(elapsed);

  void recordReading(TunerReading reading) =>
      _readingTimes.add(reading.timestamp);

  void reset() {
    _analyses.clear();
    _readingTimes.clear();
    _lastBlock = null;
    _maxBlockGap = Duration.zero;
  }
}
