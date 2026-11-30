import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/music/notes.dart';
import 'package:maxi_tuner/core/pitch/yin_pitch_detector.dart';
import 'package:maxi_tuner/core/tuner/reading_stabilizer.dart';

void main() {
  late ReadingStabilizer s;
  late int ms;

  void feed(double hz, [double confidence = 0.9]) {
    ms += 46;
    s.addEstimate(
      PitchEstimate(frequencyHz: hz, confidence: confidence),
      Duration(milliseconds: ms),
    );
  }

  double shifted(double hz, double cents) => hz * pow(2, cents / 1200);

  setUp(() {
    s = ReadingStabilizer();
    ms = 0;
  });

  test('needs two consecutive compatible windows', () {
    feed(110);
    expect(s.reading, isNull);
    s.addMiss(Duration(milliseconds: ms += 46));
    feed(110);
    expect(s.reading, isNull);
    feed(220);
    expect(s.reading, isNull);
    feed(220);
    expect(s.reading!.midiNote, 57);
  });

  test('uses the median of five and the latest accepted metadata', () {
    for (final hz in [109.0, 110.0, 111.0, 110.5, 109.5, 110.2]) {
      feed(hz, hz == 110.2 ? 0.95 : 0.9);
    }
    expect(s.reading!.frequencyHz, closeTo(110.2, 1e-9));
    expect(s.reading!.cents, closeTo(centsBetween(110.2, 110), 1e-9));
    expect(s.reading!.confidence, 0.95);
    expect(s.reading!.timestamp, Duration(milliseconds: ms));
  });

  test('averages the middle pair for an even number of values', () {
    feed(109);
    feed(110);
    expect(s.reading!.frequencyHz, closeTo(109.5, 1e-9));
  });

  test('ignores short octave jumps but accepts the third in a row', () {
    feed(110);
    feed(110);
    feed(220);
    feed(220);
    expect(s.reading!.midiNote, 45);
    feed(110); // Interrupts the note change.
    feed(220);
    feed(220);
    expect(s.reading!.midiNote, 45);
    feed(220);
    expect(s.reading!.midiNote, 57);
    expect(s.reading!.frequencyHz, closeTo(220, 1e-9));
  });

  test('a miss interrupts a note change', () {
    feed(110);
    feed(110);
    feed(220);
    feed(220);
    s.addMiss(Duration(milliseconds: ms += 46));
    feed(220);
    expect(s.reading!.midiNote, 45);
  });

  test('applies hysteresis near the note boundary', () {
    feed(440);
    feed(440);
    for (var i = 0; i < 5; i++) {
      feed(shifted(440, 58));
    }
    expect(s.reading!.midiNote, 69);
    expect(s.reading!.cents, closeTo(58, 0.01));
    for (var i = 0; i < 3; i++) {
      feed(shifted(440, 62));
    }
    expect(s.reading!.midiNote, 70);
    expect(s.reading!.cents, closeTo(-38, 0.01));
    for (var i = 0; i < 5; i++) {
      feed(shifted(440, 45));
    }
    expect(s.reading!.midiNote, 70);
  });

  test('incompatible estimates cannot keep an old reading', () {
    feed(110);
    feed(110); // Last accepted at 92 ms.
    for (final hz in [220.0, 330.0, 500.0, 220.0, 330.0, 500.0]) {
      feed(hz);
    }
    s.tick(const Duration(milliseconds: 391));
    expect(s.reading, isNotNull);
    s.tick(const Duration(milliseconds: 392));
    expect(s.reading, isNull);
    feed(110);
    expect(s.reading, isNull); // Confirmation starts over.
  });

  test('tick does not interrupt the first confirmation', () {
    feed(110);
    s.tick(const Duration(seconds: 5));
    feed(110);
    expect(s.reading!.midiNote, 45);
  });

  test('reset clears the reading and pending estimates', () {
    feed(110);
    feed(110);
    feed(220);
    s.reset();
    expect(s.reading, isNull);
    feed(220);
    expect(s.reading, isNull);
    feed(220);
    expect(s.reading!.midiNote, 57);
    expect(s.reading!.frequencyHz, closeTo(220, 1e-9));
  });
}
