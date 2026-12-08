import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/needle_math.dart';
import 'package:maxi_tuner/ui/tuner_dial.dart';
import 'package:maxi_tuner/ui/tuner_style.dart';

Future<void> show(
  WidgetTester tester,
  double? cents, {
  bool inTune = false,
  bool dimmed = false,
  bool still = false,
}) {
  return tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 360,
            height: 560,
            child: TunerDial(cents: cents, inTune: inTune, dimmed: dimmed),
          ),
        ),
      ),
    ),
  );
}

TunerDialPainter painter(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(dialPaintKey)).painter!
        as TunerDialPainter;

extension on PaintPattern {
  /// The 21 marks of the scale, from -50 to +50 cents.
  void scaleLines() {
    for (var cents = -50; cents <= 50; cents += 5) {
      line(
        color: TunerColors.ink,
        strokeWidth: cents == 0 ? 5 : (cents % 25 == 0 ? 3 : 1.5),
      );
    }
  }
}

void main() {
  testWidgets('dibuja zona, marcas, aguja y eje en orden', (tester) async {
    await show(tester, 0);
    expect(
      find.byKey(dialPaintKey),
      paints
        ..path(color: TunerColors.zone)
        ..scaleLines()
        // The needle is drawn from the pivot, already rotated.
        ..line(
          p1: Offset.zero,
          p2: const Offset(256, 0),
          strokeWidth: 5,
          color: TunerColors.needle,
        )
        ..rrect(
          rrect: RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(256, 0), width: 20, height: 8),
            const Radius.circular(3),
          ),
          color: TunerColors.needle,
        )
        ..circle(x: 243, y: -5, radius: 5, color: TunerColors.needle)
        ..circle(x: 243, y: 5, radius: 5, color: TunerColors.needle)
        ..circle(x: 264, y: -5, radius: 5, color: TunerColors.needle)
        ..circle(x: 264, y: 5, radius: 5, color: TunerColors.needle)
        ..circle(x: 30, y: 330, radius: 17, color: TunerColors.ink),
    );
    expect(find.byKey(dialPaintKey), paintsExactlyCountTimes(#drawLine, 22));
  });

  testWidgets('la aguja en reposo es el hueso al 50 %', (tester) async {
    await show(tester, null);
    final resting = TunerColors.needle.withValues(alpha: 0.5);
    expect(
      find.byKey(dialPaintKey),
      paints
        ..scaleLines()
        ..line(p1: Offset.zero, p2: const Offset(256, 0), color: resting)
        ..rrect(color: resting)
        ..circle(radius: 5, color: resting),
    );
  });

  testWidgets('empieza en reposo, llega al destino y se detiene', (
    tester,
  ) async {
    await show(tester, null);
    expect(painter(tester).position.value, restPosition);
    expect(painter(tester).resting, isTrue);
    await show(tester, 60);
    expect(painter(tester).resting, isFalse);
    await tester.pumpAndSettle();
    expect(painter(tester).position.value, 50);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('no salta al reactivarse ni después de una pausa larga', (
    tester,
  ) async {
    await show(tester, -50);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await show(tester, 50);
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      painter(tester).position.value,
      closeTo(advanceNeedle(-50, 50, const Duration(milliseconds: 16)), 0.001),
    );
    final before = painter(tester).position.value;
    await tester.pump(const Duration(seconds: 5));
    expect(
      painter(tester).position.value,
      closeTo(
        advanceNeedle(before, 50, const Duration(milliseconds: 50)),
        0.001,
      ),
    );
  });

  testWidgets('cambia el color en 250 ms', (tester) async {
    await show(tester, 0);
    await tester.pumpAndSettle();
    await show(tester, 0, inTune: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 125));
    expect(painter(tester).zoneColor.value, isNot(TunerColors.zone));
    expect(painter(tester).zoneColor.value, isNot(TunerColors.zoneInTune));
    await tester.pump(const Duration(milliseconds: 126));
    expect(painter(tester).zoneColor.value, TunerColors.zoneInTune);
  });

  testWidgets('las lecturas seguidas no retrasan el cambio de color', (
    tester,
  ) async {
    await show(tester, 0);
    await tester.pumpAndSettle();
    await show(tester, 0, inTune: true);
    for (var frame = 1; frame <= 17; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (frame % 3 == 0) await show(tester, frame / 10, inTune: true);
    }
    expect(painter(tester).zoneColor.value, TunerColors.zoneInTune);
  });

  testWidgets(
    'con animaciones reducidas cambia al instante, incluso en movimiento',
    (tester) async {
      await show(tester, -50);
      await show(tester, 0, inTune: true);
      await tester.pump(const Duration(milliseconds: 16));
      await show(tester, 0, inTune: true, still: true);
      expect(painter(tester).position.value, 0);
      expect(painter(tester).zoneColor.value, TunerColors.zoneInTune);
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('se atenúa y se puede cerrar mientras se mueve', (tester) async {
    await show(tester, null, dimmed: true);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0.3);
    await show(tester, 50);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
