import 'dart:typed_data';

sealed class AudioEvent {
  const AudioEvent();
}

/// Mono samples between -1 and 1.
class AudioData extends AudioEvent {
  const AudioData({required this.samples, required this.sampleRate});

  final Float64List samples;

  /// Actual sample rate. It can change during a capture.
  final int sampleRate;
}

/// The system paused the capture.
class AudioInterrupted extends AudioEvent {
  const AudioInterrupted();
}

class AudioResumed extends AudioEvent {
  const AudioResumed();
}

/// The capture failed. No more events follow.
class AudioFailed extends AudioEvent {
  const AudioFailed({required this.error});

  final Object error;
}

abstract interface class AudioSource {
  /// Starts a capture and returns its single-subscription stream.
  ///
  /// Events are buffered until the stream has a listener. If it closes
  /// without a failure or a call to [stop], the capture ended on its own.
  Future<Stream<AudioEvent>> start();

  /// Releases the microphone. Can be called more than once.
  Future<void> stop();

  Future<void> dispose();
}
