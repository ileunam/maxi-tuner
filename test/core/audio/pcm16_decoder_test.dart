import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/audio/pcm16_decoder.dart';

void main() {
  test('decodes little-endian extremes', () {
    final out = Pcm16Decoder().add(
      Uint8List.fromList([0x00, 0x80, 0xff, 0x7f, 0x00, 0x00]),
      channels: 1,
    );
    expect(out, [-1.0, 32767 / 32768, 0.0]);
  });

  test('joins samples split at any byte', () {
    final bytes = Uint8List.fromList([0x00, 0x40, 0x00, 0xc0, 0x00, 0x20]);
    for (final size in [1, 2, 3, 5]) {
      final decoder = Pcm16Decoder();
      final out = <double>[];
      for (var i = 0; i < bytes.length; i += size) {
        out.addAll(
          decoder.add(
            Uint8List.sublistView(bytes, i, min(i + size, bytes.length)),
            channels: 1,
          ),
        );
      }
      expect(out, [0.5, -0.5, 0.25], reason: 'size $size');
    }
  });

  test('averages the channels of each frame', () {
    final decoder = Pcm16Decoder();
    expect(
      decoder.add(Uint8List.fromList([0x00, 0x40, 0x00]), channels: 2),
      isEmpty,
    );
    expect(decoder.add(Uint8List.fromList([0x00]), channels: 2), [0.25]);
  });

  test('reset and channel changes drop partial frames', () {
    final decoder = Pcm16Decoder();
    decoder.add(Uint8List.fromList([0x7f]), channels: 1);
    decoder.reset();
    expect(decoder.add(Uint8List.fromList([0x00, 0x40]), channels: 1), [0.5]);

    decoder.add(Uint8List.fromList([0x7f]), channels: 1);
    expect(
      decoder.add(
        Uint8List.fromList([0x00, 0x40, 0x00, 0x40]),
        channels: 2,
      ),
      [0.5],
    );
  });
}
