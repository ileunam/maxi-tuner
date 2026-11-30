import 'dart:math';
import 'dart:typed_data';

class AudioWindow {
  const AudioWindow({required this.samples, required this.sampleRate});

  final Float64List samples;
  final int sampleRate;
}

/// Turns audio blocks of any size into overlapping windows.
///
/// Windows last about 93 ms and start every 46 ms at any sample rate.
class WindowAssembler {
  Float64List _buffer = Float64List(0);
  int _length = 0;
  int _hop = 0;
  int? _sampleRate;

  /// Returns the windows completed by [samples]. Each one is its own copy.
  ///
  /// Buffered audio is discarded when the sample rate changes.
  List<AudioWindow> add(Float64List samples, int sampleRate) {
    if (sampleRate != _sampleRate) {
      _sampleRate = sampleRate;
      _buffer = Float64List(_scaled(4096, sampleRate));
      _hop = _scaled(2048, sampleRate);
      _length = 0;
    }

    final windows = <AudioWindow>[];
    var offset = 0;
    while (offset < samples.length) {
      final count = min(_buffer.length - _length, samples.length - offset);
      _buffer.setRange(_length, _length + count, samples, offset);
      _length += count;
      offset += count;
      if (_length == _buffer.length) {
        windows.add(
          AudioWindow(
            samples: Float64List.fromList(_buffer),
            sampleRate: sampleRate,
          ),
        );
        _length -= _hop;
        _buffer.setRange(0, _length, _buffer, _hop);
      }
    }
    return windows;
  }

  void reset() => _length = 0;

  static int _scaled(int samplesAt44100, int sampleRate) =>
      (samplesAt44100 * sampleRate / 44100).round();
}
