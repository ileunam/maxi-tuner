import 'dart:typed_data';

/// Converts little-endian PCM16 blocks of any size to mono samples.
class Pcm16Decoder {
  static const int _bytesPerSample = 2;

  /// Bytes of an incomplete frame, kept for the next block.
  Uint8List _partial = Uint8List(0);
  int? _channels;

  /// Averages the channels of each frame. Changing [channels] discards any
  /// incomplete frame.
  Float64List add(Uint8List bytes, {required int channels}) {
    if (channels != _channels) {
      _channels = channels;
      reset();
    }

    final input = _partial.isEmpty
        ? bytes
        : (BytesBuilder(copy: false)
                ..add(_partial)
                ..add(bytes))
              .takeBytes();
    final frameSize = channels * _bytesPerSample;
    final frames = input.length ~/ frameSize;
    final data = ByteData.sublistView(input);
    final samples = Float64List(frames);

    for (var frame = 0; frame < frames; frame++) {
      var sum = 0;
      for (var channel = 0; channel < channels; channel++) {
        sum += data.getInt16(
          frame * frameSize + channel * _bytesPerSample,
          Endian.little,
        );
      }
      samples[frame] = sum / channels / 32768;
    }

    _partial = Uint8List.fromList(
      Uint8List.sublistView(input, frames * frameSize),
    );
    return samples;
  }

  void reset() => _partial = Uint8List(0);
}
