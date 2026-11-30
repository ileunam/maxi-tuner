import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/music/notes.dart';

void main() {
  test('maps notes, octaves and cents', () {
    expect(midiToFrequency(69), closeTo(440, 1e-9));
    expect(nearestMidi(108.5), 45);
    expect(centsBetween(108.5, midiToFrequency(45)), closeTo(-23.77, 0.01));
    expect(centsBetween(midiToFrequency(70), 440), closeTo(100, 1e-9));
    expect('${noteName(59)}${noteOctave(59)}', 'B3');
    expect('${noteName(60)}${noteOctave(60)}', 'C4');
    expect(noteName(70), 'A#');
    expect(nearestMidi(440 * pow(2, 49 / 1200).toDouble()), 69);
    expect(nearestMidi(440 * pow(2, 51 / 1200).toDouble()), 70);
  });
}
