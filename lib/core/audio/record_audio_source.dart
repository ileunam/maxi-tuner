import 'dart:async';

import 'package:record/record.dart';

import 'audio_source.dart';
import 'pcm16_decoder.dart';

/// Captures raw microphone audio with the `record` package.
class RecordAudioSource implements AudioSource {
  RecordAudioSource({
    AudioRecorder? recorder,
    AndroidAudioSource androidSource = AndroidAudioSource.unprocessed,
  }) : this._(recorder ?? AudioRecorder(), _configFor(androidSource));

  RecordAudioSource._(this._recorder, this._requestedConfig)
    : _effectiveConfig = _requestedConfig;

  final AudioRecorder _recorder;
  final RecordConfig _requestedConfig;
  RecordConfig _effectiveConfig;
  _Capture? _capture;

  /// Stays true if stopping fails, so that [stop] can try again.
  bool _needsStop = false;
  bool _disposed = false;

  /// The requested config until the platform reports a change.
  RecordConfig get effectiveConfig => _effectiveConfig;

  static RecordConfig _configFor(AndroidAudioSource source) => RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: 44100,
    numChannels: 1,
    autoGain: false,
    echoCancel: false,
    noiseSuppress: false,
    androidConfig: AndroidRecordConfig(
      useLegacy: false,
      manageBluetooth: false,
      audioSource: source,
    ),
    audioInterruption: AudioInterruptionMode.pauseResume,
    audioRouteChange: AudioRouteChangeMode.follow,
  );

  @override
  Future<Stream<AudioEvent>> start() async {
    if (_disposed) throw StateError('The audio source is disposed.');
    await stop();

    final capture = _Capture();
    _capture = capture;
    _effectiveConfig = _requestedConfig;
    _needsStop = true;
    try {
      // The platform can report a config change before startStream completes.
      await _recorder.setOnConfigChanged(
        (config) => _onConfigChanged(capture, config),
      );
      capture.states = _recorder.onStateChanged().listen(
        (state) => _onState(capture, state),
        onError: (Object error) => _fail(capture, error),
      );
      final audio = await _recorder.startStream(_requestedConfig);
      // `record` drops audio without a listener, so subscribe right away.
      if (_isActive(capture)) {
        capture.audio = audio.listen(
          (bytes) {
            if (!_isActive(capture)) return;
            final samples = capture.decoder.add(
              bytes,
              channels: _effectiveConfig.numChannels,
            );
            if (samples.isEmpty) return;
            capture.events.add(
              AudioData(
                samples: samples,
                sampleRate: _effectiveConfig.sampleRate,
              ),
            );
          },
          onError: (Object error) => _fail(capture, error),
          onDone: () => capture.closeEvents(),
        );
      }
      return capture.events.stream;
    } catch (_) {
      try {
        await stop();
      } catch (_) {
        // Report the original error. The next stop() will try again.
      }
      rethrow;
    }
  }

  @override
  Future<void> stop() async {
    final capture = _capture;
    _capture = null;
    try {
      await capture?.close();
    } finally {
      if (_needsStop) {
        await _recorder.stop();
        _needsStop = false;
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await stop();
    } finally {
      await _recorder.dispose();
    }
  }

  bool _isActive(_Capture capture) =>
      identical(capture, _capture) && !capture.events.isClosed;

  void _onConfigChanged(_Capture capture, RecordConfig config) {
    if (!_isActive(capture)) return;
    // The reported config does not include the platform-specific settings.
    _effectiveConfig = config.copyWith(
      androidConfig: _requestedConfig.androidConfig,
      iosConfig: _requestedConfig.iosConfig,
    );
    capture.decoder.reset();
  }

  void _onState(_Capture capture, RecordState state) {
    if (!_isActive(capture)) return;
    switch (state) {
      case RecordState.pause when !capture.interrupted:
        capture.interrupted = true;
        capture.decoder.reset();
        capture.events.add(const AudioInterrupted());
      case RecordState.record when capture.interrupted:
        capture.interrupted = false;
        capture.events.add(const AudioResumed());
      case RecordState.pause || RecordState.record:
        break; // Repeated state, or the initial one.
      case RecordState.stop:
        break; // The audio stream closes when the capture ends.
    }
  }

  void _fail(_Capture capture, Object error) {
    if (!_isActive(capture)) return;
    capture.events.add(AudioFailed(error: error));
    capture.closeEvents();
  }
}

class _Capture {
  final StreamController<AudioEvent> events = StreamController();
  final Pcm16Decoder decoder = Pcm16Decoder();
  StreamSubscription<RecordState>? states;
  StreamSubscription<List<int>>? audio;
  bool interrupted = false;

  /// Does not wait, because the stream may never have a listener.
  void closeEvents() {
    if (!events.isClosed) unawaited(events.close());
  }

  Future<void> close() async {
    closeEvents();
    await Future.wait([?states?.cancel(), ?audio?.cancel()]);
  }
}
