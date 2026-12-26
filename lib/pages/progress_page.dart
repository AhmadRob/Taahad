import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/quran_source.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'report_pages.dart';
import 'settings_page.dart';

class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final acc = state.accuracy;
    final days = state.recentDays();
    final maxDay = days.fold<int>(0, (m, d) => d.answered > m ? d.answered : m);
    final surahs = state.surahStats();
    final weak = state.weakVerses(8);
    final portionSize = state.portionVerses.length;

    return PushedPage(
      title: t.moreStats,
      children: [
        const YearHeatMap(),
        const SizedBox(height: Gap.m),
        ListGroup(children: [
          ListRow(
            icon: Icons.ios_share_rounded,
            title: t.weekReport,
            subtitle: t.weekReportHint,
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WeeklyReportPage())),
          ),
          ListRow(
            icon: Icons.school_outlined,
            title: t.openStudentFile,
            subtitle: t.openStudentFileHint,
            onTap: () => openTaahadFile(context),
          ),
        ]),
        const SizedBox(height: Gap.l),
        StatStrip(items: [
          (t.number(state.streak), t.dayStreak),
          (t.number(state.totalAnswered), t.answered),
          (acc == null ? '—' : t.percent(acc), t.accuracy),
        ]),

        SectionLabel(t.mastery),
        Panel(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.masteredOf(state.masteredCount, portionSize),
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: Gap.m),
              SlimBar(
                  value: portionSize == 0
                      ? 0.0
                      : state.masteredCount / portionSize),
              const SizedBox(height: Gap.m),
              Text(t.masteryHint, style: theme.textTheme.bodySmall),
            ],
          ),
        ),

        SectionLabel(t.last7Days),
        Panel(
          padding: const EdgeInsets.fromLTRB(Gap.l, Gap.xl, Gap.l, Gap.l),
          child: SizedBox(
            height: 116,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(days[i].answered > 0 ? t.number(days[i].answered) : '',
                            style: theme.textTheme.labelSmall),
                        const SizedBox(height: Gap.xs),
                        Container(
                          width: 14,
                          height: maxDay == 0
                              ? 4.0
                              : 4.0 + 64.0 * days[i].answered / maxDay,
                          decoration: BoxDecoration(
                            color: days[i].answered == 0 ? p.line : p.accent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: Gap.s),
                        Text(
                            t.weekdayShort(DateTime.now()
                                .subtract(Duration(days: 6 - i))),
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: i == days.length - 1 ? p.ink : p.muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        if (weak.isNotEmpty) ...[
          SectionLabel(t.weakVerses,
              trailing: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => HomePage.startSession(context, only: weak),
                child: Text(t.revise),
              )),
          ListGroup(children: [
            for (final v in weak)
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: Gap.l, vertical: Gap.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(QuranSource.verse(v.surah, v.ayah),
                        textAlign: TextAlign.start,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: AppTheme.quran(context, size: 19)),
                    Text(t.verseRef(v), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
          ]),
        ],

        SectionLabel(t.bySurahTitle),
        if (surahs.isEmpty)
          Text(t.pickSomething, style: theme.textTheme.bodySmall)
        else
          ListGroup(children: [
            for (final s in surahs)
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: Gap.l, vertical: Gap.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                            child: Text(t.surahName(s.surah),
                                style: theme.textTheme.titleMedium)),
                        Text(
                          s.accuracy == null
                              ? t.notStarted
                              : t.percent(s.accuracy!),
                          style: theme.textTheme.labelLarge?.copyWith(
                              color: s.accuracy == null
                                  ? p.muted
                                  : s.accuracy! < 0.5
                                      ? p.bad
                                      : p.ink),
                        ),
                      ],
                    ),
                    const SizedBox(height: Gap.s),
                    SlimBar(value: s.seen / s.verses),
                    const SizedBox(height: Gap.xs),
                    Text(t.seenOf(s.seen, s.verses),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
          ]),
      ],
    );
  }
}


/// The last year, one square per day, brighter the more you revised.
class YearHeatMap extends StatelessWidget {
  const YearHeatMap({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final today = todayNumber();
    const weeks = 53;
    // Columns are weeks (newest on the right in LTR, left in RTL), rows days.
    final start = today - weeks * 7 + 1;
    final active = state.history.entries.where((e) => e.value.answered > 0);
    final most = active.isEmpty
        ? 1
        : active.map((e) => e.value.answered).reduce((a, b) => a > b ? a : b);
    final days = active.where((e) => e.key >= start).length;
    return Panel(
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.yearTitle, style: theme.textTheme.titleMedium),
          Text(t.yearLine(days), style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.m),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            child: CustomPaint(
              size: const Size(weeks * 14, 7 * 14),
              painter: _YearPainter(
                shades: [
                  for (var i = 0; i < weeks * 7; i++)
                    () {
                      final n = state.history[start + i]?.answered ?? 0;
                      return start + i > today
                          ? Colors.transparent
                          : n == 0
                              ? p.line.withValues(alpha: 0.6)
                              : p.accent
                                  .withValues(alpha: 0.25 + 0.75 * (n / most));
                    }()
                ],
                today: today - start,
                ink: p.ink,
                rtl: Directionality.of(context) == TextDirection.rtl,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A year of days: columns are weeks, rows are days.
class _YearPainter extends CustomPainter {
  const _YearPainter(
      {required this.shades,
      required this.today,
      required this.ink,
      required this.rtl});
  final List<Color> shades;
  final int today;
  final Color ink;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final (i, c) in shades.indexed) {
      final x = (i ~/ 7) * 14.0;
      final box = RRect.fromRectAndRadius(
          Rect.fromLTWH(
              rtl ? size.width - x - 11 : x + 3, (i % 7) * 14.0, 11, 11),
          const Radius.circular(3));
      canvas.drawRRect(box, paint..color = c);
      if (i == today) {
        canvas.drawRRect(
            box.deflate(0.5),
            Paint()
              ..style = PaintingStyle.stroke
              ..color = ink);
      }
    }
  }

  @override
  bool shouldRepaint(_YearPainter old) =>
      !listEquals(old.shades, shades) || old.ink != ink || old.rtl != rtl;
}
