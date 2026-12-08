import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/maxi/maxi_companion.dart';
import 'package:maxi_tuner/ui/maxi/maxi_painter.dart';
import 'package:maxi_tuner/ui/maxi/maxi_pose.dart';

Future<void> show(
  WidgetTester tester,
  MaxiMood mood, {
  double? cents,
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
            height: 200,
            child: MaxiCompanion(mood: mood, cents: cents, scale: 1),
          ),
        ),
      ),
    ),
  );
}

MaxiFrame frame(WidgetTester tester) =>
    (tester.widget<CustomPaint>(find.byKey(maxiPaintKey)).painter!
            as MaxiPainter)
        .frame
        .value;

/// Pumps 16 ms frames, like a 60 Hz screen, and returns every frame drawn.
Future<List<MaxiFrame>> advance(WidgetTester tester, int milliseconds) async {
  final frames = <MaxiFrame>[];
  for (var t = 0; t < milliseconds; t += 16) {
    await tester.pump(const Duration(milliseconds: 16));
    frames.add(frame(tester));
  }
  return frames;
}

void main() {
  testWidgets('pasa a contento, salta una vez y mueve la cola', (tester) async {
    await show(tester, MaxiMood.attentive, cents: -20);
    await advance(tester, 500);
    await show(tester, MaxiMood.happy, cents: 2);
    expect(frame(tester).happyEyes, isTrue);

    await advance(tester, 300);
    expect(frame(tester).hop, greaterThan(9));
    await advance(tester, 400);
    expect(frame(tester).hop, 0);

    await show(tester, MaxiMood.happy, cents: -3);
    final later = await advance(tester, 1000);
    expect(later.map((f) => f.hop), everyElement(0));
    expect(later.any((f) => f.tailDegrees > 5), isTrue);
    expect(later.any((f) => f.tailDegrees < -5), isTrue);
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('se detiene al salir de contento', (tester) async {
    await show(tester, MaxiMood.happy, cents: 0);
    await advance(tester, 1000);
    await show(tester, MaxiMood.calm);
    await advance(tester, 3000);
    expect(tester.hasRunningAnimations, isFalse);
    expect(frame(tester).pose, MaxiPose.calm);
    expect(frame(tester).tailDegrees, 0);
    expect(frame(tester).happyEyes, isFalse);
  });

  testWidgets('no gasta fotogramas quieto', (tester) async {
    await show(tester, MaxiMood.calm);
    expect(tester.hasRunningAnimations, isFalse);
    expect(frame(tester), MaxiFrame.calm);
  });

  testWidgets('animaciones reducidas', (tester) async {
    await show(tester, MaxiMood.attentive, cents: 10, still: true);
    expect(frame(tester).pose, targetPose(MaxiMood.attentive, cents: 10));
    await show(tester, MaxiMood.happy, cents: 0, still: true);
    expect(frame(tester).pose.earDegrees, -30);
    expect(frame(tester).tailDegrees, 0);
    expect(frame(tester).hop, 0);
    expect(tester.hasRunningAnimations, isFalse);

    // Turning them on and off again while the tail wags.
    await show(tester, MaxiMood.happy, cents: 0);
    await advance(tester, 700);
    await show(tester, MaxiMood.happy, cents: 0, still: true);
    expect(frame(tester).tailDegrees, 0);
    expect(frame(tester).hop, 0);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('se cierra mientras mueve la cola', (tester) async {
    await show(tester, MaxiMood.attentive, cents: 30);
    await show(tester, MaxiMood.happy, cents: 0);
    await advance(tester, 200);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('TalkBack lo ignora', (tester) async {
    await show(tester, MaxiMood.happy, cents: 0);
    expect(
      find.ancestor(
        of: find.byKey(maxiPaintKey),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });
}
