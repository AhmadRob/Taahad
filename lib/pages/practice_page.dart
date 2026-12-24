import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import '../models/question.dart';
import 'hands_free_page.dart';
import 'listening_page.dart';
import 'new_hifz_page.dart';
import 'settings_page.dart';
import 'similar_page.dart';
import 'taraweeh_page.dart';

/// Optional drills. Today's revision is enough; these are extra.
class PracticePage extends StatelessWidget {
  const PracticePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final weak = state.weakVerses();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(title: t.navPractice, trailing: const SettingsButton()),
        // Three groups instead of one long list: hifz, testing, listening.
        SectionLabel(t.groupHifz),
        ListGroup(children: [
          ListRow(
            icon: Icons.add_circle_outline_rounded,
            title: t.newHifz,
            subtitle: t.newHifzHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const NewHifzPage())),
          ),
          ListRow(
            icon: Icons.refresh_rounded,
            title: t.myMistakes,
            subtitle: t.recentMistakes(weak.length),
            onTap: weak.isEmpty
                ? null
                : () => HomePage.startSession(context, only: weak),
          ),
          ListRow(
            icon: Icons.schedule_rounded,
            title: t.beforePrayer,
            subtitle: t.beforePrayerHint,
            onTap: () => HomePage.startSession(context, length: 3),
          ),
        ]),
        SectionLabel(t.groupTest),
        ListGroup(children: [
          ListRow(
            icon: Icons.compare_arrows_rounded,
            title: t.similarVerses,
            subtitle: t.similarHome,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const SimilarPage())),
          ),
          ListRow(
            icon: Icons.auto_stories_outlined,
            title: t.pageToStart,
            subtitle: t.pageToStartHint,
            onTap: () => HomePage.startSession(context,
                length: 10, types: {QuestionType.pageStart}),
          ),
          ListRow(
            icon: Icons.assignment_outlined,
            title: t.juzTest,
            subtitle: t.juzTestHint,
            onTap: () => _juzTest(context),
          ),
        ]),
        SectionLabel(t.groupListen),
        ListGroup(children: [
          ListRow(
            icon: Icons.headphones_rounded,
            title: t.listening,
            subtitle: t.listeningHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const ListeningPage())),
          ),
          ListRow(
            icon: Icons.directions_walk_rounded,
            title: t.handsFree,
            subtitle: t.handsFreeHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const HandsFreePage())),
          ),
          ListRow(
            icon: Icons.nights_stay_outlined,
            title: t.taraweeh,
            subtitle: t.taraweehHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const TaraweehPage())),
          ),
        ]),
      ],
    );
  }

  static void _juzTest(BuildContext context) {
    final state = context.read<AppState>();
    final juz = state.portionJuz;
    void start(int j) => HomePage.startSession(context,
        only: state.versesOfJuz(j), length: 20);
    if (juz.length == 1) return start(juz.first);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
          children: [
            Text(state.t.chooseJuz, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: Gap.m),
            ListGroup(children: [
              for (final j in juz)
                ListRow(
                  title: state.t.juzName(j),
                  subtitle: state.t.verseCountLabel(state.versesOfJuz(j).length),
                  onTap: () {
                    Navigator.pop(ctx);
                    start(j);
                  },
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Drill extends StatelessWidget {
  const _Drill(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Opacity(
        opacity: onTap == null ? 0.55 : 1,
        child: Panel(
          onTap: onTap,
          padding: const EdgeInsets.all(Gap.l),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(Gap.radiusSmall)),
                child: Icon(icon, color: p.accent, size: 22),
              ),
              const SizedBox(width: Gap.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}
