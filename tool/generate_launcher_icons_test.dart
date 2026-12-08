// Generates the Android launcher icons from MaxiIconPainter.
//
// Not part of the test suite (it lives outside test/). Run it from the project
// root after changing the icon:
//
//   flutter test tool/generate_launcher_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/ui/maxi/maxi_icon_painter.dart';

const String _res = 'android/app/src/main/res';

/// Density folder and its scale from mdpi.
const Map<String, double> _densities = {
  'mdpi': 1,
  'hdpi': 1.5,
  'xhdpi': 2,
  'xxhdpi': 3,
  'xxxhdpi': 4,
};

Future<void> _write(String path, int size, void Function(Canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  await File(path).writeAsBytes(png!.buffer.asUint8List(), flush: true);
}

void main() {
  testWidgets('genera los iconos de Android', (tester) async {
    await tester.runAsync(() async {
      for (final MapEntry(key: density, value: scale) in _densities.entries) {
        final folder = '$_res/mipmap-$density';

        // Android 7 and 7.1: what a round mask shows of the adaptive icon,
        // that is, the central circle of radius 36, with transparent corners.
        final legacy = (48 * scale).round();
        await _write('$folder/ic_launcher.png', legacy, (canvas) {
          canvas
            ..scale(legacy / 72)
            ..translate(-18, -18)
            ..clipPath(
              Path()..addOval(
                Rect.fromCircle(center: const Offset(54, 54), radius: 36),
              ),
            );
          const MaxiIconPainter().paint(canvas, const Size(108, 108));
        });

        // Android 8 and later: the adaptive icon's foreground layer.
        final foreground = (108 * scale).round();
        await _write(
          '$folder/ic_launcher_foreground.png',
          foreground,
          (canvas) =>
              const MaxiIconPainter(background: false)
                  .paint(canvas, Size.square(foreground.toDouble())),
        );
      }
    });
  });
}
