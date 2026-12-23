import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';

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

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(title: t.navProgress),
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
