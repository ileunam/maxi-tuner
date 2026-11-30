import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/audio/audio_source.dart';
import 'package:maxi_tuner/core/audio/record_audio_source.dart';
import 'package:record/record.dart';

class FakeRecorder implements AudioRecorder {
  final List<String> calls = [];
  final List<RecordConfig> configs = [];

  /// Replaced on every start.
  StreamController<Uint8List> audio = StreamController.broadcast(sync: true);

  late final StreamController<RecordState> states = StreamController.broadcast(
    sync: true,
    onListen: () => calls.add('listenStates'),
  );

  void Function(RecordConfig config)? onConfigChanged;
  void Function()? duringStart;
  Object? startError;
  Object? stopError;

  @override
  Future<void> setOnConfigChanged(
    void Function(RecordConfig config)? callback,
  ) async {
    calls.add('setOnConfigChanged');
    onConfigChanged = callback;
  }

  @override
  Stream<RecordState> onStateChanged() => states.stream;

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    calls.add('startStream');
    configs.add(config);
    if (startError case final error?) throw error;
    audio = StreamController.broadcast(sync: true);
    duringStart?.call();
    return audio.stream;
  }

  @override
  Future<String?> stop() async {
    calls.add('stop');
    if (stopError case final error?) throw error;
    return null;
  }

  @override
  Future<void> dispose() async => calls.add('dispose');

  int count(String call) => calls.where((c) => c == call).length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Built like the config that the platform reports: without `androidConfig`.
RecordConfig reported({int sampleRate = 48000, int numChannels = 2}) =>
    RecordConfig.fromMap({
      'encoder': 'pcm16bits',
      'sampleRate': sampleRate,
      'numChannels': numChannels,
      'device': null,
    });

final Uint8List half = Uint8List.fromList([0x00, 0x40]);
final Uint8List halfAndZero = Uint8List.fromList([0x00, 0x40, 0x00, 0x00]);

void main() {
  late FakeRecorder recorder;
  late RecordAudioSource source;

  setUp(() {
    recorder = FakeRecorder();
    source = RecordAudioSource(recorder: recorder);
  });

  /// Starts a capture and collects its events. Also records when it closes.
  Future<({List<AudioEvent> events, List<bool> done})> startAndListen() async {
    final events = <AudioEvent>[];
    final done = <bool>[];
    (await source.start()).listen(events.add, onDone: () => done.add(true));
    return (events: events, done: done);
  }

  test('requests the configured raw stream', () async {
    await source.start();

    final config = recorder.configs.single;
    expect(config.encoder, AudioEncoder.pcm16bits);
    expect(config.sampleRate, 44100);
    expect(config.numChannels, 1);
    expect(config.autoGain, isFalse);
    expect(config.echoCancel, isFalse);
    expect(config.noiseSuppress, isFalse);
    expect(config.androidConfig.useLegacy, isFalse);
    expect(config.androidConfig.manageBluetooth, isFalse);
    expect(config.androidConfig.audioSource, AndroidAudioSource.unprocessed);
    expect(config.audioInterruption, AudioInterruptionMode.pauseResume);
    expect(config.audioRouteChange, AudioRouteChangeMode.follow);
    expect(config.streamBufferSize, isNull);
    expect(recorder.calls, [
      'setOnConfigChanged',
      'listenStates',
      'startStream',
    ]);
  });

  test('uses the chosen Android source', () async {
    source = RecordAudioSource(
      recorder: recorder,
      androidSource: AndroidAudioSource.voiceRecognition,
    );
    expect(
      source.effectiveConfig.androidConfig.audioSource,
      AndroidAudioSource.voiceRecognition,
    );
    await source.start();
    expect(
      recorder.configs.single.androidConfig.audioSource,
      AndroidAudioSource.voiceRecognition,
    );
  });

  test('uses requested config when no callback fires', () async {
    final capture = await startAndListen();
    recorder.audio.add(half);
    await pumpEventQueue();

    final data = capture.events.single as AudioData;
    expect(data.sampleRate, 44100);
    expect(data.samples, [0.5]);
  });

  test('buffers events until the caller listens', () async {
    final stream = await source.start();
    recorder.audio.add(half);
    await pumpEventQueue();

    final events = <AudioEvent>[];
    stream.listen(events.add);
    await pumpEventQueue();
    expect((events.single as AudioData).samples, [0.5]);
  });

  test('uses config reported before startStream resolves', () async {
    recorder.duringStart = () => recorder.onConfigChanged!(reported());
    final capture = await startAndListen();
    recorder.audio.add(halfAndZero);
    await pumpEventQueue();

    final data = capture.events.single as AudioData;
    expect(data.sampleRate, 48000);
    expect(data.samples, [0.25]);
  });

  test('uses config changed during capture and drops partial bytes', () async {
    final capture = await startAndListen();
    recorder.audio.add(Uint8List.fromList([0x7f]));
    recorder.onConfigChanged!(reported());
    recorder.audio.add(halfAndZero);
    await pumpEventQueue();

    final data = capture.events.whereType<AudioData>().last;
    expect(data.sampleRate, 48000);
    expect(data.samples, [0.25]);
  });

  test('keeps the requested Android config in the effective config', () async {
    await source.start();
    recorder.onConfigChanged!(reported());

    expect(source.effectiveConfig.sampleRate, 48000);
    expect(source.effectiveConfig.numChannels, 2);
    expect(
      source.effectiveConfig.androidConfig.audioSource,
      AndroidAudioSource.unprocessed,
    );
    expect(source.effectiveConfig.androidConfig.manageBluetooth, isFalse);
  });

  test('maps pause and resume and drops partial bytes', () async {
    final capture = await startAndListen();
    recorder.states.add(RecordState.record);
    recorder.audio.add(Uint8List.fromList([0x7f]));
    recorder.states
      ..add(RecordState.pause)
      ..add(RecordState.pause)
      ..add(RecordState.record);
    recorder.audio.add(half);
    await pumpEventQueue();

    expect(capture.events.where((e) => e is! AudioData), [
      isA<AudioInterrupted>(),
      isA<AudioResumed>(),
    ]);
    expect(capture.events.whereType<AudioData>().last.samples, [0.5]);
  });

  for (final origin in ['audio', 'state']) {
    test('maps $origin stream errors to one failure', () async {
      final capture = await startAndListen();
      final error = StateError(origin);
      final controller = origin == 'audio' ? recorder.audio : recorder.states;
      controller
        ..addError(error)
        ..addError(StateError('later'));
      recorder.audio.add(half);
      await pumpEventQueue();

      expect((capture.events.single as AudioFailed).error, same(error));
    });
  }

  test('closes when the platform ends capture', () async {
    final capture = await startAndListen();
    await recorder.audio.close();
    await pumpEventQueue();

    expect(capture.events, isEmpty);
    expect(capture.done, [true]);
    await source.stop();
    expect(recorder.count('stop'), 1);
  });

  test('cleans up a failed start, even if cleanup fails', () async {
    final error = StateError('start');
    recorder
      ..startError = error
      ..stopError = StateError('stop');
    await expectLater(source.start(), throwsA(same(error)));
    expect(recorder.count('stop'), 1);
    expect(recorder.states.hasListener, isFalse);

    recorder
      ..startError = null
      ..stopError = null;
    final capture = await startAndListen();
    recorder.audio.add(half);
    await pumpEventQueue();
    expect((capture.events.single as AudioData).samples, [0.5]);
  });

  test('stop is idempotent and silences late data', () async {
    final capture = await startAndListen();
    final lateConfigCallback = recorder.onConfigChanged!;
    final oldAudio = recorder.audio;

    await source.stop();
    await source.stop();
    expect(recorder.count('stop'), 1);
    expect(oldAudio.hasListener, isFalse);
    expect(recorder.states.hasListener, isFalse);

    oldAudio.add(half);
    recorder.states.add(RecordState.pause);
    lateConfigCallback(reported());
    await pumpEventQueue();
    expect(capture.events, isEmpty);
    expect(capture.done, [true]);

    final second = await startAndListen();
    lateConfigCallback(reported());
    recorder.audio.add(half);
    await pumpEventQueue();
    expect(source.effectiveConfig.sampleRate, 44100);
    expect((second.events.single as AudioData).sampleRate, 44100);
  });

  test('a new capture goes back to the requested config', () async {
    await source.start();
    recorder.onConfigChanged!(reported());
    await source.stop();
    await source.start();
    expect(source.effectiveConfig.sampleRate, 44100);
    expect(source.effectiveConfig.numChannels, 1);
  });

  test('stop does not wait for a listener', () async {
    await source.start();
    await source.stop().timeout(const Duration(seconds: 1));
    expect(recorder.count('stop'), 1);
  });

  test('stop can be retried after it fails', () async {
    await source.start();
    recorder.stopError = StateError('stop');
    await expectLater(source.stop(), throwsStateError);
    recorder.stopError = null;
    await source.stop();
    await source.stop();
    expect(recorder.count('stop'), 2);
  });

  test('dispose releases the recorder once', () async {
    await source.start();
    await source.dispose();
    await source.dispose();
    expect(recorder.calls.skip(3), ['stop', 'dispose']);
  });

  test('dispose does not stop an idle recorder', () async {
    await source.dispose();
    expect(recorder.calls, ['dispose']);
  });

  test('dispose releases the recorder even if stop fails', () async {
    await source.start();
    recorder.stopError = StateError('stop');
    await expectLater(source.dispose(), throwsStateError);
    expect(recorder.calls.last, 'dispose');
  });
}
