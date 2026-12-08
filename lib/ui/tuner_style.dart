import 'package:flutter/painting.dart';

/// Fixed colors, also used when the phone has a dark theme.
abstract final class TunerColors {
  static const Color background = Color(0xFFF4ECDF);
  static const Color ink = Color(0xFF3B2A1F);
  static const Color onInk = Color(0xFFFFFFFF);
  static const Color needle = Color(0xFFC2452D);
  static const Color zone = Color(0xFFE3D4BE);
  static const Color zoneInTune = Color(0xFF2F8A56);

  /// Maxi's coat.
  static const Color fur = Color(0xFFF7F3EC);
}

/// Fredoka is a variable font, so the weight is also set as a variation.
/// It has no ♯ (U+266F): the note label draws it as a path.
TextStyle fredoka(
  double size, {
  bool bold = false,
  Color color = TunerColors.ink,
}) {
  final weight = bold ? FontWeight.w600 : FontWeight.w400;
  return TextStyle(
    fontFamily: 'Fredoka',
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    // Fredoka is wide: the theme's extra spacing would wrap the notice titles.
    letterSpacing: 0,
    color: color,
  );
}
