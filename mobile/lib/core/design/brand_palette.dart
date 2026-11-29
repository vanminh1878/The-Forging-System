import 'package:flutter/material.dart';

import 'hvp_context.dart';

/// Colours of the brand moments (push banner, notification invite, app update): the black logo on a
/// chamfered yellow tile. Unlike the app chrome these keep the same yellow in both themes; only the
/// surfaces follow the theme.
@immutable
class BrandPalette {
  const BrandPalette._({
    required this.surface,
    required this.ink,
    required this.inkSoft,
    required this.tint,
    required this.outline,
    required this.onTint,
  });

  final Color surface;
  final Color ink;
  final Color inkSoft;

  /// Pale yellow behind icons and chips.
  final Color tint;
  final Color outline;
  final Color onTint;

  static const BrandPalette light = BrandPalette._(
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF14110A),
    inkSoft: Color(0xFF5D5648),
    tint: Color(0xFFFFF4D1),
    outline: Color(0xFFEFE3BF),
    onTint: Color(0xFF6E4D0B),
  );

  static const BrandPalette dark = BrandPalette._(
    surface: Color(0xFF16130D),
    ink: Color(0xFFFFF8E6),
    inkSoft: Color(0xFFD9CFB6),
    tint: Color(0xFF3A3118),
    outline: Color(0xFF4A3F22),
    onTint: Color(0xFFF7CF5C),
  );

  static BrandPalette of(BuildContext context) =>
      context.hvp.isDark ? dark : light;

  static const Color yellow = Color(0xFFF5C21B);

  /// Inside of the logo tile, and the ink of the logo on it.
  static const Color plate = Color(0xFFFFFBEC);
  static const Color logoInk = Color(0xFF14110A);

  /// Badge of a cancellation.
  static const Color alert = Color(0xFFC0302A);
  static const Color onAlert = Color(0xFFFFFFFF);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFFE27A), yellow, Color(0xFFC9930F)],
    stops: <double>[0, 0.45, 1],
  );
}
