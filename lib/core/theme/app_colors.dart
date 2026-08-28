import 'package:flutter/material.dart';

/// Ritma'nın sakin, düşük doygunluklu renk sistemi.
///
/// Boş/aktivitesiz günler nötr yüzey renkleriyle gösterilir. Uyarı paleti,
/// ritim ve devamlılık görsellerinde kullanılmaz.
abstract final class AppColors {
  static const Color teal = Color(0xFF4E8D8A);
  static const Color tealLight = Color(0xFF7FB5A6);
  static const Color tealSoft = Color(0xFFB9D5CD);
  static const Color tealMist = Color(0xFFDCEAE6);

  static const Color softBlue = Color(0xFF8FAFBF);
  static const Color sky = Color(0xFFA9C7DB);
  static const Color melon = Color(0xFFF2BCA6);
  static const Color peach = Color(0xFFF6D3C1);
  static const Color sand = Color(0xFFD9C7A7);
  static const Color sage = Color(0xFFA8B89A);
  static const Color lavender = Color(0xFFA9A6C9);
  static const Color stone = Color(0xFF9AA7AE);

  static const Color lightBackground = Color(0xFFF6F4EF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFEFEDE7);
  static const Color lightTextPrimary = Color(0xFF2E3A38);
  static const Color lightTextSecondary = Color(0xFF6B7A77);
  static const Color lightOutline = Color(0xFFD8DDD9);

  static const Color darkBackground = Color(0xFF101715);
  static const Color darkSurface = Color(0xFF1A2321);
  static const Color darkSurfaceMuted = Color(0xFF25302D);
  static const Color darkTextPrimary = Color(0xFFE4EBE8);
  static const Color darkTextSecondary = Color(0xFF93A5A0);
  static const Color darkOutline = Color(0xFF3A4844);

  static const Color error = Color(0xFF9D6F6B);

  static const List<Color> lightHeatScale = <Color>[
    lightSurfaceMuted,
    tealMist,
    tealSoft,
    tealLight,
    teal,
  ];

  static const List<Color> darkHeatScale = <Color>[
    darkSurfaceMuted,
    Color(0xFF29423D),
    Color(0xFF356158),
    Color(0xFF447B73),
    Color(0xFF62A39B),
  ];

  static List<Color> heatScale(Brightness brightness) =>
      brightness == Brightness.dark ? darkHeatScale : lightHeatScale;
}
