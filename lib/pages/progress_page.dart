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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final acc = state.accuracy;
    final days = state.recentDays();
    final maxDay =
        days.fold<int>(0, (m, d) => d.answered > m ? d.answered : m);
    final surahs = state.surahStats();
    final weak = state.weakVerses(10);
    final portionSize = state.portionVerses.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(t.navProgress,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
                child: StatTile(
                    icon: Icons.local_fire_department_outlined,
                    value: t.number(state.streak),
                    label: t.dayStreak)),
            const SizedBox(width: 10),
            Expanded(
                child: StatTile(
                    icon: Icons.task_alt_rounded,
                    value: t.number(state.totalAnswered),
                    label: t.answered)),
            const SizedBox(width: 10),
            Expanded(
                child: StatTile(
                    icon: Icons.track_changes_rounded,
                    value: acc == null ? '—' : t.percent(acc),
                    label: t.accuracy)),
          ],
        ),

        // Mastery of the whole portion
        SectionLabel(t.mastery),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  t.masteredOf(state.masteredCount, portionSize),
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              SlimBar(
                  value: portionSize == 0
                      ? 0.0
                      : state.masteredCount / portionSize),
              const SizedBox(height: 8),
              Text(t.masteryHint,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ),
        ),

        // Last 7 days
        SectionLabel(t.last7Days),
        Panel(
          child: SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (days[i].answered > 0)
                          Text(t.number(days[i].answered),
                              style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant)),
                        const SizedBox(height: 4),
                        Container(
                          width: 18,
                          height: maxDay == 0
                              ? 4.0
                              : 4.0 + 70.0 * days[i].answered / maxDay,
                          decoration: BoxDecoration(
                            color: days[i].answered == 0
                                ? scheme.outlineVariant
                                : scheme.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(t.weekdayShort(
                            DateTime.now().subtract(Duration(days: 6 - i))),
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),

        // Weak verses
        if (weak.isNotEmpty) ...[
          SectionLabel(t.weakVerses),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final v in weak)
                  ListTile(
                    dense: true,
                    title: Text(QuranSource.verse(v.surah, v.ayah),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        style: AppTheme.quran(context, size: 17)),
                    subtitle: Text(t.verseRef(v)),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                  child: FilledButton.tonal(
                    onPressed: () =>
                        HomePage.startSession(context, only: weak),
                    child: Text(t.reviewMistakes),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Per surah
        SectionLabel(t.bySurahTitle),
        if (surahs.isEmpty)
          Text(t.pickSomething,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant))
        else
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Column(
              children: [
                for (final s in surahs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(t.surahName(s.surah),
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w600)),
                            ),
                            Text(
                              s.accuracy == null
                                  ? t.notStarted
                                  : t.percent(s.accuracy!),
                              style: theme.textTheme.labelLarge?.copyWith(
                                  color: s.accuracy == null
                                      ? scheme.onSurfaceVariant
                                      : _accColor(s.accuracy!, scheme)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SlimBar(value: s.seen / s.verses),
                        const SizedBox(height: 4),
                        Text(t.seenOf(s.seen, s.verses),
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Color _accColor(double a, ColorScheme scheme) {
    if (a >= 0.8) return AppColors.correct;
    if (a < 0.5) return AppColors.wrong;
    return scheme.primary;
  }
}
