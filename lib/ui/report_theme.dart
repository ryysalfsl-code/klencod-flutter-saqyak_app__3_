import 'package:flutter/material.dart';

class SaqyakTheme {
  SaqyakTheme._();

  static const Color primaryDark = Color(0xFF01579B);
  static const Color primary = Color(0xFF0277BD);
  static const Color accentMint = Color(0xFF00838F);
  static const Color surfaceBg = Color(0xFFF4F8FB);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color borderColor = Color(0xFFD6E6F2);
  static const Color textPrimary = Color(0xFF0F2942);
  static const Color textMuted = Color(0xFF5A7184);
  static const Color success = Color(0xFF1B8A5A);
  static const Color warning = Color(0xFFEF6C00);

  static String formatLiters(num liters) => '${liters.toStringAsFixed(0)} لتر';

  static ThemeData buildTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: accentMint,
      surface: surfaceBg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surfaceBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderColor),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryDark,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
