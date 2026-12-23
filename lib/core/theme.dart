import 'package:flutter/material.dart';

/// The three looks the user can choose.
enum AppStyle { teal, mushaf, minimal }

/// Every colour the app uses. Screens read colours only from here, so a theme
/// is one place to change. One accent per theme; colour elsewhere only means
/// something (right, wrong, fading).
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color bg; // page background
  final Color surface; // cards
  final Color sunken; // quiet fills: prompt card, chips, inactive tracks
  final Color ink; // main text
  final Color muted; // secondary text
  final Color line; // hairlines and borders
  final Color accent; // the one brand colour
  final Color onAccent; // text on accent
  final Color accentSoft; // light accent fill (selected states)
  final Color good; // right answer
  final Color bad; // wrong answer, destructive
  final Color warn; // fading memory
  final Color quran; // verse text

  const Palette({
    required this.bg,
    required this.surface,
    required this.sunken,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.good,
    required this.bad,
    required this.warn,
    required this.quran,
  });

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  // ---- light palettes ----------------------------------------------------

  static const teal = Palette(
    bg: Color(0xFFF5F7F6),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFEEF2F1),
    ink: Color(0xFF16211F),
    muted: Color(0xFF6A7A77),
    line: Color(0xFFE3E9E7),
    accent: Color(0xFF0F6B5F),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFE2EEEB),
    good: Color(0xFF0F6B5F),
    bad: Color(0xFFB4483C),
    warn: Color(0xFFC08A2A),
    quran: Color(0xFF16211F),
  );

  static const mushaf = Palette(
    bg: Color(0xFFF3EBD7),
    surface: Color(0xFFFAF5E9),
    sunken: Color(0xFFEDE2C8),
    ink: Color(0xFF2A2117),
    muted: Color(0xFF7D6B55),
    line: Color(0xFFE1D3B5),
    accent: Color(0xFF7B5B22),
    onAccent: Color(0xFFFFFBF2),
    accentSoft: Color(0xFFEBDDBC),
    good: Color(0xFF5A7640),
    bad: Color(0xFFA9493A),
    warn: Color(0xFFB98325),
    quran: Color(0xFF1F1811),
  );

  static const minimal = Palette(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFF4F4F4),
    ink: Color(0xFF111111),
    muted: Color(0xFF6F6F6F),
    line: Color(0xFFEAEAEA),
    accent: Color(0xFF111111),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFF0F0F0),
    good: Color(0xFF237A52),
    bad: Color(0xFFC0392B),
    warn: Color(0xFFB7791F),
    quran: Color(0xFF111111),
  );

  // ---- dark palettes (one per style, same structure) ----------------------

  static Palette _dark(Color accent, Color onAccent, Color good) => Palette(
        bg: const Color(0xFF0F1312),
        surface: const Color(0xFF161B1A),
        sunken: const Color(0xFF1D2322),
        ink: const Color(0xFFE7ECEB),
        muted: const Color(0xFF94A19E),
        line: const Color(0xFF262D2C),
        accent: accent,
        onAccent: onAccent,
        accentSoft: Color.alphaBlend(accent.withAlpha(38), const Color(0xFF161B1A)),
        good: good,
        bad: const Color(0xFFE07B6E),
        warn: const Color(0xFFD9A84E),
        quran: const Color(0xFFEDEFEA),
      );

  static Palette forStyle(AppStyle style, Brightness b) {
    if (b == Brightness.dark) {
      return switch (style) {
        AppStyle.teal => _dark(const Color(0xFF5FB7A7), const Color(0xFF07211D),
            const Color(0xFF5FB7A7)),
        AppStyle.mushaf => _dark(const Color(0xFFD4B06A), const Color(0xFF241A09),
            const Color(0xFF9CBF7A)),
        AppStyle.minimal => _dark(const Color(0xFFF2F2F2), const Color(0xFF111111),
            const Color(0xFF6CC79A)),
      };
    }
    return switch (style) {
      AppStyle.teal => teal,
      AppStyle.mushaf => mushaf,
      AppStyle.minimal => minimal,
    };
  }

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(ThemeExtension<Palette>? other, double t) {
    if (other is! Palette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      sunken: l(sunken, other.sunken),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      line: l(line, other.line),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      good: l(good, other.good),
      bad: l(bad, other.bad),
      warn: l(warn, other.warn),
      quran: l(quran, other.quran),
    );
  }
}

/// Spacing, radii and sizes — the only values screens should use.
class Gap {
  Gap._();
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 20, xxl = 28;

  /// Side padding of every screen.
  static const double page = 20;

  /// Space kept free at the bottom for the floating navigation bar.
  static const double navClearance = 104;

  static const double radius = 16; // cards
  static const double radiusSmall = 12; // tiles, chips, buttons
  static const double buttonHeight = 52;
}

class AppTheme {
  AppTheme._();

  static const uiFont = 'IBMPlexSansArabic';
  static const quranFont = 'UthmanicHafs';

  static ThemeData build(AppStyle style, Brightness b) {
    final p = Palette.forStyle(style, b);
    final scheme = ColorScheme.fromSeed(seedColor: p.accent, brightness: b)
        .copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      primaryContainer: p.accentSoft,
      onPrimaryContainer: p.accent,
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.accent,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.muted,
      surfaceContainerHighest: p.sunken,
      outline: p.line,
      outlineVariant: p.line,
      error: p.bad,
    );
    final base = ThemeData(
        useMaterial3: true,
        brightness: b,
        colorScheme: scheme,
        fontFamily: uiFont);

    // One type scale for the whole app.
    final text = base.textTheme.copyWith(
      headlineMedium: TextStyle(
          fontSize: 28, height: 1.25, fontWeight: FontWeight.w700, color: p.ink),
      titleLarge: TextStyle(
          fontSize: 20, height: 1.3, fontWeight: FontWeight.w700, color: p.ink),
      titleMedium: TextStyle(
          fontSize: 16, height: 1.4, fontWeight: FontWeight.w600, color: p.ink),
      bodyLarge: TextStyle(fontSize: 15, height: 1.55, color: p.ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.55, color: p.ink),
      bodySmall: TextStyle(fontSize: 12.5, height: 1.45, color: p.muted),
      labelLarge: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w600, color: p.ink),
      labelMedium: TextStyle(
          fontSize: 12.5, fontWeight: FontWeight.w600, color: p.muted),
      labelSmall: TextStyle(
          fontSize: 11, fontWeight: FontWeight.w600, color: p.muted),
    );

    final shapeSmall =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusSmall));

    return base.copyWith(
      extensions: [p],
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      // Every style keeps IBM Plex Sans Arabic; without this the styles above
      // fall back to the phone's own Arabic font on Android.
      textTheme: text.apply(fontFamily: uiFont),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: uiFont),
      dividerColor: p.line,
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: p.ink,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          minimumSize: const Size.fromHeight(Gap.buttonHeight),
          shape: shapeSmall,
          elevation: 0,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          backgroundColor: p.sunken,
          side: BorderSide.none,
          minimumSize: const Size.fromHeight(Gap.buttonHeight),
          shape: shapeSmall,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.accent,
          shape: shapeSmall,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: p.surface,
          foregroundColor: p.muted,
          selectedBackgroundColor: p.accentSoft,
          selectedForegroundColor: p.accent,
          side: BorderSide(color: p.line),
          shape: shapeSmall,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.onAccent : p.surface),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accent : p.line),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.accent,
        inactiveTrackColor: p.line,
        thumbColor: p.accent,
        overlayColor: p.accent.withAlpha(30),
        trackHeight: 3,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
          color: p.accent, linearTrackColor: p.line, circularTrackColor: p.line),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.accentSoft,
        side: BorderSide(color: p.line),
        labelStyle: TextStyle(
            fontFamily: uiFont,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.ink),
        shape: shapeSmall,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.sunken,
        isDense: true,
        hintStyle: TextStyle(color: p.muted),
        prefixIconColor: p.muted,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Gap.radiusSmall),
            borderSide: BorderSide.none),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: p.line,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        contentTextStyle:
            TextStyle(fontFamily: uiFont, color: p.bg, fontSize: 14),
        shape: shapeSmall,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: EdgeInsets.zero,
        titleTextStyle: text.bodyLarge,
        subtitleTextStyle: text.bodySmall,
        iconColor: p.muted,
      ),
    );
  }

  /// Quran text in the King Fahd Complex Uthmanic Hafs font.
  static TextStyle quran(BuildContext context,
          {double size = 22, Color? color, double scale = 1}) =>
      TextStyle(
        fontFamily: quranFont,
        fontSize: size * scale,
        height: 1.9,
        color: color ?? Palette.of(context).quran,
      );
}
