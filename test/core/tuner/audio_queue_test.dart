import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/audio/audio_source.dart';
import 'package:maxi_tuner/core/tuner/audio_queue.dart';

AudioData block(int length, [int sampleRate = 44100]) =>
    AudioData(samples: Float64List(length), sampleRate: sampleRate);

void main() {
  late AudioQueue queue;
  setUp(() => queue = AudioQueue());

  test('drops oldest blocks above 250 ms', () {
    final blocks = [block(4410), block(4410), block(4410)];
    for (var i = 0; i < blocks.length; i++) {
      queue.add(blocks[i], Duration(milliseconds: i));
    }

    final second = queue.take()!;
    expect(second.data, same(blocks[1]));
    expect(second.arrivedAt, const Duration(milliseconds: 1));
    expect(second.discontinuity, isTrue);

    final third = queue.take()!;
    expect(third.data, same(blocks[2]));
    expect(third.arrivedAt, const Duration(milliseconds: 2));
    expect(third.discontinuity, isFalse);
    expect(queue.take(), isNull);
  });

  test('keeps exactly 250 ms, even with different sample rates', () {
    queue
      ..add(block(6615), Duration.zero) // 150 ms
      ..add(block(4800, 48000), Duration.zero); // 100 ms
    expect(queue.take()!.discontinuity, isFalse);
    expect(queue.take(), isNotNull);
  });

  test('counts only blocks still in the queue', () {
    for (var i = 0; i < 10; i++) {
      queue.add(block(8820), Duration.zero); // 200 ms
      expect(queue.take()!.discontinuity, isFalse);
    }
  });

  test('keeps a single oversized block', () {
    queue.add(block(22050), Duration.zero);
    expect(queue.take()!.discontinuity, isFalse);
  });

  test('clear forgets blocks and discontinuity', () {
    for (var i = 0; i < 3; i++) {
      queue.add(block(4410), Duration.zero);
    }
    queue.clear();
    expect(queue.take(), isNull);

    queue
      ..add(block(4410), Duration.zero)
      ..add(block(4410), Duration.zero);
    expect(queue.take()!.discontinuity, isFalse);
    expect(queue.take(), isNotNull);
  });
}
