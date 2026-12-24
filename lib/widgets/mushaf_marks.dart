import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/qpc_data.dart';
import '../data/quran_source.dart';

/// Small touches taken from the printed Mushaf, used sparingly so the app
/// feels made from it: the surah-name calligraphy, the verse-end circle,
/// and the ۞ mark that opens each hizb quarter.

/// A surah's name in the Mushaf's own header calligraphy.
class SurahGlyph extends StatelessWidget {
  const SurahGlyph(this.surah, {super.key, this.size = 30, this.color});
  final int surah;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        QpcData.surahNameGlyph(surah),
        textScaler: TextScaler.noScaling,
        style: TextStyle(
            fontFamily: 'QpcSurahNames',
            fontSize: size,
            height: 1.1,
            color: color ?? Palette.of(context).ink),
      );
}

/// A number inside the verse-end circle ۝, as verses are numbered.
class VerseNumber extends StatelessWidget {
  const VerseNumber(this.n, {super.key, this.size = 22, this.color});
  final int n;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        QuranSource.verseEndSymbol(n),
        textScaler: TextScaler.noScaling,
        style: AppTheme.quran(context, size: size)
            .copyWith(height: 1.2, color: color ?? Palette.of(context).accent),
      );
}

/// A divider with the ۞ mark in the middle, like the hizb marks.
class Ornament extends StatelessWidget {
  const Ornament({super.key, this.padding = const EdgeInsets.symmetric(vertical: Gap.l)});
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    Widget line(bool fadeStart) => Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: fadeStart
                      ? [p.line.withAlpha(0), p.line]
                      : [p.line, p.line.withAlpha(0)]),
            ),
          ),
        );
    return Padding(
      padding: padding,
      child: Row(
        children: [
          line(true),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.m),
            child: Text('۞',
                textScaler: TextScaler.noScaling,
                style: AppTheme.quran(context, size: 18)
                    .copyWith(height: 1, color: p.accent.withAlpha(170))),
          ),
          line(false),
        ],
      ),
    );
  }
}

/// A tiny Mushaf page: a thin inner frame, like the printed page border.
class MiniPage extends StatelessWidget {
  const MiniPage(
      {super.key,
      required this.color,
      required this.frame,
      this.child,
      this.radius = 6});
  final Color color;
  final Color frame;
  final Widget? child;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
        padding: const EdgeInsets.all(3),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: frame, width: 0.8),
            borderRadius: BorderRadius.circular(radius - 2),
          ),
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 3),
          child: child,
        ),
      );
}
