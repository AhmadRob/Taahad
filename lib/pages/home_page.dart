import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/hadiths.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'kahf_page.dart';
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
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => QuizPage(questions: questions)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final due = state.dueCount;
    final fresh = state.newCount;
    final weak = state.weakVerses();
    final retention = state.retention;
    final hadith = Hadiths.forDay(todayNumber());

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(eyebrow: t.greeting, title: t.appName),

        if (state.isFriday) ...[
          const _FridayCard(),
          const SizedBox(height: Gap.m),
        ],

        // Today
        Panel(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.todaysRevision, style: theme.textTheme.labelMedium),
              const SizedBox(height: Gap.s),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(t.number(due),
                      style: theme.textTheme.headlineMedium?.copyWith(
                          fontSize: 40, height: 1.1, color: p.accent)),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(due > 0 ? t.dueToday : t.allCaughtUp,
                        style: theme.textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: Gap.xs),
              Text(fresh > 0 ? t.newVerses(fresh) : t.portionFullySeen,
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.l),
              FilledButton(
                onPressed: () => startSession(context),
                child: Text(t.startSession),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        StatStrip(items: [
          (t.number(state.streak), t.dayStreak),
          (retention == null ? '—' : t.percent(retention), t.retentionShort),
          (t.number(state.masteredCount), t.mastered),
        ]),

        SectionLabel(t.practice),
        ListGroup(children: [
          if (weak.isNotEmpty)
            ListRow(
              icon: Icons.refresh_rounded,
              title: t.reviewMistakes,
              subtitle: t.weakVersesCount(weak.length),
              onTap: () => startSession(context, only: weak),
            ),
          ListRow(
            icon: Icons.compare_arrows_rounded,
            title: t.similarTitle,
            subtitle: t.similarHome,
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SimilarPage())),
          ),
        ]),

        SectionLabel(t.yourPortion),
        ListGroup(children: [
          ListRow(
            icon: Icons.bookmark_outline_rounded,
            title: t.portionSummary(state.portion),
            subtitle: t.verseCountLabel(state.portionVerses.length),
            trailing: Text(t.edit,
                style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PortionPage())),
          ),
        ]),

        SectionLabel(t.hadithOfDay),
        _HadithBlock(text: t.hadithText(hadith), source: t.hadithSource(hadith)),
      ],
    );
  }
}

/// Only on Friday: a reminder to read Al-Kahf.
class _FridayCard extends StatelessWidget {
  const _FridayCard();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final done = state.kahfDoneToday;
    return Panel(
      color: p.accentSoft,
      borderColor: Colors.transparent,
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wb_sunny_outlined, size: 18, color: p.accent),
              const SizedBox(width: Gap.s),
              Text(t.fridayLabel,
                  style: theme.textTheme.labelMedium?.copyWith(color: p.accent)),
            ],
          ),
          const SizedBox(height: Gap.s),
          Text(t.hadithText(Hadiths.kahf), style: theme.textTheme.bodyLarge),
          const SizedBox(height: Gap.xs),
          Text(t.hadithSource(Hadiths.kahf), style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.l),
          done
              ? Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 20, color: p.accent),
                    const SizedBox(width: Gap.s),
                    Text(t.kahfDone,
                        style:
                            theme.textTheme.labelLarge?.copyWith(color: p.accent)),
                  ],
                )
              : FilledButton(
                  onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const KahfPage())),
                  child: Text(t.readKahf),
                ),
        ],
      ),
    );
  }
}

class _HadithBlock extends StatelessWidget {
  const _HadithBlock({required this.text, required this.source});
  final String text;
  final String source;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
    return Panel(
      padding: const EdgeInsets.all(Gap.xl),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 3, height: 44, color: p.accent),
          const SizedBox(width: Gap.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: theme.textTheme.bodyLarge),
                const SizedBox(height: Gap.s),
                Text(source, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
