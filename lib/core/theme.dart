import 'package:flutter/material.dart';

/// Minimal teal theme, built on the original app's colours.
class AppColors {
  AppColors._();
  static const teal = Color(0xFF00695C); // teal.shade800 — main colour
  static const tealSoft = Color(0xFFE0F2F1); // teal.shade50
  static const tealLight = Color(0xFF4DB6AC); // teal.shade300 (dark mode)
  static const correct = Color(0xFF2E7D5B);
  static const wrong = Color(0xFFC0473D);
  static const fading = Color(0xFFD99A2B);
}

class AppTheme {
  AppTheme._();

  static const uiFont = 'IBMPlexSansArabic';
  static const quranFont = 'AmiriQuran';

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.teal, brightness: b)
        .copyWith(
      primary: isDark ? AppColors.tealLight : AppColors.teal,
      onPrimary: isDark ? const Color(0xFF00201C) : Colors.white,
      primaryContainer: isDark ? const Color(0xFF12322E) : AppColors.tealSoft,
      onPrimaryContainer: isDark ? const Color(0xFFB2DFDB) : AppColors.teal,
      surface: isDark ? const Color(0xFF151D1C) : Colors.white,
      onSurface: isDark ? const Color(0xFFE3ECEA) : const Color(0xFF1B2826),
      onSurfaceVariant:
          isDark ? const Color(0xFF9DB0AD) : const Color(0xFF66807C),
      outlineVariant:
          isDark ? const Color(0xFF26322F) : const Color(0xFFE3EAE8),
    );
    final base = ThemeData(
        useMaterial3: true, colorScheme: scheme, fontFamily: AppTheme.uiFont);
    return base.copyWith(
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0E1413) : const Color(0xFFF4F7F6),
      textTheme: base.textTheme
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: const TextStyle(fontFamily: AppTheme.uiFont).copyWith(
            fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 68,
      ),
      dividerColor: scheme.outlineVariant,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontFamily: AppTheme.uiFont).copyWith(
              fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          side: BorderSide(color: scheme.outlineVariant),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontFamily: AppTheme.uiFont).copyWith(
              fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  /// Style for Quran text.
  static TextStyle quran(BuildContext context,
          {double size = 22, Color? color, double scale = 1}) =>
      TextStyle(
        fontFamily: quranFont,
        fontSize: size * scale,
        height: 2.1,
        color: color ?? Theme.of(context).colorScheme.onSurface,
      );
}
