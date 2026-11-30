import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio/audio_source.dart';
import 'audio_queue.dart';
import 'microphone_permission.dart';
import 'pitch_pipeline.dart';
import 'tuner_contract.dart';

/// Connects the microphone, permission and pitch detection to the UI.
///
/// Operations that start or stop the capture run one at a time, in order.
/// Each one checks the current state when it runs, because the app may have
/// moved to or from the background while it waited.
class TunerEngine implements TunerController {
  TunerEngine({
    required this._source,
    required this._permission,
    PitchPipeline? pipeline,
    Duration Function()? clock,
  }) : _pipeline = pipeline ?? PitchPipeline(),
       _clock = clock ?? _monotonicClock();

  static const Duration _tickInterval = Duration(milliseconds: 100);

  final AudioSource _source;
  final MicrophonePermission _permission;
  final PitchPipeline _pipeline;
  final Duration Function() _clock;

  final ValueNotifier<TunerState> _state = ValueNotifier(const TunerStarting());
  final AudioQueue _queue = AudioQueue();

  /// The last queued operation. It never completes with an error.
  Future<void> _operations = Future.value();
  Future<void>? _disposal;

  /// The current capture. Events and analyses from older ones are ignored.
  _Session? _session;

  /// Stays true if stopping fails, so that the next stop tries again.
  bool _sourceNeedsStop = false;
  bool _started = false;
  bool _foreground = true;

  bool get _disposed => _disposal != null;
  bool get _canCapture => _foreground && !_disposed;

  static Duration Function() _monotonicClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  @override
  ValueListenable<TunerState> get state => _state;

  @override
  Future<void> start() async {
    if (_disposed || _started) return;
    // In the background, resume() continues from here.
    _started = true;
    await _enqueue(() => _open(request: true));
  }

  @override
  Future<void> retry() async {
    if (_disposed || !_started) return;
    await _enqueue(() async {
      final session = _session;
      if (session != null && !session.interrupted) return;
      await _open(request: true, isRetry: true);
    });
  }

  @override
  Future<void> openSettings() async {
    if (_disposed) return;
    await _permission.openSettings();
  }

  @override
  Future<void> pause() async {
    if (_disposed) return;
    _foreground = false;
    await _enqueue(() async {
      if (_foreground) return; // The app already came back.
      if (_state.value is! TunerPermissionRequired) {
        _setState(const TunerStarting());
      }
      await _stopCapture();
    });
  }

  @override
  Future<void> resume() async {
    if (_disposed) return;
    _foreground = true;
    await _enqueue(() async {
      if (!_started || _session != null) return;
      await _open(request: false);
    });
  }

  @override
  Future<void> dispose() => _disposal ??= _operations.then((_) async {
    await _stopCapture();
    try {
      await _source.dispose();
    } catch (error, stackTrace) {
      _report(error, stackTrace, 'while releasing the audio source');
    }
    _state.dispose();
  });

  Future<void> _enqueue(Future<void> Function() operation) =>
      _operations = _operations.then((_) async {
        if (_disposed) return;
        try {
          await operation();
        } catch (error, stackTrace) {
          // Keep the queue working. Expected errors are handled before this.
          _report(error, stackTrace, 'during a tuner operation');
        }
      });

  /// Checks the permission and starts a new capture if possible.
  Future<void> _open({required bool request, bool isRetry = false}) async {
    if (!_canCapture) return;
    final previous = _state.value;

    MicrophonePermissionStatus status;
    try {
      status = await _permission.check();
      if (status != MicrophonePermissionStatus.granted && request) {
        if (!_canCapture) return;
        status = await _permission.request();
      }
    } catch (error, stackTrace) {
      if (_disposed) return;
      _report(error, stackTrace, 'while checking microphone permission');
      await _stopWith(const TunerError(TunerErrorReason.startFailed));
      return;
    }
    if (_disposed) return;

    if (status != MicrophonePermissionStatus.granted) {
      final wasMissing = previous is TunerPermissionRequired;
      await _stopWith(
        TunerPermissionRequired(
          openSettings:
              status == MicrophonePermissionStatus.permanentlyDenied ||
              (wasMissing && (isRetry || previous.openSettings)),
        ),
      );
      return;
    }
    if (_canCapture) await _startCapture();
  }

  Future<void> _startCapture() async {
    await _stopWith(const TunerStarting());
    if (!_canCapture) return;

    final Stream<AudioEvent> events;
    _sourceNeedsStop = true;
    try {
      events = await _source.start();
    } catch (error, stackTrace) {
      _report(error, stackTrace, 'while starting the microphone');
      await _stopWith(
        _canCapture
            ? const TunerError(TunerErrorReason.startFailed)
            : const TunerStarting(),
      );
      return;
    }
    if (!_canCapture) {
      await _stopCapture();
      return;
    }

    final session = _Session();
    _session = session;
    _setState(const TunerListening());
    session.ticker = Timer.periodic(_tickInterval, (_) => _tick(session));
    session.subscription = events.listen(
      (event) => _onEvent(session, event),
      onError: (Object error, StackTrace stackTrace) {
        _onFailure(
          session,
          TunerErrorReason.streamFailed,
          error,
          stackTrace,
        );
      },
      onDone: () => _onFailure(session, TunerErrorReason.streamEnded),
    );
  }

  /// Shows [state] immediately, then releases the microphone.
  Future<void> _stopWith(TunerState state) {
    final stopping = _stopCapture();
    _setState(state);
    return stopping;
  }

  /// Ignores the current capture from this point and releases the microphone.
  ///
  /// Never throws, so a failed stop cannot block later operations.
  Future<void> _stopCapture() async {
    final session = _session;
    _session = null;
    _queue.clear();
    _pipeline.reset();
    session?.ticker?.cancel();

    // Events stop right away. Releasing the microphone must not depend on
    // this future.
    if (session?.subscription case final subscription?) {
      unawaited(
        subscription.cancel().catchError((Object error, StackTrace stackTrace) {
          _report(error, stackTrace, 'while closing the audio stream');
        }),
      );
    }
    if (!_sourceNeedsStop) return;
    try {
      await _source.stop();
      _sourceNeedsStop = false;
    } catch (error, stackTrace) {
      _report(error, stackTrace, 'while stopping the microphone');
    }
  }

  void _onEvent(_Session session, AudioEvent event) {
    if (!_isCurrent(session)) return;
    switch (event) {
      case AudioData():
        if (session.interrupted) return;
        _queue.add(event, _clock());
        unawaited(_processQueue(session));
      case AudioInterrupted():
        session.interrupted = true;
        _queue.clear();
        _pipeline.reset();
        _setState(const TunerInterrupted());
      case AudioResumed():
        if (!session.interrupted) return;
        session.interrupted = false;
        _pipeline.reset();
        _setState(const TunerListening());
      case AudioFailed(:final error):
        _onFailure(session, TunerErrorReason.streamFailed, error);
    }
  }

  void _onFailure(
    _Session session,
    TunerErrorReason reason, [
    Object? error,
    StackTrace? stackTrace,
  ]) {
    // Only the first failure counts. A failed stream also closes.
    if (!_isCurrent(session) || session.failed) return;
    session.failed = true;
    if (error != null) _report(error, stackTrace, 'while listening');
    unawaited(
      _enqueue(() async {
        if (_isCurrent(session)) await _stopWith(TunerError(reason));
      }),
    );
  }

  Future<void> _processQueue(_Session session) async {
    if (session.processing) return;
    session.processing = true;
    try {
      while (_isCurrent(session)) {
        final next = _queue.take();
        if (next == null) return;
        final analyzed = await _pipeline.process(
          next.data,
          next.arrivedAt,
          discontinuity: next.discontinuity,
        );
        if (analyzed && _isCurrent(session)) _publishReading();
        // Let pending audio arrive, so the queue can drop it if it is late.
        await Future<void>.delayed(Duration.zero);
      }
    } catch (error, stackTrace) {
      _onFailure(session, TunerErrorReason.streamFailed, error, stackTrace);
    } finally {
      session.processing = false;
    }
  }

  void _tick(_Session session) {
    if (!_isCurrent(session)) return;
    _pipeline.tick(_clock());
    // A sample-rate change can also clear the reading, so compare both values
    // instead of relying only on the result of tick().
    final current = _state.value;
    if (current is TunerListening &&
        current.reading != null &&
        _pipeline.reading == null) {
      _publishReading();
    }
  }

  void _publishReading() {
    if (!_foreground) return;
    _setState(
      TunerListening(
        reading: _pipeline.reading,
        levelDbfs: _pipeline.levelDbfs,
      ),
    );
  }

  bool _isCurrent(_Session session) =>
      !_disposed && identical(session, _session);

  void _setState(TunerState state) {
    if (!_disposed) _state.value = state;
  }

  static void _report(Object error, StackTrace? stackTrace, String context) {
    debugPrint('Tuner error $context: $error');
    if (stackTrace != null) debugPrintStack(stackTrace: stackTrace);
  }
}

class _Session {
  StreamSubscription<AudioEvent>? subscription;
  Timer? ticker;
  bool interrupted = false;
  bool processing = false;
  bool failed = false;
}
