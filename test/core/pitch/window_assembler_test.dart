import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/pitch/window_assembler.dart';

void main() {
  test('overlaps windows regardless of block size', () {
    final input = Float64List.fromList(
      List.generate(8192, (i) => i.toDouble()),
    );
    for (final block in [1, 777, 2048, 8192]) {
      final assembler = WindowAssembler();
      final windows = <AudioWindow>[];
      for (var i = 0; i < input.length; i += block) {
        windows.addAll(
          assembler.add(
            Float64List.sublistView(input, i, min(i + block, input.length)),
            44100,
          ),
        );
      }
      expect(windows.map((w) => w.samples.first), [
        0,
        2048,
        4096,
      ], reason: '$block');
      expect(windows.map((w) => w.samples.length), everyElement(4096));
      // Later input must not overwrite earlier windows.
      expect(windows.first.samples.last, 4095);
    }
  });

  test('keeps window duration and never mixes sample rates', () {
    final assembler = WindowAssembler();
    expect(assembler.add(Float64List(4000), 44100), isEmpty);
    expect(assembler.add(Float64List(4457), 48000), isEmpty);
    final windows = assembler.add(Float64List(1), 48000);
    expect(windows.single.samples.length, 4458);
    expect(windows.single.sampleRate, 48000);
    assembler.reset();
    expect(assembler.add(Float64List(4457), 48000), isEmpty);
  });
}
