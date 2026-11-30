import '../audio/audio_source.dart';
import '../pitch/window_assembler.dart';
import '../pitch/yin_pitch_detector.dart';
import 'reading_stabilizer.dart';
import 'tuner_contract.dart';

/// Turns audio blocks into stable readings.
class PitchPipeline {
  PitchPipeline({WindowAnalyzer? analyzer})
    : _analyze = analyzer ?? _analyzeHere;

  final WindowAnalyzer _analyze;
  final WindowAssembler _assembler = WindowAssembler();
  final ReadingStabilizer _stabilizer = ReadingStabilizer();

  int? _sampleRate;
  double? _levelDbfs;
  bool _processing = false;

  /// Changes on every [reset], so results from older analyses are ignored.
  int _generation = 0;

  TunerReading? get reading => _stabilizer.reading;

  /// Null until the first window is analyzed.
  double? get levelDbfs => _levelDbfs;

  static Future<PitchAnalysis> _analyzeHere(AudioWindow window) async =>
      const YinPitchDetector().analyze(window);

  /// Analyzes the windows completed by [data], which arrived at [now].
  ///
  /// Set [discontinuity] when audio was lost just before [data]. Returns true
  /// if it analyzed at least one window and [reset] was not called meanwhile.
  ///
  /// Wait for each call to finish before the next one, unless [reset] is
  /// called in between.
  Future<bool> process(
    AudioData data,
    Duration now, {
    bool discontinuity = false,
  }) async {
    if (_processing) throw StateError('Audio is already being processed.');
    _processing = true;
    final generation = _generation;
    try {
      if (discontinuity) _assembler.reset();
      if (data.sampleRate != _sampleRate) {
        // The assembler also drops its buffered audio when the rate changes.
        _sampleRate = data.sampleRate;
        _stabilizer.reset();
      }

      var analyzed = false;
      for (final window in _assembler.add(data.samples, data.sampleRate)) {
        _stabilizer.tick(now);
        final analysis = await _analyze(window);
        if (generation != _generation) return false;

        _levelDbfs = analysis.levelDbfs;
        if (analysis.estimate case final estimate?) {
          _stabilizer.addEstimate(estimate, now);
        } else {
          _stabilizer.addMiss(now);
        }
        analyzed = true;
      }
      return analyzed;
    } finally {
      if (generation == _generation) _processing = false;
    }
  }

  /// Returns true if the reading expired in this call.
  bool tick(Duration now) {
    final hadReading = reading != null;
    _stabilizer.tick(now);
    return hadReading && reading == null;
  }

  /// Clears everything and discards any analysis in progress.
  void reset() {
    _generation++;
    _processing = false;
    _assembler.reset();
    _stabilizer.reset();
    _levelDbfs = null;
  }
}
