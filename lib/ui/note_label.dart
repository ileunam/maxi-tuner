import 'package:flutter/widgets.dart';

import 'tuner_style.dart';

const Key notePaintKey = Key('note-paint');

/// The note and its octave. Ignores the system text size because it is
/// already large.
class NoteLabel extends StatelessWidget {
  const NoteLabel({
    super.key,
    required this.name,
    required this.octave,
    required this.scale,
    this.maxContentWidth = 174,
  });

  /// A letter, optionally followed by `#` or `♯`.
  final String name;
  final int octave;
  final double scale;

  /// Room before Maxi, without the left margin and before [scale]. A wider
  /// note shrinks to fit.
  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      key: notePaintKey,
      size: Size.infinite,
      painter: NoteLabelPainter(
        letter: name[0],
        sharp: name.length > 1,
        octave: octave,
        scale: scale,
        maxContentWidth: maxContentWidth,
      ),
    );
  }
}

class NoteLabelPainter extends CustomPainter {
  const NoteLabelPainter({
    required this.letter,
    required this.sharp,
    required this.octave,
    required this.scale,
    this.maxContentWidth = double.infinity,
  });

  final String letter;
  final bool sharp;
  final int octave;
  final double scale;
  final double maxContentWidth;

  static const double _letterSize = 136;
  static const double _octaveSize = 52;
  static const Offset _origin = Offset(26, 148);
  static const double _gap = 4;

  static const double _sharpWidth = _letterSize * 0.46;
  static const double _sharpTop = -_letterSize * 0.71;
  static const double _sharpBottom = _letterSize * 0.09;

  /// Width without the left margin, after shrinking and [scale].
  double get contentWidth {
    final width = _naturalWidth();
    return width * _fit(width) * scale;
  }

  double _naturalWidth() {
    final letterText = _layout(letter, _letterSize);
    final octaveText = _layout('$octave', _octaveSize);
    final width = _octaveX(letterText.width) + octaveText.width;
    letterText.dispose();
    octaveText.dispose();
    return width;
  }

  double _fit(double width) =>
      width > maxContentWidth ? maxContentWidth / width : 1;

  static double _sharpX(double letterWidth) => letterWidth + _gap;

  double _octaveX(double letterWidth) =>
      letterWidth + _gap + (sharp ? _sharpWidth + _gap : 0);

  static TextPainter _layout(String text, double size) => TextPainter(
    text: TextSpan(text: text, style: fredoka(size, bold: true)),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final letterText = _layout(letter, _letterSize);
    final octaveText = _layout('$octave', _octaveSize);
    final fit = _fit(_octaveX(letterText.width) + octaveText.width);
    // From here on, (0, 0) is the start of the baseline, so shrinking keeps
    // the baseline in place.
    canvas
      ..save()
      ..scale(scale)
      ..translate(_origin.dx, _origin.dy)
      ..scale(fit);
    _paintOnBaseline(canvas, letterText, 0);
    if (sharp) {
      canvas.drawPath(
        _sharpPath().shift(Offset(_sharpX(letterText.width), 0)),
        Paint()..color = TunerColors.ink,
      );
    }
    _paintOnBaseline(canvas, octaveText, _octaveX(letterText.width));
    canvas.restore();
    letterText.dispose();
    octaveText.dispose();
  }

  static void _paintOnBaseline(Canvas canvas, TextPainter text, double x) {
    final ascent = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    text.paint(canvas, Offset(x, -ascent));
  }

  static Path _sharpPath() {
    const stem = _letterSize * 0.055;
    const bar = _letterSize * 0.09;
    const rise = _letterSize * 0.1;
    const height = _sharpBottom - _sharpTop;

    // All the shapes turn the same way, so their overlaps stay filled.
    final path = Path();
    // The right stem reaches the top and the left one reaches the bottom.
    for (final (center, top) in [
      (_sharpWidth * 0.32, _sharpTop + rise / 2),
      (_sharpWidth * 0.68, _sharpTop),
    ]) {
      path.addRect(
        Rect.fromLTWH(center - stem / 2, top, stem, height - rise / 2),
      );
    }
    for (final middle in [0.36, 0.64]) {
      final y = _sharpTop + height * middle;
      path.addPolygon([
        Offset(0, y + rise / 2 - bar / 2),
        Offset(_sharpWidth, y - rise / 2 - bar / 2),
        Offset(_sharpWidth, y - rise / 2 + bar / 2),
        Offset(0, y + rise / 2 + bar / 2),
      ], true);
    }
    return path;
  }

  @override
  bool shouldRepaint(NoteLabelPainter oldDelegate) =>
      letter != oldDelegate.letter ||
      sharp != oldDelegate.sharp ||
      octave != oldDelegate.octave ||
      scale != oldDelegate.scale ||
      maxContentWidth != oldDelegate.maxContentWidth;
}
