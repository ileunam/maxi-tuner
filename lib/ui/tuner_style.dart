import 'package:flutter/painting.dart';

/// Fixed colors, also used when the phone has a dark theme.
abstract final class TunerColors {
  static const Color background = Color(0xFFCFE0EA);
  static const Color ink = Color(0xFF172B52);
  static const Color onInk = Color(0xFFFFFFFF);
  static const Color needle = Color(0xFFB51246);
  static const Color zone = Color(0xFF9DBCCD);
  static const Color zoneInTune = Color(0xFF179579);
}

/// Cabin has no ♯ (U+266F). Draw it as a path instead.
TextStyle cabin(
  double size, {
  bool bold = false,
  Color color = TunerColors.ink,
}) => TextStyle(
  fontFamily: 'Cabin',
  fontSize: size,
  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
  color: color,
);
