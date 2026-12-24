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
import 'kahf_page.dart';
import 'map_page.dart';
import 'quiz_page.dart';
import 'settings_page.dart';
import 'shell_page.dart';
import '../services/prayer.dart';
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
    final weak = state.weakVerses();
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

        if (ramadanNight() != null) ...[
          TaraweehCard(night: ramadanNight()!),
          const SizedBox(height: Gap.m),
        ],
        if (state.isFriday) ...[
          const _FridayCard(),
          const SizedBox(height: Gap.m),
        ],
        if (state.city != null && !state.doneToday) ...[
          const _PrayerChip(),
          const SizedBox(height: Gap.m),
        ],

        if (state.doneToday) const _DoneCard() else const _RevisionCard(),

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
        _HifzStrip(firstEver: firstEver),

        if (!state.doneToday && weak.isNotEmpty) ...[
          const SizedBox(height: Gap.m),
          ListGroup(children: [
            ListRow(
              icon: Icons.refresh_rounded,
              title: t.mistakesWaiting(weak.length),
              subtitle: t.mistakesHint,
              onTap: () => startSession(context, only: weak),
            ),
          ]),
        ],

        if (state.doneToday) ...[
          SectionLabel(t.moreToday),
          ListGroup(children: [
            ListRow(
              icon: Icons.track_changes_rounded,
              title: t.navPractice,
              subtitle: t.practiceHint,
              onTap: () => ShellScope.goTo(context, ShellPage.practice),
            ),
          ]),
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
          Text(firstEver ? t.firstRevision : t.todaysRevision,
              style: theme.textTheme.labelMedium),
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
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, color: p.accent),
          ),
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

/// A row of page bars, coloured by memory. Tap to open My hifz.
class _HifzStrip extends StatelessWidget {
  const _HifzStrip({required this.firstEver});
  final bool firstEver;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final byPage = state.portionByPage;
    var pages = byPage.keys.toList();
    const maxBars = 26;
    if (pages.length > maxBars) {
      final step = pages.length / maxBars;
      pages = [for (var i = 0; i < maxBars; i++) pages[(i * step).floor()]];
    }
    final r = state.retention;
    return Panel(
      onTap: () => ShellScope.goTo(context, ShellPage.hifz),
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(t.hifzState, style: theme.textTheme.titleMedium)),
              if (r != null)
                Text('${t.retentionShort} ${t.percent(r)}',
                    style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: Gap.m),
          LayoutBuilder(builder: (context, c) {
            const cols = 13, gap = 4.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final pg in pages)
                  Container(
                    width: w,
                    height: 22,
                    decoration: BoxDecoration(
                      color: strengthColor(state.levelOfVerses(byPage[pg]!), p),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            );
          }),
          if (firstEver) ...[
            const SizedBox(height: Gap.m),
            Text(t.stripHintFirst, style: theme.textTheme.bodySmall),
          ],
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


/// The next prayer, with a two-minute revision before it.
class _PrayerChip extends StatelessWidget {
  const _PrayerChip();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final (prayer, at) = nextPrayer(state.city!, DateTime.now());
    final mins = at.difference(DateTime.now()).inMinutes;
    return Panel(
      onTap: () => HomePage.startSession(context, length: 3),
      padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
      child: Row(
        children: [
          Icon(Icons.mosque_outlined, color: p.accent),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.nextPrayerLine(prayer, mins), style: theme.textTheme.titleMedium),
                Text(t.beforePrayerHint, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: p.muted),
        ],
      ),
    );
  }
}
