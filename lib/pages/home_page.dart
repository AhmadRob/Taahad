import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'portion_page.dart';
import 'quiz_page.dart';
import 'similar_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static void startSession(BuildContext context, {List<VerseRef>? only}) {
    final state = context.read<AppState>();
    final questions = state.buildSession(only: only);
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(state.t.nothingToQuiz)));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => QuizPage(questions: questions)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final due = state.dueCount;
    final fresh = state.newCount;
    final weak = state.weakVerses();
    final retention = state.retention;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(t.greeting,
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: scheme.onSurfaceVariant)),
        Text(t.appName,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),

        // Today's revision
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.todaysRevision,
                  style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.onPrimary.withAlpha(200))),
              const SizedBox(height: 6),
              Text(
                due > 0 ? t.dueVerses(due) : t.allCaughtUp,
                style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onPrimary, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                fresh > 0 ? t.newVerses(fresh) : t.portionFullySeen,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: scheme.onPrimary.withAlpha(200)),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.onPrimary,
                    foregroundColor: scheme.primary,
                  ),
                  onPressed: () => startSession(context),
                  child: Text(t.startSession),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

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
                    icon: Icons.psychology_outlined,
                    value: retention == null ? '—' : t.percent(retention),
                    label: t.retentionShort)),
            const SizedBox(width: 10),
            Expanded(
                child: StatTile(
                    icon: Icons.verified_outlined,
                    value: t.number(state.masteredCount),
                    label: t.mastered)),
          ],
        ),

        if (weak.isNotEmpty) ...[
          const SizedBox(height: 14),
          Panel(
            onTap: () => startSession(context, only: weak),
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, color: scheme.primary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.reviewMistakes,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600)),
                      Text(t.weakVersesCount(weak.length),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                    textDirection: Directionality.of(context)),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
        Panel(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SimilarPage())),
          child: Row(
            children: [
              Icon(Icons.compare_arrows_rounded, color: scheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.similarTitle,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text(t.similarHome,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),

        SectionLabel(t.yourPortion),
        Panel(
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PortionPage())),
          child: Row(
            children: [
              Icon(Icons.bookmark_outline_rounded, color: scheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.portionSummary(state.portion),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                    Text(t.verseCountLabel(state.portionVerses.length),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              Text(t.edit,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.primary)),
            ],
          ),
        ),
      ],
    );
  }
}
