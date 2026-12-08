import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/note_label.dart';
import 'package:maxi_tuner/ui/tuner_style.dart';

Future<NoteLabelPainter> show(
  WidgetTester tester,
  String name,
  int octave, {
  double scale = 1,
  double maxContentWidth = 174,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 360,
          height: 200,
          child: NoteLabel(
            name: name,
            octave: octave,
            scale: scale,
            maxContentWidth: maxContentWidth,
          ),
        ),
      ),
    ),
  );
  return tester.widget<CustomPaint>(find.byKey(notePaintKey)).painter!
      as NoteLabelPainter;
}

void main() {
  testWidgets('separa la letra, el sostenido y la octava', (tester) async {
    final a = await show(tester, 'A', 2);
    expect((a.letter, a.sharp, a.octave), ('A', false, 2));
    for (final name in ['G#', 'G♯']) {
      final g = await show(tester, name, 3);
      expect((g.letter, g.sharp, g.octave), ('G', true, 3));
    }
  });

  testWidgets('dibuja el sostenido como trazo, sin usar una fuente', (
    tester,
  ) async {
    await show(tester, 'A', 2);
    expect(find.byKey(notePaintKey), isNot(paints..path()));
    await show(tester, 'G#', 3);
    expect(find.byKey(notePaintKey), paints..path(color: TunerColors.ink));
  });

  testWidgets('todas las notas caben en el ancho', (tester) async {
    const names = [
      ...['C', 'C#', 'D', 'D#', 'E', 'F'],
      ...['F#', 'G', 'G#', 'A', 'A#', 'B'],
    ];
    for (final name in names) {
      for (final octave in [1, 2, 3, 4, 5, 6]) {
        expect(
          (await show(tester, name, octave)).contentWidth,
          lessThanOrEqualTo(308),
        );
      }
    }
  });

  testWidgets('reduce la nota si no cabe junto a Maxi', (tester) async {
    const scale = 320 / 360;
    final wide = await show(tester, 'G#', 3, scale: scale);
    final natural = await show(
      tester,
      'G#',
      3,
      scale: scale,
      maxContentWidth: double.infinity,
    );
    expect(natural.contentWidth, greaterThan(174 * scale));
    expect(wide.contentWidth, closeTo(174 * scale, 0.01));

    final a2 = await show(tester, 'A', 2);
    final a2Free = await show(tester, 'A', 2, maxContentWidth: double.infinity);
    expect(a2.contentWidth, a2Free.contentWidth);
  });
}
