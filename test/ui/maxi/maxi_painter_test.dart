import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/maxi/maxi_painter.dart';
import 'package:maxi_tuner/ui/maxi/maxi_pose.dart';
import 'package:maxi_tuner/ui/tuner_style.dart';

Future<void> show(WidgetTester tester, {bool happyEyes = false}) {
  return tester.pumpWidget(
    Center(
      child: SizedBox(
        width: 360,
        height: 200,
        child: CustomPaint(
          key: const Key('maxi'),
          painter: MaxiPainter(
            frame: ValueNotifier(
              MaxiFrame(
                pose: MaxiPose.calm,
                tailDegrees: 0,
                hop: 0,
                happyEyes: happyEyes,
              ),
            ),
            scale: 1,
          ),
        ),
      ),
    ),
  );
}

bool sameColor(Object? paint, Color color) =>
    (paint! as Paint).color.toARGB32() == color.toARGB32();

/// The next drawOval with [color]; PaintPattern has no oval matcher.
PaintPatternPredicate oval(Color color) =>
    (method, arguments) =>
        method == #drawOval && sameColor(arguments[1], color);

/// The next drawCircle at ([x], [y]) with [radius] and [color], skipping the
/// other circles in between.
PaintPatternPredicate circle(double x, double y, double radius, Color color) =>
    (method, arguments) =>
        method == #drawCircle &&
        arguments[0] == Offset(x, y) &&
        arguments[1] == radius &&
        sameColor(arguments[2], color);

final Finder maxi = find.byKey(const Key('maxi'));

void main() {
  testWidgets('dibuja cola, cuerpo, cabeza y oreja en orden', (tester) async {
    await show(tester);
    expect(
      maxi,
      paints
        // Tail: stick, then the tuft's outline and coat.
        ..line(color: TunerColors.ink, strokeWidth: 5)
        ..circle(x: 9, y: 91, radius: 12.5, color: TunerColors.ink)
        ..circle(x: 9, y: 91, radius: 10, color: TunerColors.fur)
        // Body outline, then its coat.
        ..something(oval(TunerColors.ink))
        ..something(oval(TunerColors.fur))
        // Head, nose and, last, the ear's tip.
        ..something(circle(86, 60, 22.5, TunerColors.ink))
        ..something(circle(86, 60, 20, TunerColors.fur))
        ..something(circle(122, 60, 4.3, TunerColors.ink))
        ..something(circle(73, 88, 11.5, TunerColors.ink))
        ..something(circle(73, 88, 9, TunerColors.fur)),
    );
    expect(maxi, paintsExactlyCountTimes(#drawOval, 4));
  });

  testWidgets('ojos contentos solo cuando está contento', (tester) async {
    await show(tester);
    expect(maxi, paints..something(circle(92, 54, 2.9, TunerColors.ink)));
    expect(maxi, isNot(paints..path(color: TunerColors.ink)));

    await show(tester, happyEyes: true);
    expect(
      maxi,
      isNot(paints..something(circle(92, 54, 2.9, TunerColors.ink))),
    );
    expect(maxi, paints..path(color: TunerColors.ink));
  });

  test('ocupa su sitio en el panel', () {
    final bounds = maxiPanelBounds(1);
    // Includes the tail, head and hop at their widest.
    expect(bounds.left, greaterThanOrEqualTo(200));
    expect(bounds.right, lessThanOrEqualTo(355));
    expect(bounds.top, greaterThanOrEqualTo(20));
    expect(bounds.bottom, lessThanOrEqualTo(195));
    expect(maxiPanelBounds(0.5).left, bounds.left * 0.5);
  });
}
