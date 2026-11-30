import 'package:flutter/foundation.dart';

sealed class TunerState {
  const TunerState();
}

/// Not listening yet. Also used while the app is in the background.
class TunerStarting extends TunerState {
  const TunerStarting();
}

class TunerPermissionRequired extends TunerState {
  const TunerPermissionRequired({required this.openSettings});

  /// Whether to offer the system settings instead of asking again.
  ///
  /// Also true when access is still denied after a retry, because Android
  /// does not always report that it will no longer ask.
  final bool openSettings;
}

class TunerListening extends TunerState {
  const TunerListening({this.reading, this.levelDbfs});

  /// Null when there is no reliable pitch.
  final TunerReading? reading;

  /// Null until the first level is measured.
  final double? levelDbfs;
}

/// The system paused the capture.
class TunerInterrupted extends TunerState {
  const TunerInterrupted();
}

class TunerError extends TunerState {
  const TunerError(this.reason);

  final TunerErrorReason reason;
}

enum TunerErrorReason { startFailed, streamFailed, streamEnded }

class TunerReading {
  const TunerReading({
    required this.frequencyHz,
    required this.midiNote,
    required this.cents,
    required this.confidence,
    required this.timestamp,
  });

  /// Stabilized frequency. [cents] is calculated from this value.
  final double frequencyHz;

  /// 69 is A4. The note name and octave come from this value.
  final int midiNote;

  /// Negative is flat and positive is sharp. Can reach ±60 near a note change.
  final double cents;

  /// Algorithm score from 0 to 1 for the last accepted window.
  /// This is not a probability.
  final double confidence;

  /// Monotonic time of the last accepted window.
  final Duration timestamp;
}

abstract interface class TunerController {
  ValueListenable<TunerState> get state;

  /// Requests microphone access if needed and starts listening.
  Future<void> start();

  /// Requests access again or restarts a failed or interrupted capture.
  Future<void> retry();

  Future<void> openSettings();

  /// Releases the microphone when the app goes to the background.
  Future<void> pause();

  /// Resumes when the app returns. Never requests access.
  Future<void> resume();

  Future<void> dispose();
}
