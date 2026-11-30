import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/audio/audio_source.dart';
import 'package:maxi_tuner/core/pitch/yin_pitch_detector.dart';
import 'package:maxi_tuner/core/tuner/pitch_pipeline.dart';

import '../../support/signals.dart';

void main() {
  AudioData data(Float64List samples, [int sampleRate = 44100]) =>
      AudioData(samples: samples, sampleRate: sampleRate);

  /// Processes [samples] in blocks, with arrival times that match the audio.
  Future<void> feed(
    PitchPipeline pipeline,
    Float64List samples, {
    int blockSize = 777,
    void Function()? afterBlock,
  }) async {
    for (var i = 0; i < samples.length; i += blockSize) {
      final end = min(i + blockSize, samples.length);
      await pipeline.process(
        data(Float64List.sublistView(samples, i, end)),
        Duration(microseconds: end * 1000000 ~/ 44100),
      );
      afterBlock?.call();
    }
  }

  test('finds A2 from arbitrary blocks', () async {
    final pipeline = PitchPipeline();
    await feed(pipeline, tone(110, 44100, 44100));
    expect(pipeline.reading!.midiNote, 45);
    expect(pipeline.reading!.cents.abs(), lessThan(1));
    expect(pipeline.levelDbfs, isNotNull);
  });

  final rejected = {
    for (var seed = 1; seed <= 5; seed++)
      'noise with seed $seed': whiteNoise(seed, 44100),
    for (final hz in [40.0, 1500.0, 2000.0])
      'a $hz Hz tone': tone(hz, 44100, 44100),
  };
  for (final MapEntry(key: name, value: samples) in rejected.entries) {
    test('never shows a stable reading for $name', () async {
      final pipeline = PitchPipeline();
      await feed(
        pipeline,
        samples,
        afterBlock: () => expect(pipeline.reading, isNull),
      );
      expect(pipeline.levelDbfs, isNotNull);
    });
  }

  test('a discontinuity resets windows but keeps the reading', () async {
    final pipeline = PitchPipeline();
    await feed(pipeline, tone(110, 44100, 8192), blockSize: 2048);
    final reading = pipeline.reading;
    expect(reading, isNotNull);

    final analyzed = await pipeline.process(
      data(Float64List(2048)),
      reading!.timestamp,
      discontinuity: true,
    );
    expect(analyzed, isFalse);
    expect(pipeline.reading, same(reading));
  });

  test('a sample-rate change resets windows and reading', () async {
    final pipeline = PitchPipeline();
    await feed(pipeline, tone(110, 44100, 8192));
    final now = pipeline.reading!.timestamp;

    expect(
      await pipeline.process(data(Float64List(100), 48000), now),
      isFalse,
    );
    expect(pipeline.reading, isNull);
  });

  test('tick reports when the reading disappears', () async {
    final pipeline = PitchPipeline();
    await feed(pipeline, tone(110, 44100, 8192));
    final last = pipeline.reading!.timestamp;

    expect(pipeline.tick(last + const Duration(milliseconds: 299)), isFalse);
    expect(pipeline.tick(last + const Duration(milliseconds: 300)), isTrue);
    expect(pipeline.reading, isNull);
    expect(pipeline.tick(last + const Duration(seconds: 1)), isFalse);
  });

  test('an old reading expires before a late window is analyzed', () async {
    final pipeline = PitchPipeline();
    await feed(pipeline, tone(110, 44100, 8192));
    final late = pipeline.reading!.timestamp + const Duration(seconds: 1);

    final analyzed = await pipeline.process(
      data(tone(110, 44100, 4096)),
      late,
      discontinuity: true,
    );
    expect(analyzed, isTrue);
    expect(pipeline.reading, isNull); // One window is not enough.
  });

  group('with a controlled analyzer', () {
    late List<Completer<PitchAnalysis>> analyses;
    late PitchPipeline pipeline;
    const result = PitchAnalysis(
      levelDbfs: -20,
      estimate: PitchEstimate(frequencyHz: 110, confidence: 0.9),
    );

    setUp(() {
      analyses = [];
      pipeline = PitchPipeline(
        analyzer: (_) {
          analyses.add(Completer());
          return analyses.last.future;
        },
      );
    });

    test('reset discards an analysis in progress', () async {
      final processing = pipeline.process(
        data(Float64List(8192)),
        Duration.zero,
      );
      pipeline.reset();
      analyses.single.complete(result);

      expect(await processing, isFalse);
      expect(analyses, hasLength(1)); // The remaining windows are skipped.
      expect(pipeline.reading, isNull);
      expect(pipeline.levelDbfs, isNull);
    });

    test('can process again before a discarded analysis ends', () async {
      final old = pipeline.process(data(Float64List(4096)), Duration.zero);
      pipeline.reset();
      final current = pipeline.process(data(Float64List(4096)), Duration.zero);

      analyses[0].complete(result);
      expect(await old, isFalse);
      await expectLater(
        pipeline.process(data(Float64List(1)), Duration.zero),
        throwsStateError,
      );
      analyses[1].complete(result);
      expect(await current, isTrue);
      expect(pipeline.levelDbfs, -20);
    });

    test('recovers after an analysis fails', () async {
      final failed = pipeline.process(data(Float64List(4096)), Duration.zero);
      analyses.single.completeError(ArgumentError('analysis'));
      await expectLater(failed, throwsArgumentError);
      expect(
        await pipeline.process(data(Float64List(1)), Duration.zero),
        isFalse,
      );
    });
  });
}
