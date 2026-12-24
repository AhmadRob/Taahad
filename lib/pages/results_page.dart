import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../models/question.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';
import 'quiz_page.dart';
import 'shell_page.dart';
import '../widgets/aura.dart';
import '../widgets/mushaf_marks.dart';
import 'map_page.dart';

class ResultsPage extends StatelessWidget {
  const ResultsPage({
    super.key,
    required this.answers,
    this.firstSession = false,
    this.levelsBefore = const {},
    this.doneBefore = true,
  });
  final List<AnswerRecord> answers;
  final bool firstSession;
  final Map<int, MemoryLevel> levelsBefore;
  final bool doneBefore;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final correct = answers.where((a) => a.isCorrect).length;
    final total = answers.length;
    final mistakes = answers.where((a) => !a.isCorrect).toList();

    // What to celebrate: pages that just became mastered, and finishing today.
    final byPage = state.portionByPage;
    final newlyMastered = [
      for (final e in levelsBefore.entries)
        if (e.value != MemoryLevel.mastered &&
            byPage[e.key] != null &&
            state.levelOfVerses(byPage[e.key]!) == MemoryLevel.mastered)
          e.key
    ]..sort();
    final changed = [
      for (final e in levelsBefore.entries)
        if (byPage[e.key] != null &&
            state.levelOfVerses(byPage[e.key]!) != e.value)
          (e.key, e.value, state.levelOfVerses(byPage[e.key]!))
    ]..sort((a, b) => a.$1 - b.$1);
    final finishedToday = !doneBefore && state.doneToday;
    final celebrate = newlyMastered.isNotEmpty || finishedToday;

    // When the verses answered right come back.
    final today = todayNumber();
    final gaps = [
      for (final a in answers)
        if (a.isCorrect)
          ((state.cards[a.question.anchor.key]?.dueDay ?? today + 1) - today)
              .clamp(1, 365)
              .toInt()
    ]..sort();

    return Aura(
      strength: 0.8,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(Gap.page, Gap.xxl, Gap.page, Gap.xxl),
          children: [
            if (celebrate)
              LightBurst(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Gap.l),
                  child: Column(
                    children: [
                      const TaahadMark(
                          from: 0,
                          width: 84,
                          duration: Duration(milliseconds: 900)),
                      const SizedBox(height: Gap.xs),
                      Text(
                        newlyMastered.isNotEmpty
                            ? t.pagesMastered(newlyMastered)
                            : t.doneTodayTitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(color: p.accent),
                      ),
                    ],
                  ),
                ),
              ),
            Text(firstSession ? t.firstSessionDone : t.sessionDone,
                style: theme.textTheme.bodySmall),
            const SizedBox(height: Gap.xs),
            Text(t.correctOf(correct, total),
                style: theme.textTheme.headlineMedium),
            const SizedBox(height: Gap.l),
            // One mark per question, in order.
            LayoutBuilder(builder: (context, c) {
              const gap = 4.0;
              final w = ((c.maxWidth - gap * (total - 1)) / total)
                  .clamp(4.0, 28.0)
                  .toDouble();
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final a in answers)
                    Container(
                      width: w,
                      height: 8,
                      decoration: BoxDecoration(
                        color: a.isCorrect ? p.accent : p.bad,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              );
            }),
            // Pages whose colour changed in this session: each one turns
            // from its old colour to the new one, one after another.
            if (changed.isNotEmpty) ...[
              const SizedBox(height: Gap.xl),
              Text(t.pagesChanged, style: theme.textTheme.titleMedium),
              const SizedBox(height: Gap.m),
              Wrap(
                spacing: Gap.s,
                runSpacing: Gap.s,
                children: [
                  for (var i = 0; i < changed.length && i < 14; i++)
                    _ChangingPage(
                      page: changed[i].$1,
                      from: changed[i].$2,
                      to: changed[i].$3,
                      delay: 300 + i * 160,
                    ),
                ],
              ),
            ],
            const SizedBox(height: Gap.xl),
            Panel(
              padding: const EdgeInsets.all(Gap.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.whatNext, style: theme.textTheme.titleMedium),
                  const SizedBox(height: Gap.xs),
                  Text(
                      t.whatNextBody(mistakes.length, gaps.length,
                          gaps.isEmpty ? 1 : gaps.first, gaps.isEmpty ? 1 : gaps.last),
                      style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
                ],
              ),
            ),
            if (mistakes.isNotEmpty) ...[
              SectionLabel(t.yourMistakes),
              for (final m in mistakes)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: _MistakeCard(record: m),
                ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mistakes.isNotEmpty) ...[
                FilledButton(
                  onPressed: () {
                    final qs = state.buildSession(
                        only: [for (final m in mistakes) m.question.anchor]);
                    if (qs.isEmpty) return;
                    Navigator.of(context).pushReplacement(MaterialPageRoute(
                        builder: (_) => QuizPage(questions: qs)));
                  },
                  child: Text(t.retryN(mistakes.length)),
                ),
                const SizedBox(height: Gap.s),
              ],
              mistakes.isEmpty
                  ? FilledButton(
                      onPressed: () {
                        ShellPage.tab.value = ShellPage.today;
                        Navigator.of(context).pop();
                      },
                      child: Text(t.backToToday))
                  : OutlinedButton(
                      onPressed: () {
                        ShellPage.tab.value = ShellPage.today;
                        Navigator.of(context).pop();
                      },
                      child: Text(t.backToToday)),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _MistakeCard extends StatelessWidget {
  const _MistakeCard({required this.record});
  final AnswerRecord record;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final q = record.question;
    final answer = q.optionsAreSurahs
        ? t.surahName(int.parse(q.correctOption))
        : q.correctOption;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${t.questionTitle(q.type)} · ${t.verseRef(q.anchor)}',
              style: theme.textTheme.labelMedium),
          const SizedBox(height: Gap.s),
          Text(q.page != null ? t.pageLabel(q.page!) : q.prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: q.page != null ? null : TextDirection.rtl,
              style: q.page != null
                  ? theme.textTheme.bodyMedium?.copyWith(color: p.muted)
                  : AppTheme.quran(context, size: 18, color: p.muted)),
          const SizedBox(height: Gap.s),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Icon(Icons.check_rounded, size: 18, color: p.good),
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(answer,
                    textDirection: q.optionsAreSurahs ? null : TextDirection.rtl,
                    style: q.optionsAreSurahs
                        ? theme.textTheme.titleMedium
                        : AppTheme.quran(context,
                            size: 19, scale: state.settings.quranFontScale)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChangingPage extends StatefulWidget {
  const _ChangingPage(
      {required this.page,
      required this.from,
      required this.to,
      required this.delay});
  final int page;
  final MemoryLevel from, to;
  final int delay;

  @override
  State<_ChangingPage> createState() => _ChangingPageState();
}

class _ChangingPageState extends State<_ChangingPage> {
  bool _turned = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) setState(() => _turned = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = context.watch<AppState>().t;
    final c = strengthColor(_turned ? widget.to : widget.from, p);
    final better = widget.to.index > widget.from.index &&
        widget.from != MemoryLevel.fresh;
    return AnimatedScale(
      scale: _turned && better ? 1.0 : 0.94,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutBack,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: c),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
        builder: (context, color, _) => SizedBox(
          width: 40,
          height: 54,
          child: MiniPage(
            color: color ?? c,
            frame: Colors.white.withAlpha(110),
            child: Text(t.number(widget.page),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: widget.to == MemoryLevel.fresh ? p.ink : Colors.white)),
          ),
        ),
      ),
    );
  }
}
