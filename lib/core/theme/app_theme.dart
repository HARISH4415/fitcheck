import 'package:flutter/material.dart';

/// FITCHECK dark athletic color palette & Material 3 theme configuration.
class FitColors {
  FitColors._();

  static const Color bg = Color(0xFF090A0D);
  static const Color surface = Color(0xFF121419);
  static const Color surfaceElevated = Color(0xFF1A1D24);
  static const Color surfaceHighlight = Color(0xFF222631);
  static const Color border = Color(0xFF262A35);

  static const Color lime = Color(0xFFB8FF2C);
  static const Color limeDark = Color(0xFF8ED100);
  static const Color limeTint = Color(0x1AB8FF2C);

  static const Color emerald = Color(0xFF2EE59D);
  static const Color amber = Color(0xFFFFB020);
  static const Color coral = Color(0xFFFF5A6E);
  static const Color sky = Color(0xFF4DA6FF);

  static const Color textPrimary = Color(0xFFF5F7FA);
  static const Color textSecondary = Color(0xFF9AA2B1);
  static const Color textMuted = Color(0xFF656D7D);
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: FitColors.lime,
      onPrimary: Color(0xFF0A0D02),
      secondary: FitColors.emerald,
      onSecondary: Color(0xFF02140D),
      surface: FitColors.surface,
      onSurface: FitColors.textPrimary,
      error: FitColors.coral,
      onError: Colors.white,
      outline: FitColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: FitColors.bg,
      cardColor: FitColors.surface,
      dividerColor: FitColors.border,
      splashColor: FitColors.lime.withValues(alpha: 0.10),
      highlightColor: FitColors.lime.withValues(alpha: 0.06),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          color: FitColors.textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: FitColors.textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: FitColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: FitColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: FitColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: FitColors.textSecondary,
        ),
        labelLarge: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
          color: FitColors.textPrimary,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: FitColors.textSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: FitColors.bg,
        foregroundColor: FitColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: FitColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: FitColors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: FitColors.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        hintStyle: const TextStyle(color: FitColors.textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: FitColors.textSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FitColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FitColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: FitColors.lime, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: FitColors.lime,
          foregroundColor: const Color(0xFF0A0D02),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: FitColors.textPrimary,
          side: const BorderSide(color: FitColors.border),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: FitColors.surfaceHighlight,
        contentTextStyle: const TextStyle(color: FitColors.textPrimary, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: FitColors.border),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        side: const BorderSide(color: FitColors.textMuted, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return FitColors.lime;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(const Color(0xFF0A0D02)),
      ),
    );
  }
}

/// Tabular-numerals style helper for counters, weights, reps, and timers.
TextStyle tabularStyle(TextStyle base) {
  return base.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
