import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/tuner_semantics.dart';

void main() {
  test('describe la nota para TalkBack', () {
    String d(String n, int o, double c, bool t) =>
        readingDescription(name: n, octave: o, cents: c, inTune: t);
    expect(d('A', 2, 0, true), 'A2, afinada');
    expect(d('A', 2, -12, false), 'A2, nota baja');
    expect(d('A', 2, 12, false), 'A2, nota alta');
    expect(d('G#', 3, 12, false), 'G sostenido 3, nota alta');
    expect(d('G♯', 3, 0, true), 'G sostenido 3, afinada');
  });
}
