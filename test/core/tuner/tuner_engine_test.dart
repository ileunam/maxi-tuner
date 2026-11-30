import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/audio/audio_source.dart';
import 'package:maxi_tuner/core/pitch/yin_pitch_detector.dart';
import 'package:maxi_tuner/core/tuner/microphone_permission.dart';
import 'package:maxi_tuner/core/tuner/pitch_pipeline.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';
import 'package:maxi_tuner/core/tuner/tuner_engine.dart';

import '../../support/signals.dart';

const granted = MicrophonePermissionStatus.granted;
const denied = MicrophonePermissionStatus.denied;
const permanentlyDenied = MicrophonePermissionStatus.permanentlyDenied;

class FakePermission implements MicrophonePermission {
  MicrophonePermissionStatus checkResult = granted;
  MicrophonePermissionStatus requestResult = granted;

  /// When set, `request()` waits for it.
  Completer<MicrophonePermissionStatus>? requestGate;
  Object? checkError;
  final List<String> calls = [];

  @override
  Future<MicrophonePermissionStatus> check() async {
    calls.add('check');
    if (checkError case final error?) throw error;
    return checkResult;
  }

  @override
  Future<MicrophonePermissionStatus> request() async {
    calls.add('request');
    return await requestGate?.future ?? requestResult;
  }

  @override
  Future<void> openSettings() async => calls.add('openSettings');

  int count(String call) => calls.where((c) => c == call).length;
}

class FakeAudioSource implements AudioSource {
  /// When set, `start()` waits for it.
  Completer<void>? startGate;
  Object? startError;
  Object? stopError;

  /// Replaced on every successful start.
  StreamController<AudioEvent> events = StreamController();
  int starts = 0;
  int stops = 0;
  int disposals = 0;
  int active = 0;
  int maxActive = 0;

  @override
  Future<Stream<AudioEvent>> start() async {
    starts++;
    await startGate?.future;
    if (startError case final error?) throw error;
    active++;
    if (active > maxActive) maxActive = active;
    events = StreamController();
    return events.stream;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (stopError case final error?) throw error;
    active = 0;
  }

  @override
  Future<void> dispose() async => disposals++;
}

class Harness {
  Harness(this.async, {WindowAnalyzer? analyzer}) {
    engine = TunerEngine(
      source: source,
      permission: permission,
      pipeline: PitchPipeline(analyzer: analyzer),
      clock: () => async.elapsed,
    );
    engine.state.addListener(() => states.add(engine.state.value));
  }

  final FakeAsync async;
  final source = FakeAudioSource();
  final permission = FakePermission();
  final List<TunerState> states = [];
  late final TunerEngine engine;

  TunerState get state => engine.state.value;
  TunerReading? get reading => (state as TunerListening).reading;

  /// Runs pending microtasks and zero-duration timers.
  void flush() => async.elapse(Duration.zero);

  void start() {
    unawaited(engine.start());
    flush();
  }

  void retry() {
    unawaited(engine.retry());
    flush();
  }

  void pause() {
    unawaited(engine.pause());
    flush();
  }

  void resume() {
    unawaited(engine.resume());
    flush();
  }

  void send(AudioEvent event) {
    source.events.add(event);
    flush();
  }

  void sendWindow() =>
      send(AudioData(samples: tone(110, 44100, 4096), sampleRate: 44100));

  /// Plays 110 Hz at the real speed, in 2048-sample blocks.
  void play({int blocks = 21}) {
    final samples = tone(110, 44100, blocks * 2048);
    for (var i = 0; i < blocks; i++) {
      async.elapse(const Duration(microseconds: 46440));
      send(
        AudioData(
          samples: Float64List.sublistView(
            samples,
            i * 2048,
            (i + 1) * 2048,
          ),
          sampleRate: 44100,
        ),
      );
    }
  }
}

Matcher permissionRequired({required bool openSettings}) =>
    isA<TunerPermissionRequired>().having(
      (s) => s.openSettings,
      'openSettings',
      openSettings,
    );

Matcher hasError(TunerErrorReason reason) =>
    isA<TunerError>().having((s) => s.reason, 'reason', reason);

final Matcher isSilent = isA<TunerListening>()
    .having((s) => s.reading, 'reading', isNull)
    .having((s) => s.levelDbfs, 'levelDbfs', isNull);

void main() {
  // Several tests cause errors on purpose, and the engine logs them.
  final originalDebugPrint = debugPrint;
  setUp(() => debugPrint = (message, {wrapWidth}) {});
  tearDown(() => debugPrint = originalDebugPrint);

  void engineTest(
    String name,
    void Function(Harness h) body, {
    WindowAnalyzer Function()? analyzer,
  }) {
    test(name, () {
      fakeAsync((async) {
        final h = Harness(async, analyzer: analyzer?.call());
        body(h);
        unawaited(h.engine.dispose());
        async.elapse(const Duration(seconds: 1));
        expect(h.source.active, 0);
        expect(h.source.disposals, 1);
        expect(async.pendingTimers, isEmpty);
      });
    });
  }

  group('permission', () {
    engineTest('is not requested when already granted', (h) {
      expect(h.state, isA<TunerStarting>());
      h.start();
      expect(h.permission.calls, ['check']);
      expect(h.state, isSilent);
      h.start();
      expect(h.permission.calls, ['check']);
      expect(h.source.starts, 1);
    });

    engineTest('is requested once when missing', (h) {
      h.permission.checkResult = denied;
      h.start();
      expect(h.permission.calls, ['check', 'request']);
      expect(h.state, isSilent);
    });

    for (final (status, openSettings) in [
      (denied, false),
      (permanentlyDenied, true),
    ]) {
      engineTest('maps a first result of ${status.name}', (h) {
        h.permission
          ..checkResult = denied
          ..requestResult = status;
        h.start();
        expect(h.state, permissionRequired(openSettings: openSettings));
        expect(h.source.starts, 0);
      });
    }

    engineTest('offers Settings after a second denial', (h) {
      h.permission
        ..checkResult = denied
        ..requestResult = denied;
      h.start();
      h.retry();
      expect(h.permission.count('request'), 2);
      expect(h.state, permissionRequired(openSettings: true));
    });

    engineTest('does not offer Settings on a first denial after an error', (
      h,
    ) {
      h.source.startError = StateError('start');
      h.start();
      h.permission
        ..checkResult = denied
        ..requestResult = denied;
      h.retry();
      expect(h.state, permissionRequired(openSettings: false));
    });

    engineTest('starts listening when granted on retry', (h) {
      h.permission
        ..checkResult = denied
        ..requestResult = denied;
      h.start();
      h.permission.requestResult = granted;
      h.retry();
      expect(h.state, isSilent);
    });

    engineTest('opens Settings once per call', (h) {
      unawaited(h.engine.openSettings());
      h.flush();
      expect(h.permission.calls, ['openSettings']);
    });

    engineTest('opens Settings while another operation is pending', (h) {
      h.source.startGate = Completer();
      h.start();
      unawaited(h.engine.openSettings());
      h.flush();
      expect(h.permission.calls.last, 'openSettings');
      h.source.startGate!.complete();
    });

    engineTest('plugin errors allow a retry', (h) {
      h.permission.checkError = StateError('plugin');
      h.start();
      expect(h.state, hasError(TunerErrorReason.startFailed));
      h.permission.checkError = null;
      h.retry();
      expect(h.state, isSilent);
    });

    engineTest('is only checked on resume', (h) {
      h.resume();
      expect(h.permission.calls, isEmpty);

      h.permission
        ..checkResult = denied
        ..requestResult = permanentlyDenied;
      h.start();
      h.pause();
      expect(h.state, permissionRequired(openSettings: true));
      h.resume();
      expect(h.state, permissionRequired(openSettings: true));

      h.permission.checkResult = granted;
      h.pause();
      h.resume();
      expect(h.state, isSilent);
      final checks = h.permission.count('check');
      h.resume(); // Already capturing.
      expect(h.permission.count('check'), checks);

      h.pause();
      h.permission.checkResult = denied;
      h.resume();
      expect(h.state, permissionRequired(openSettings: false));
      expect(h.permission.count('request'), 1);
      expect(h.source.active, 0);
    });

    engineTest('a missing permission on retry stops an interrupted capture', (
      h,
    ) {
      h.start();
      h.send(const AudioInterrupted());
      h.permission
        ..checkResult = denied
        ..requestResult = denied;
      h.retry();
      expect(h.state, permissionRequired(openSettings: false));
      expect(h.source.active, 0);
    });
  });

  group('readings', () {
    engineTest('are published and cleared when stale', (h) {
      h.start();
      h.play();
      expect(h.reading!.midiNote, 45);
      expect((h.state as TunerListening).levelDbfs, isNotNull);

      final elapsed = h.async.elapsed - h.reading!.timestamp;
      h.async.elapse(const Duration(milliseconds: 299) - elapsed);
      expect(h.reading, isNotNull);
      h.async.elapse(const Duration(milliseconds: 101));
      expect(h.reading, isNull);
    });

    engineTest('use the time when the block arrived', (h) {
      h.start();
      h.play();
      expect(h.reading!.timestamp, h.async.elapsed);
    });

    engineTest('are cleared after a sample-rate change without more audio', (
      h,
    ) {
      h.start();
      h.play();
      h.send(AudioData(samples: Float64List(100), sampleRate: 48000));
      h.async.elapse(const Duration(milliseconds: 100));
      expect(h.reading, isNull);
    });
  });

  group('interruption', () {
    engineTest('clears the reading, ignores audio and recovers', (h) {
      h.start();
      h.play();
      expect(h.reading, isNotNull);

      h.send(const AudioInterrupted());
      expect(h.state, isA<TunerInterrupted>());
      h.play();
      h.async.elapse(const Duration(seconds: 1));
      expect(h.state, isA<TunerInterrupted>());

      h.send(const AudioResumed());
      expect(h.state, isSilent);
      h.play();
      expect(h.reading!.midiNote, 45);
      expect(h.source.starts, 1);
    });

    engineTest('can be retried with a new capture', (h) {
      h.start();
      h.send(const AudioInterrupted());
      h.retry();
      expect(h.state, isSilent);
      expect((h.source.starts, h.source.active), (2, 1));
      expect(h.source.maxActive, 1);
    });

    engineTest('retry does nothing while capture works', (h) {
      h.retry(); // Before start().
      expect(h.permission.calls, isEmpty);
      h.start();
      h.retry();
      expect((h.source.starts, h.source.stops), (1, 0));
    });
  });

  group('failures', () {
    final failures = <TunerErrorReason, void Function(Harness h)>{
      TunerErrorReason.startFailed: (h) {
        h.source.startError = StateError('start');
        h.start();
        h.source.startError = null;
      },
      TunerErrorReason.streamFailed: (h) {
        h.start();
        h.source.events.add(AudioFailed(error: StateError('stream')));
        unawaited(h.source.events.close());
        h.flush();
      },
      TunerErrorReason.streamEnded: (h) {
        h.start();
        unawaited(h.source.events.close());
        h.flush();
      },
    };
    for (final MapEntry(key: reason, value: fail) in failures.entries) {
      for (final recovery in ['retry', 'resume']) {
        engineTest('${reason.name} recovers only through $recovery', (h) {
          fail(h);
          expect(h.state, hasError(reason));
          expect(h.source.stops, greaterThanOrEqualTo(1));
          expect(h.source.active, 0);

          h.async.elapse(const Duration(seconds: 10));
          expect(h.state, hasError(reason));
          expect(h.source.starts, 1);

          if (recovery == 'retry') {
            h.retry();
          } else {
            h.pause();
            expect(h.state, isA<TunerStarting>());
            h.resume();
          }
          expect(h.state, isSilent);
          expect(h.source.active, 1);
        });
      }
    }

    engineTest('unexpected stream errors are reported', (h) {
      h.start();
      h.source.events.addError(StateError('unexpected'));
      h.flush();
      expect(h.state, hasError(TunerErrorReason.streamFailed));
    });

    engineTest('a failed stop does not block later operations', (h) {
      h.start();
      h.source.stopError = StateError('stop');
      h.pause();
      expect(h.state, isA<TunerStarting>());
      expect(h.source.active, 1);

      h.source.stopError = null;
      h.pause(); // Tries to release the microphone again.
      expect(h.source.active, 0);
      h.resume();
      expect(h.state, isSilent);
      expect(h.source.maxActive, 1);
    });

    engineTest(
      'a failed analysis is reported',
      (h) {
        h.start();
        h.sendWindow();
        expect(h.state, hasError(TunerErrorReason.streamFailed));
        expect(h.source.active, 0);
      },
      analyzer: () =>
          (_) async => throw StateError('analysis'),
    );

    engineTest('events from an old capture are ignored', (h) {
      h.start();
      final old = h.source.events;
      h.send(const AudioInterrupted());
      h.retry();
      old.add(AudioFailed(error: StateError('old')));
      h.flush();
      expect(h.state, isSilent);
      expect(h.source.active, 1);
    });
  });

  group('background', () {
    engineTest('pause stops capture and clears the reading', (h) {
      h.start();
      h.play();
      h.pause();
      expect(h.state, isA<TunerStarting>());
      expect(h.source.active, 0);
      h.async.elapse(const Duration(seconds: 1));
      expect(h.state, isA<TunerStarting>());

      h.retry(); // Ignored in the background.
      expect(h.source.active, 0);
      h.resume();
      expect(h.state, isSilent);
    });

    engineTest('a start in the background waits for resume', (h) {
      h.pause();
      h.start();
      expect(h.permission.calls, isEmpty);
      h.permission.checkResult = denied;
      h.resume();
      expect(h.permission.calls, ['check']);
      expect(h.state, permissionRequired(openSettings: false));
    });

    engineTest('granting permission there does not start capture', (h) {
      h.permission
        ..checkResult = denied
        ..requestGate = Completer();
      h.start();
      h.pause();
      h.permission
        ..checkResult = granted
        ..requestGate!.complete(granted);
      h.flush();
      expect(h.source.starts, 0);
      expect(h.state, isA<TunerStarting>());

      h.resume();
      expect(h.source.starts, 1);
      expect(h.state, isSilent);
      expect(h.permission.count('request'), 1);
    });

    engineTest('pause during source.start leaves nothing active', (h) {
      h.source.startGate = Completer();
      h.start();
      h.pause();
      h.source.startGate!.complete();
      h.flush();
      expect(h.source.active, 0);
      expect(h.states.whereType<TunerListening>(), isEmpty);
      expect(h.state, isA<TunerStarting>());
    });

    engineTest('a quick return during source.start keeps one capture', (h) {
      h.source.startGate = Completer();
      h.start();
      h.pause();
      h.resume();
      h.source.startGate!.complete();
      h.flush();
      expect((h.source.active, h.source.maxActive), (1, 1));
      expect(h.state, isSilent);
    });

    late Completer<PitchAnalysis> analysis;
    engineTest(
      'a late analysis cannot overwrite pause',
      (h) {
        h.start();
        h.sendWindow();
        h.pause();
        analysis.complete(
          const PitchAnalysis(levelDbfs: -20, estimate: null),
        );
        h.flush();
        expect(h.state, isA<TunerStarting>());
      },
      analyzer: () {
        analysis = Completer();
        return (_) => analysis.future;
      },
    );

    engineTest('repeated calls never start two captures', (h) {
      h.start();
      for (var i = 0; i < 5; i++) {
        h.source.events.add(const AudioInterrupted());
        unawaited(h.engine.retry());
        unawaited(h.engine.pause());
        unawaited(h.engine.retry());
        unawaited(h.engine.resume());
        unawaited(h.engine.retry());
        if (i.isEven) h.flush();
      }
      h.flush();
      expect(h.source.maxActive, 1);
      expect(h.source.active, 1);

      h.pause();
      expect(h.source.active, 0);
    });
  });

  group('dispose', () {
    /// Disposes twice, runs [finish] and checks that nothing else happens.
    void disposeAndCheck(Harness h, void Function() finish) {
      h.states.clear();
      unawaited(h.engine.dispose());
      unawaited(h.engine.dispose());
      finish();
      h.flush();

      final calls = h.permission.calls.length;
      for (final call in [
        h.engine.start,
        h.engine.retry,
        h.engine.pause,
        h.engine.resume,
        h.engine.openSettings,
      ]) {
        unawaited(call());
      }
      h.async.elapse(const Duration(seconds: 1));
      expect(h.states, isEmpty);
      expect(h.permission.calls, hasLength(calls));
      expect((h.source.active, h.source.disposals), (0, 1));
    }

    engineTest('is safe during a permission request', (h) {
      h.permission
        ..checkResult = denied
        ..requestGate = Completer();
      h.start();
      disposeAndCheck(
        h,
        () => h.permission.requestGate!.complete(granted),
      );
      expect(h.source.starts, 0);
    });

    engineTest('is safe during source.start', (h) {
      h.source.startGate = Completer();
      h.start();
      disposeAndCheck(h, () => h.source.startGate!.complete());
    });

    late Completer<PitchAnalysis> analysis;
    engineTest(
      'is safe during an analysis',
      (h) {
        h.start();
        h.sendWindow();
        disposeAndCheck(
          h,
          () => analysis.completeError(StateError('late')),
        );
      },
      analyzer: () {
        analysis = Completer();
        return (_) => analysis.future;
      },
    );

    engineTest('is safe while listening and before start', (h) {
      disposeAndCheck(h, () {});
    });

    test('disposes the source even if stop fails', () {
      fakeAsync((async) {
        final h = Harness(async)..start();
        h.source.stopError = StateError('stop');
        unawaited(h.engine.dispose());
        h.flush();
        expect(h.source.disposals, 1);
        expect(async.pendingTimers, isEmpty);
      });
    });
  });
}
