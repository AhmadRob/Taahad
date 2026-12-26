import 'package:flutter/material.dart';

import '../widgets/diamond_slider.dart';

/// The three looks the user can choose.
enum AppStyle { teal, mushaf, minimal }

/// Every colour the app uses. Screens read colours only from here, so a theme
/// is one place to change. From the brand guide: green for the overlap,
/// titles and covers, teal for links, two lighter diamonds, mist for quiet
/// surfaces. Gold is kept for a finished juz or khatma only ([gold]).
@immutable
class Palette extends ThemeExtension<Palette> {
  final Color bg; // page background
  final Color surface; // cards
  final Color sunken; // quiet fills: chips, inactive tracks
  final Color ink; // main text
  final Color headline; // titles
  final Color muted; // secondary text
  final Color line; // hairlines and borders
  final Color accent; // links, icons, progress
  final Color onAccent; // text on accent
  final Color accentSoft; // mist: selected states
  final Color action; // the main button
  final Color onAction; // text on the main button
  final Color deep; // dark green cards and covers
  final Color onDeep; // text on them
  final Color linkA; // first diamond
  final Color linkB; // second diamond
  final Color overlap; // where they meet
  final Color linkOff; // a diamond still to come
  final Color overlapOff; // where those meet
  final Color strong; // memory: mastered
  final Color onStrong;
  final Color steady; // memory: steady
  final Color onSteady;
  final Color weak; // memory: needs revision
  final Color onWeak;
  final Color good; // right answer
  final Color bad; // wrong answer, destructive
  final Color warn; // a verse just opened
  final Color quran; // verse text

  /// A finished juz or khatma, and nothing else.
  static const gold = Color(0xFFF2B73F);

  const Palette({
    required this.bg,
    required this.surface,
    required this.sunken,
    required this.ink,
    required this.headline,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.action,
    required this.onAction,
    required this.deep,
    required this.onDeep,
    required this.linkA,
    required this.linkB,
    required this.overlap,
    required this.linkOff,
    required this.overlapOff,
    required this.strong,
    required this.onStrong,
    required this.steady,
    required this.onSteady,
    required this.weak,
    required this.onWeak,
    required this.good,
    required this.bad,
    required this.warn,
    required this.quran,
  });

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  static const teal = Palette(
    bg: Color(0xFFF4F8F7),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFE9F2F0),
    ink: Color(0xFF12302B),
    headline: Color(0xFF004D40),
    muted: Color(0xFF54706A),
    line: Color(0xFFDAE6E3),
    accent: Color(0xFF0F6B5F),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFCFE8E4),
    action: Color(0xFF004D40),
    onAction: Color(0xFFFFFFFF),
    deep: Color(0xFF004D40),
    onDeep: Color(0xFFEAF6F4),
    linkA: Color(0xFF62BBB0),
    linkB: Color(0xFF3FA195),
    overlap: Color(0xFF004D40),
    linkOff: Color(0xFFD5E2DF),
    overlapOff: Color(0xFFFFFFFF),
    strong: Color(0xFF1F7D6E),
    onStrong: Color(0xFFFFFFFF),
    steady: Color(0xFFA9DAD2),
    onSteady: Color(0xFF0B3A32),
    weak: Color(0xFFF0B9B0),
    onWeak: Color(0xFF5C1B12),
    good: Color(0xFF0F6B5F),
    bad: Color(0xFFB4483C),
    warn: Color(0xFFC08A2A),
    quran: Color(0xFF080F0D),
  );

  static const mushaf = Palette(
    bg: Color(0xFFF3EAD8),
    surface: Color(0xFFFBF6EA),
    sunken: Color(0xFFEADFC8),
    ink: Color(0xFF2A2A1E),
    headline: Color(0xFF004D40),
    muted: Color(0xFF6B6650),
    line: Color(0xFFE0D4B8),
    accent: Color(0xFF0F6B5F),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFD3E0CC),
    action: Color(0xFF004D40),
    onAction: Color(0xFFFFFFFF),
    deep: Color(0xFF004D40),
    onDeep: Color(0xFFEAF6F4),
    linkA: Color(0xFF93B5A2),
    linkB: Color(0xFF7AA38F),
    overlap: Color(0xFF004D40),
    linkOff: Color(0xFFE0D6BF),
    overlapOff: Color(0xFFFBF6EA),
    strong: Color(0xFF1F7D6E),
    onStrong: Color(0xFFFFFFFF),
    steady: Color(0xFFB9D3C0),
    onSteady: Color(0xFF0B3A32),
    weak: Color(0xFFEDB9A8),
    onWeak: Color(0xFF5C1B12),
    good: Color(0xFF0F6B5F),
    bad: Color(0xFFB4483C),
    warn: Color(0xFFC08A2A),
    quran: Color(0xFF0F0A05),
  );

  static const minimal = Palette(
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    sunken: Color(0xFFF4F4F4),
    ink: Color(0xFF111111),
    headline: Color(0xFF111111),
    muted: Color(0xFF666666),
    line: Color(0xFFE8E8E8),
    accent: Color(0xFF111111),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0xFFEEEEEE),
    action: Color(0xFF111111),
    onAction: Color(0xFFFFFFFF),
    deep: Color(0xFF141414),
    onDeep: Color(0xFFFFFFFF),
    linkA: Color(0xFFBDBDBD),
    linkB: Color(0xFFA6A6A6),
    overlap: Color(0xFF111111),
    linkOff: Color(0xFFEDEDED),
    overlapOff: Color(0xFFFFFFFF),
    strong: Color(0xFF333333),
    onStrong: Color(0xFFFFFFFF),
    steady: Color(0xFFC9C9C9),
    onSteady: Color(0xFF111111),
    weak: Color(0xFFF0B9B0),
    onWeak: Color(0xFF5C1B12),
    good: Color(0xFF237A52),
    bad: Color(0xFFC0392B),
    warn: Color(0xFFC08A2A),
    quran: Color(0xFF050505),
  );

  static const tealDark = Palette(
    bg: Color(0xFF06251F),
    surface: Color(0xFF0D362F),
    sunken: Color(0xFF154239),
    ink: Color(0xFFEAF6F4),
    headline: Color(0xFFFFFFFF),
    muted: Color(0xFF9FBFB8),
    line: Color(0xFF1B4A41),
    accent: Color(0xFF7CCBC0),
    onAccent: Color(0xFF06251F),
    accentSoft: Color(0xFF1C574C),
    action: Color(0xFFEAF6F4),
    onAction: Color(0xFF004D40),
    deep: Color(0xFF0F4A40),
    onDeep: Color(0xFFEAF6F4),
    linkA: Color(0xFF3C9A8E),
    linkB: Color(0xFF2C8A7E),
    overlap: Color(0xFFEAF6F4),
    linkOff: Color(0xFF1B4A41),
    overlapOff: Color(0xFF0B2E28),
    strong: Color(0xFF5CB8AB),
    onStrong: Color(0xFF06251F),
    steady: Color(0xFF22665A),
    onSteady: Color(0xFFEAF6F4),
    weak: Color(0xFFD98B7D),
    onWeak: Color(0xFF34100A),
    good: Color(0xFF7CCBC0),
    bad: Color(0xFFEE9A8C),
    warn: Color(0xFFE0B868),
    quran: Color(0xFFF2F7F3),
  );

  static const mushafDark = Palette(
    bg: Color(0xFF1A1710),
    surface: Color(0xFF242017),
    sunken: Color(0xFF2F2A1F),
    ink: Color(0xFFF1E8D6),
    headline: Color(0xFFF8F1E2),
    muted: Color(0xFFB8AB92),
    line: Color(0xFF3A3426),
    accent: Color(0xFF9CC7B4),
    onAccent: Color(0xFF1A1710),
    accentSoft: Color(0xFF33433A),
    action: Color(0xFFF3EAD8),
    onAction: Color(0xFF004D40),
    deep: Color(0xFF23382F),
    onDeep: Color(0xFFF3EAD8),
    linkA: Color(0xFF6B9C88),
    linkB: Color(0xFF568875),
    overlap: Color(0xFFF3EAD8),
    linkOff: Color(0xFF3A3426),
    overlapOff: Color(0xFF242017),
    strong: Color(0xFF7FB39F),
    onStrong: Color(0xFF1A1710),
    steady: Color(0xFF3E5B4E),
    onSteady: Color(0xFFF1E8D6),
    weak: Color(0xFFD98B7D),
    onWeak: Color(0xFF34100A),
    good: Color(0xFF9CC7B4),
    bad: Color(0xFFEE9A8C),
    warn: Color(0xFFE0B868),
    quran: Color(0xFFF6EFDF),
  );

  static const minimalDark = Palette(
    bg: Color(0xFF101010),
    surface: Color(0xFF1A1A1A),
    sunken: Color(0xFF242424),
    ink: Color(0xFFEDEDED),
    headline: Color(0xFFFFFFFF),
    muted: Color(0xFFA3A3A3),
    line: Color(0xFF2C2C2C),
    accent: Color(0xFFF2F2F2),
    onAccent: Color(0xFF111111),
    accentSoft: Color(0xFF303030),
    action: Color(0xFFF2F2F2),
    onAction: Color(0xFF111111),
    deep: Color(0xFF262626),
    onDeep: Color(0xFFF2F2F2),
    linkA: Color(0xFF7A7A7A),
    linkB: Color(0xFF666666),
    overlap: Color(0xFFF2F2F2),
    linkOff: Color(0xFF303030),
    overlapOff: Color(0xFF1A1A1A),
    strong: Color(0xFFCFCFCF),
    onStrong: Color(0xFF111111),
    steady: Color(0xFF555555),
    onSteady: Color(0xFFF2F2F2),
    weak: Color(0xFFD98B7D),
    onWeak: Color(0xFF34100A),
    good: Color(0xFF6CC79A),
    bad: Color(0xFFEE9A8C),
    warn: Color(0xFFE0B868),
    quran: Color(0xFFF2F2F2),
  );

  static Palette forStyle(AppStyle style, Brightness b) =>
      switch ((style, b == Brightness.dark)) {
        (AppStyle.teal, false) => teal,
        (AppStyle.teal, true) => tealDark,
        (AppStyle.mushaf, false) => mushaf,
        (AppStyle.mushaf, true) => mushafDark,
        (AppStyle.minimal, false) => minimal,
        (AppStyle.minimal, true) => minimalDark,
      };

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
      headline: l(headline, other.headline),
      muted: l(muted, other.muted),
      line: l(line, other.line),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      action: l(action, other.action),
      onAction: l(onAction, other.onAction),
      deep: l(deep, other.deep),
      onDeep: l(onDeep, other.onDeep),
      linkA: l(linkA, other.linkA),
      linkB: l(linkB, other.linkB),
      overlap: l(overlap, other.overlap),
      linkOff: l(linkOff, other.linkOff),
      overlapOff: l(overlapOff, other.overlapOff),
      strong: l(strong, other.strong),
      onStrong: l(onStrong, other.onStrong),
      steady: l(steady, other.steady),
      onSteady: l(onSteady, other.onSteady),
      weak: l(weak, other.weak),
      onWeak: l(onWeak, other.onWeak),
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
  static const double navClearance = 116;

  static const double radius = 24; // cards
  static const double radiusSmall = 14; // tiles, chips
  static const double radiusButton = 18;
  static const double buttonHeight = 54;
}

class AppTheme {
  AppTheme._();

  static const uiFont = 'IBMPlexSansArabic';
  static const quranFont = 'UthmanicHafs';

  static final _built = <(AppStyle, Brightness), ThemeData>{};

  /// The same object every time. Two themes built alike are still "different"
  /// to Flutter (they hold functions), and it then fades from one to the other,
  /// redrawing the whole app on every frame of it.
  static ThemeData build(AppStyle style, Brightness b) =>
      _built[(style, b)] ??= _build(style, b);

  static ThemeData _build(AppStyle style, Brightness b) {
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
      headlineMedium: TextStyle(letterSpacing: 0, 
          fontSize: 28, height: 1.25, fontWeight: FontWeight.w600, color: p.headline),
      titleLarge: TextStyle(letterSpacing: 0, 
          fontSize: 20, height: 1.3, fontWeight: FontWeight.w600, color: p.headline),
      titleMedium: TextStyle(letterSpacing: 0, 
          fontSize: 16, height: 1.4, fontWeight: FontWeight.w600, color: p.ink),
      bodyLarge: TextStyle(letterSpacing: 0, fontSize: 15, height: 1.55, color: p.ink),
      bodyMedium: TextStyle(letterSpacing: 0, fontSize: 14, height: 1.55, color: p.ink),
      bodySmall: TextStyle(letterSpacing: 0, fontSize: 12.5, height: 1.45, color: p.muted),
      labelLarge: TextStyle(letterSpacing: 0, 
          fontSize: 14, fontWeight: FontWeight.w600, color: p.ink),
      labelMedium: TextStyle(letterSpacing: 0, 
          fontSize: 12.5, fontWeight: FontWeight.w600, color: p.muted),
      labelSmall: TextStyle(letterSpacing: 0, 
          fontSize: 11, fontWeight: FontWeight.w600, color: p.muted),
    );

    final shapeSmall =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radiusSmall));

    final shapeButton = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Gap.radiusButton));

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
          backgroundColor: p.action,
          foregroundColor: p.onAction,
          minimumSize: const Size.fromHeight(Gap.buttonHeight),
          shape: shapeButton,
          elevation: 0,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 15.5, fontWeight: FontWeight.w500),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.ink,
          backgroundColor: p.sunken,
          side: BorderSide.none,
          minimumSize: const Size.fromHeight(Gap.buttonHeight),
          shape: shapeButton,
          textStyle: const TextStyle(
              fontFamily: uiFont, fontSize: 15.5, fontWeight: FontWeight.w500),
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
        valueIndicatorColor: p.deep,
        valueIndicatorTextStyle: TextStyle(
            fontFamily: uiFont, color: p.onDeep, fontSize: 13),
        trackHeight: 4,
        thumbShape: DiamondThumb(p.surface),
        rangeThumbShape: DiamondRangeThumb(p.surface),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
          color: p.accent, linearTrackColor: p.line, circularTrackColor: p.line),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.action,
        checkmarkColor: p.onAction,
        side: BorderSide(color: p.line),
        labelStyle: TextStyle(
            fontFamily: uiFont,
            letterSpacing: 0,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: WidgetStateColor.resolveWith((s) =>
                s.contains(WidgetState.selected) ? p.onAction : p.ink)),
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
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.deep,
        actionTextColor: Color.lerp(p.linkA, p.onDeep, 0.45),
        elevation: b == Brightness.dark ? 0 : 6,
        insetPadding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.l),
        contentTextStyle: TextStyle(
            fontFamily: uiFont,
            letterSpacing: 0,
            color: p.onDeep,
            fontSize: 14,
            height: 1.5),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gap.radiusButton),
            side: b == Brightness.dark
                ? BorderSide(color: p.line)
                : BorderSide.none),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        barrierColor: Color.alphaBlend(
                p.headline.withAlpha(b == Brightness.dark ? 0 : 60), Colors.black)
            .withAlpha(b == Brightness.dark ? 165 : 120),
        insetPadding:
            const EdgeInsets.symmetric(horizontal: Gap.xxl, vertical: Gap.xl),
        titleTextStyle: text.titleLarge?.copyWith(fontFamily: uiFont),
        contentTextStyle:
            text.bodyMedium?.copyWith(fontFamily: uiFont, color: p.muted),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: b == Brightness.dark
                ? BorderSide(color: p.line)
                : BorderSide.none),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: b == Brightness.dark ? 0 : 8,
        shadowColor: p.headline.withAlpha(60),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gap.radiusButton),
            side: BorderSide(color: p.line)),
        textStyle: text.titleMedium?.copyWith(fontFamily: uiFont),
        labelTextStyle: WidgetStatePropertyAll(
            text.titleMedium?.copyWith(fontFamily: uiFont)),
      ),
      tooltipTheme: TooltipThemeData(
        margin: const EdgeInsets.symmetric(horizontal: Gap.xl),
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
        showDuration: const Duration(seconds: 4),
        decoration: BoxDecoration(
            color: p.deep, borderRadius: BorderRadius.circular(Gap.radiusSmall)),
        textStyle: TextStyle(
            fontFamily: uiFont, color: p.onDeep, fontSize: 13, height: 1.6),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        helpTextStyle: text.titleMedium?.copyWith(fontFamily: uiFont),
        hourMinuteShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Gap.radiusButton)),
        hourMinuteColor: WidgetStateColor.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.accentSoft : p.sunken),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.headline : p.muted),
        dayPeriodShape: shapeSmall,
        dayPeriodBorderSide: BorderSide(color: p.line),
        dayPeriodColor: WidgetStateColor.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.action : Colors.transparent),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onAction : p.muted),
        dialBackgroundColor: p.sunken,
        dialHandColor: p.action,
        dialTextColor: WidgetStateColor.resolveWith(
            (s) => s.contains(WidgetState.selected) ? p.onAction : p.ink),
        entryModeIconColor: p.muted,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.linkA.withAlpha(90),
        selectionHandleColor: p.accent,
      ),
      iconTheme: IconThemeData(color: p.ink),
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
