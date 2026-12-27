import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/hadiths.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../services/ramadan.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';
import '../widgets/week_chain.dart';
import 'kahf_page.dart';
import 'quiz_page.dart';
import 'settings_page.dart';
import 'report_pages.dart';
import 'taraweeh_page.dart';

/// Today: the one thing to do — today's revision — and nothing competing
/// with it. After it is done, the screen says so and shows tomorrow.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static void startSession(BuildContext context,
      {List<VerseRef>? only, int? length, Set<QuestionType>? types}) {
    final state = context.read<AppState>();
    final questions =
        state.buildSession(only: only, length: length, types: types);
    if (questions.isEmpty) {
      notify(ScaffoldMessenger.of(context), state.t.nothingToQuiz);
      return;
    }
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => QuizPage(questions: questions)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final firstEver = state.history.isEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: Gap.m, bottom: Gap.l),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wordmark(width: t.isAr ? 104 : 128, latin: !t.isAr),
                    const SizedBox(height: 6),
                    Text(firstEver ? t.firstDay : t.weekdayName(DateTime.now()),
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: Palette.of(context).muted)),
                  ],
                ),
              ),
              const SettingsButton(),
            ],
          ),
        ),

        // The one thing to do today: bring the two dots together.
        const _TodayCard(),

        if (state.guideActive && state.guideStep == 0) ...[
          const SizedBox(height: Gap.s),
          GuideBubble(
            step: t.guideOf(1),
            text: t.guide1,
            onSkip: state.skipGuide,
            onNext: () {
              state.advanceGuide();
              startSession(context);
            },
          ),
        ],

        const SizedBox(height: Gap.m),
        const WeekCard(),
        if (ramadanNight() != null) ...[
          const SizedBox(height: Gap.m),
          TaraweehCard(night: ramadanNight()!),
        ],
        if (state.isFriday) ...[
          const SizedBox(height: Gap.m),
          const _FridayCard(),
        ],

        if (state.doneToday) ...[
          if (state.isFriday)
            Padding(
              padding: const EdgeInsets.only(top: Gap.s),
              child: ListGroup(children: [
                ListRow(
                  icon: Icons.ios_share_rounded,
                  title: t.weekReport,
                  subtitle: t.weekReportHint,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const WeeklyReportPage())),
                ),
              ]),
            ),
        ],
        // Every day from the morning, not only when today is done.
        SectionLabel(t.hadithOfDay),
        _HadithBlock(Hadiths.forDay(todayNumber())),
      ],
    );
  }
}

/// Today's two dots: apart in the morning, closer with every verse
/// revised, and joined when today is done.
class _TodayCard extends StatelessWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final done = state.doneToday;
    final started = state.versesToday > 0;
    final total = state.todayTotal;
    final left = (total - state.versesToday).clamp(1, 200).toInt();
    final size = state.todaySize;
    final firstEver = state.history.isEmpty;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: p.muted);

    return Panel(
      padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xxl, Gap.xl, Gap.xl),
      child: Column(
        children: [
          TaahadMark(
            closeness: state.todayShare,
            from: done ? 0 : null,
            apart: 3.2,
            width: 250,
            duration: const Duration(milliseconds: 800),
          ),
          const SizedBox(height: Gap.xl),
          Text(
              done
                  ? t.dotsMet
                  : size == 0
                      ? t.allCaughtUp
                  : firstEver
                      ? t.firstRevisionTitle(size)
                      : started
                          ? t.revisedOf(state.versesToday, total)
                          : t.todayTitle(size),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(fontSize: 22)),
          const SizedBox(height: Gap.xs),
          if (done || size > 0)
            Text(
                done
                    ? t.dayDoneBody(state.versesToday)
                    : t.untilMeet((left / 2).ceil()),
                textAlign: TextAlign.center,
                style: muted),
          const SizedBox(height: Gap.xl),
          if (done) ...[
            Divider(height: 1, color: p.line),
            const SizedBox(height: Gap.l),
            Row(
              children: [
                Expanded(
                    child: Text(t.tomorrowLabel,
                        style: theme.textTheme.titleMedium)),
                Text(t.tomorrowLine(state.tomorrowCount),
                    style: theme.textTheme.bodySmall),
              ],
            ),
          ] else
            FilledButton(
              onPressed: size == 0
                  ? null
                  : () => HomePage.startSession(context,
                      length: started ? left : null),
              child: Text(firstEver
                  ? t.startFirst
                  : started
                      ? t.continueToday
                      : t.startToday),
            ),
        ],
      ),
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
  const _HadithBlock(this.hadith);
  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final t = context.select((AppState s) => s.t);
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final id = hadith.explained;
    return Panel(
      padding: const EdgeInsets.all(Gap.xl),
      onTap: id == null ? null : () => showHadith(context, id),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 3, height: 44, color: p.accent),
          const SizedBox(width: Gap.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.hadithText(hadith), style: theme.textTheme.bodyLarge),
                const SizedBox(height: Gap.s),
                Text(t.hadithSource(hadith), style: theme.textTheme.bodySmall),
                if (id != null) ...[
                  const SizedBox(height: Gap.m),
                  Text(t.hadithExplain,
                      style: theme.textTheme.labelLarge
                          ?.copyWith(color: p.accent)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the hadith means, from HadeethEnc.com.
void showHadith(BuildContext context, int id) {
  final t = context.read<AppState>().t;
  final text = HadithExplained.read(id, ar: t.isAr);
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (ctx, scroll) => FutureBuilder<HadithExplained>(
        future: text,
        builder: (ctx, snap) {
          final d = snap.data;
          final theme = Theme.of(ctx);
          final p = Palette.of(ctx);
          if (d == null) return const Center(child: BrandLoader());
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            children: [
              Text(d.hadith,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.9)),
              const SizedBox(height: Gap.s),
              Text(t.hadithGrade(d.source, d.grade),
                  style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
              const SizedBox(height: Gap.xl),
              Text(t.hadithMeaning, style: theme.textTheme.titleMedium),
              const SizedBox(height: Gap.s),
              Text(d.explanation,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.8)),
              if (d.lessons.isNotEmpty) ...[
                const SizedBox(height: Gap.xl),
                Text(t.hadithLessons, style: theme.textTheme.titleMedium),
                for (final l in d.lessons)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.s),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: DiamondDot(p.linkA),
                        ),
                        const SizedBox(width: Gap.s),
                        Expanded(
                            child: Text(l,
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(height: 1.7))),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: Gap.xl),
              Text(t.hadithFrom,
                  style: theme.textTheme.labelMedium?.copyWith(color: p.muted)),
            ],
          );
        },
      ),
    ),
  );
}


