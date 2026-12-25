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
import 'page_joins_page.dart';
import 'settings_page.dart';
import 'similar_page.dart';
import 'tests_page.dart';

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
        // With friends first: it is the one thing here done together.
        SectionLabel(t.groupFriends),
        ListGroup(children: [
          ListRow(
            icon: Icons.volunteer_activism_outlined,
            title: t.testsTitle,
            subtitle: t.testsHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const TestsPage())),
          ),
        ]),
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
            icon: Icons.link_rounded,
            title: t.pageJoins,
            subtitle: t.pageJoinsHint,
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const PageJoinsPage())),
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
            onTap: () => juzTest(context),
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
        ]),
      ],
    );
  }

  static void juzTest(BuildContext context) {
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
          // The rows' words stand under the title's, not further in.
          padding: const EdgeInsets.fromLTRB(
              Gap.page - Gap.l, 0, Gap.page - Gap.l, Gap.xl),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.l),
              child: Text(state.t.chooseJuz,
                  style: Theme.of(ctx).textTheme.titleLarge),
            ),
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

