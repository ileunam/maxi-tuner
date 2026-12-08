import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/maxi/maxi_icon_painter.dart';
import 'package:maxi_tuner/ui/tuner_style.dart';

bool sameColor(Object? paint, Color color) =>
    (paint! as Paint).color.toARGB32() == color.toARGB32();

Future<void> show(WidgetTester tester, {bool background = true}) {
  return tester.pumpWidget(
    Center(
      child: SizedBox(
        width: 108,
        height: 108,
        child: CustomPaint(
          key: const Key('icon'),
          painter: MaxiIconPainter(background: background),
        ),
      ),
    ),
  );
}

final Finder icon = find.byKey(const Key('icon'));

void main() {
  testWidgets('dibuja fondo, arco, guitarra y Maxi en orden', (tester) async {
    await show(tester);
    expect(
      icon,
      paints
        ..something(
          (m, a) => m == #drawRect && sameColor(a[1], TunerColors.background),
        )
        ..something(
          (m, a) =>
              m == #drawLine &&
              sameColor(a[2], TunerColors.needle) &&
              (a[2] as Paint).strokeWidth == 3,
        )
        ..something(
          (m, a) => m == #drawCircle && sameColor(a[2], guitarBodyColor),
        )
        // Happy eyes, the last part of the head before the ear.
        ..something(
          (m, a) => m == #drawPath && sameColor(a[1], TunerColors.ink),
        ),
    );
    // 13 marks on the arc and 3 strings.
    expect(icon, paintsExactlyCountTimes(#drawLine, 16));
  });

  testWidgets('sin fondo para el icono adaptable', (tester) async {
    await show(tester, background: false);
    expect(icon, paintsExactlyCountTimes(#drawRect, 0));
  });

  testWidgets('cabe en el área segura', (tester) async {
    // Draws the foreground at 1 px per unit and finds every painted pixel.
    final pixels = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      const MaxiIconPainter(background: false)
          .paint(Canvas(recorder), const Size(108, 108));
      final image = await recorder.endRecording().toImage(108, 108);
      final data = await image.toByteData();
      image.dispose();
      return data!;
    });
    // The arc may come closer to the edge than the rest: its marks sit on
    // radii 44 to 51 around (54, 64) in the design, scaled around the center.
    const scale = MaxiIconPainter.designScale;
    const arcCenter = Offset(54, 54 + 10 * scale);
    var farthest = 0.0;
    var farthestArc = 0.0;
    for (var y = 0; y < 108; y++) {
      for (var x = 0; x < 108; x++) {
        if (pixels!.getUint8((y * 108 + x) * 4 + 3) == 0) continue;
        final point = Offset(x + 0.5, y + 0.5);
        final distance = (point - const Offset(54, 54)).distance;
        final fromArc = (point - arcCenter).distance / scale;
        if (fromArc > 42.5 && fromArc < 53 && point.dy < arcCenter.dy) {
          farthestArc = math.max(farthestArc, distance);
        } else {
          farthest = math.max(farthest, distance);
        }
      }
    }
    // Launchers show a circle of radius 36 and keep 33 safe for every mask;
    // 1 px of antialiasing is allowed.
    expect(farthest, lessThanOrEqualTo(34));
    expect(farthest, greaterThan(20));
    expect(farthestArc, lessThanOrEqualTo(35.5));
  });
}
