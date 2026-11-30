import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/in_tune_tracker.dart';

void main() {
  late InTuneTracker t;
  setUp(() => t = InTuneTracker());

  for (final sign in [1, -1]) {
    test('entra en 5 y sale después de 7 (signo $sign)', () {
      bool at(double c) => t.update(midiNote: 45, cents: c * sign);
      expect([5.1, 5.0, 7.0, 7.1, 6.0].map(at).toList(), [
        false,
        true,
        true,
        false,
        false,
      ]);
    });
  }

  test('al cambiar de nota se aplica el límite de entrada', () {
    expect(t.update(midiNote: 45, cents: 0), isTrue);
    expect(t.update(midiNote: 46, cents: 6), isFalse);
    expect(t.update(midiNote: 47, cents: 5), isTrue);
  });

  test('después de reset se aplica el límite de entrada', () {
    t.update(midiNote: 45, cents: 0);
    t.reset();
    expect(t.update(midiNote: 45, cents: 6), isFalse);
  });
}
