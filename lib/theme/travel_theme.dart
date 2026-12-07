import 'package:flutter/material.dart';

/// Design tokens implementing `mobile/DESIGN.md` (Editorial Travel Handbook).
abstract final class TravelColors {
  static const canvas = Color(0xFFFAF9F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF2EFE9);
  static const border = Color(0xFFE5DFD5);

  static const primary = Color(0xFF1F3B2C);
  static const primarySoft = Color(0xFFE6EFE9);
  static const primaryText = Color(0xFF183124);

  static const ink = Color(0xFF1A221D);
  static const inkMuted = Color(0xFF5B655F);

  static const warningBg = Color(0xFFFEF4E4);
  static const warningBorder = Color(0xFFF3D9B1);
  static const warningInk = Color(0xFF8A4B08);
  static const danger = Color(0xFFB43C2E);

  static const transport = Color(0xFF2E5A88);
  static const dining = Color(0xFFB85C28);
  static const stay = Color(0xFF6E4B8A);
  static const attraction = primary;

  static const cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A1F3B2C),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static BoxDecoration cardDecoration({
    double radius = 16,
    Color color = surface,
    Color borderColor = border,
    bool elevated = true,
  }) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor),
    boxShadow: elevated ? cardShadow : null,
  );
}

ThemeData buildTravelTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: TravelColors.primary,
    primary: TravelColors.primary,
    surface: TravelColors.surface,
    error: TravelColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: TravelColors.canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: TravelColors.canvas,
      foregroundColor: TravelColors.primary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dividerTheme: const DividerThemeData(
      color: TravelColors.border,
      thickness: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: TravelColors.primary,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
