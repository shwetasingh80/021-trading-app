import 'package:flutter/material.dart';

/// Clean financial UI theme designed for dense market data readability.
class AppTheme {
  const AppTheme._();

  static const Color background = Color(0xFFF6F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF0F3FA);
  static const Color border = Color(0xFFE2E6F0);

  static const Color ink = Color(0xFF101828);
  static const Color inkSecondary = Color(0xFF475467);
  static const Color inkMuted = Color(0xFF667085);

  static const Color brand = Color(0xFF175CD3);
  static const Color brandSoft = Color(0xFFEFF4FF);

  static const Color gain = Color(0xFF067647);
  static const Color gainSoft = Color(0xFFECFDF3);
  static const Color gainFlash = Color(0xFFABEFC6);

  static const Color loss = Color(0xFFB42318);
  static const Color lossSoft = Color(0xFFFEF3F2);
  static const Color lossFlash = Color(0xFFFECDCA);

  static const Color warning = Color(0xFFB54708);
  static const Color warningSoft = Color(0xFFFFFAEB);

  /// Enforces fixed-width numerals so live price ticks never cause layout jitter.
  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: brand,
          primary: brand,
          surface: surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: surface,
          foregroundColor: ink,
          elevation: 0,
          scrolledUnderElevation: 1,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: border),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: border,
          thickness: 1,
          space: 1,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surface,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: brand, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: loss, width: 1.5),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: loss, width: 1.5),
          ),
        ),
      );
}
