import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/hadiths.dart';
import '../data/quran_source.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';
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
    final theme = Theme.of(context);
    final firstEver = state.history.isEmpty;
    final streak = state.streak;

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
                    Text(t.appName, style: theme.textTheme.headlineMedium),
                    Text(firstEver ? t.firstDay : t.streakDays(streak),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SettingsButton(),
            ],
          ),
        ),

        // The one thing to do today.
        if (state.doneToday) const _DoneCard() else const _RevisionCard(),
        if (ramadanNight() != null) ...[
          const SizedBox(height: Gap.m),
          TaraweehCard(night: ramadanNight()!),
        ],
        if (state.isFriday) ...[
          const SizedBox(height: Gap.m),
          const _FridayCard(),
        ],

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
          SectionLabel(t.hadithOfDay),
          _HadithBlock(
              text: t.hadithText(Hadiths.forDay(todayNumber())),
              source: t.hadithSource(Hadiths.forDay(todayNumber()))),
        ],
      ],
    );
  }
}

class _RevisionCard extends StatelessWidget {
  const _RevisionCard();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final size = state.todaySize;
    final due = state.dueCount;
    final firstEver = state.history.isEmpty;
    final v = state.firstDueVerse;

    return Panel(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(firstEver ? t.firstRevision : t.todaysRevision,
                    style: theme.textTheme.labelMedium),
              ),
              // Comes together as today's verses are revised.
              TaahadMark(
                closeness: state.versesToday / state.dailyTarget,
                width: 34,
              ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          Text(
              firstEver
                  ? t.firstRevisionTitle(size)
                  : due > 0
                      ? t.dueBeforeForget(due.clamp(0, state.settings.sessionLength).toInt())
                      : t.freshToday(size),
              style: theme.textTheme.titleLarge),
          if (v != null) ...[
            const SizedBox(height: Gap.l),
            SizedBox(
              width: double.infinity,
              child: Text(
                QuranSource.verse(v.surah, v.ayah) +
                    QuranSource.verseEndSymbol(v.ayah),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.quran(context,
                    size: 22, scale: state.settings.quranFontScale),
              ),
            ),
            const SizedBox(height: Gap.xs),
            Text(t.firstVerseNote(t.surahName(v.surah)),
                style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: Gap.l),
          FilledButton(
            onPressed: size == 0 ? null : () => HomePage.startSession(context),
            child: Row(
              children: [
                Expanded(child: Text(firstEver ? t.startFirst : t.startToday)),
                Text(t.aboutMinutes((size / 2).ceil().clamp(1, 60).toInt()),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: p.onAccent.withAlpha(200))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DoneCard extends StatelessWidget {
  const _DoneCard();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final d = state.todayStat;
    return Panel(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Today's two halves have met: the logo, whole.
          const TaahadMark(
              from: 0, width: 72, duration: Duration(milliseconds: 700)),
          const SizedBox(height: Gap.l),
          Text(t.doneTodayTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: Gap.xs),
          Text(t.doneTodayBody(d.answered, d.correct),
              style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
          const SizedBox(height: Gap.l),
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


