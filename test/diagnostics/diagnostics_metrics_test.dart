import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';
import 'package:maxi_tuner/diagnostics/diagnostics_metrics.dart';

void main() {
  late DiagnosticsMetrics metrics;
  setUp(() => metrics = DiagnosticsMetrics());

  Duration ms(int value) => Duration(milliseconds: value);
  void read(int timestamp) => metrics.recordReading(
    TunerReading(
      frequencyHz: 110,
      midiNote: 45,
      cents: 0,
      confidence: 1,
      timestamp: ms(timestamp),
    ),
  );

  test('reports the longest gap between blocks', () {
    metrics.recordBlock(ms(0));
    expect(metrics.maxBlockGap, Duration.zero);
    metrics
      ..recordBlock(ms(50))
      ..recordBlock(ms(210))
      ..recordBlock(ms(220));
    expect(metrics.maxBlockGap, ms(160));
  });

  test('reports the 95th percentile in any order', () {
    for (var i = 100; i >= 1; i--) {
      metrics.recordAnalysis(ms(i));
    }
    expect(metrics.analysisP95, ms(95));
  });

  test('rounds the percentile position up', () {
    metrics.recordAnalysis(ms(7));
    expect(metrics.analysisP95, ms(7));
    metrics.recordAnalysis(ms(9));
    expect(metrics.analysisP95, ms(9));
  });

  test('counts each reading timestamp once', () {
    read(0);
    expect(metrics.readingsPerSecond, 0);
    read(0);
    expect(metrics.readingsPerSecond, 0);
    for (var timestamp = 50; timestamp <= 1000; timestamp += 50) {
      read(timestamp);
      read(timestamp);
    }
    expect(metrics.readingsPerSecond, closeTo(20, 1e-9));
  });

  test('starts empty and reset clears everything', () {
    void expectEmpty() {
      expect(metrics.maxBlockGap, Duration.zero);
      expect(metrics.analysisP95, Duration.zero);
      expect(metrics.readingsPerSecond, 0);
    }

    expectEmpty();
    metrics
      ..recordBlock(ms(0))
      ..recordBlock(ms(100))
      ..recordAnalysis(ms(5));
    read(0);
    read(50);
    metrics.reset();
    expectEmpty();

    // The time before a reset must not count as a gap.
    metrics.recordBlock(ms(5000));
    read(5000);
    expect(metrics.maxBlockGap, Duration.zero);
    expect(metrics.readingsPerSecond, 0);
  });
}
