import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/mushaf_marks.dart';
import 'map_page.dart';

/// How Taahad works: the colours, how a verse becomes mastered, what does
/// and doesn't count, the daily amount, retention, and reading stats.
class HowItWorksPage extends StatelessWidget {
  const HowItWorksPage({super.key});

  static void open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => const HowItWorksPage()));

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium?.copyWith(height: 1.7);

    Widget level(MemoryLevel l, String name, String rule) => Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 3),
                width: 14,
                height: 18,
                decoration: BoxDecoration(
                  color: strengthColor(l, p),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleSmall),
                    Text(rule, style: theme.textTheme.bodySmall?.copyWith(height: 1.6)),
                  ],
                ),
              ),
            ],
          ),
        );

    Widget step(int day, String text, Color c) => Expanded(
          child: Column(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
              const SizedBox(height: Gap.s),
              Text(t.dayN(day), style: theme.textTheme.labelLarge),
              const SizedBox(height: 2),
              Text(text,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall),
            ],
          ),
        );

    Widget section(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Ornament(),
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: Gap.s),
            ...children,
          ],
        );

    return PushedPage(
      title: t.howTitle,
      children: [
        Text(t.howIntro, style: body),
        section(t.howColoursTitle, [
          level(MemoryLevel.weak, t.legendWeak, t.howWeakRule),
          level(MemoryLevel.steady, t.legendSteady, t.howSteadyRule),
          level(MemoryLevel.mastered, t.legendStrong, t.howMasteredRule),
          level(MemoryLevel.fresh, t.legendNew, t.howFreshRule),
          const SizedBox(height: Gap.s),
          Text(t.howPageRule, style: body),
        ]),
        section(t.howPathTitle, [
          Text(t.howPathIntro, style: body),
          const SizedBox(height: Gap.l),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              step(0, t.howStep1, strengthColor(MemoryLevel.steady, p)),
              step(4, t.howStep2, strengthColor(MemoryLevel.steady, p)),
              step(19, t.howStep3, strengthColor(MemoryLevel.mastered, p)),
            ],
          ),
          const SizedBox(height: Gap.l),
          Text(t.howMistake, style: body),
        ]),
        section(t.howFairTitle, [
          for (final line in t.howFairRules)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                            color: p.accent, shape: BoxShape.circle)),
                  ),
                  const SizedBox(width: Gap.m),
                  Expanded(child: Text(line, style: body)),
                ],
              ),
            ),
        ]),
        section(t.howDailyTitle, [
          Text(t.howDaily(state.dailyTarget), style: body),
        ]),
        section(t.howRetentionTitle, [
          Text(t.howRetention, style: body),
        ]),
        section(t.howReadingTitle, [
          Text(t.howReading, style: body),
          const SizedBox(height: Gap.m),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.hasanatHadith,
                    style: AppTheme.quran(context, size: 18)
                        .copyWith(height: 1.9)),
                const SizedBox(height: Gap.xs),
                Text(t.hasanatSource, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: Gap.m),
          Text(t.hasanatNote, style: theme.textTheme.bodySmall),
        ]),
        const SizedBox(height: Gap.xxl),
      ],
    );
  }
}
