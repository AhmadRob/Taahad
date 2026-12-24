import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../widgets/icons.dart';

import '../core/theme.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../services/recitation.dart';
import '../data/quran_source.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'moments_page.dart';
import 'results_page.dart';
import '../widgets/aura.dart';

class QuizPage extends StatefulWidget {
  const QuizPage(
      {super.key, required this.questions, this.demoIndex = 0, this.demoSelected});
  final List<Question> questions;

  /// Demo mode only: start at this question, optionally already answered.
  final int demoIndex;
  final int? demoSelected;

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late int _index = widget.demoIndex;
  late int? _selected = widget.demoSelected;
  final List<AnswerRecord> _answers = [];
  late final bool _firstEver = context.read<AppState>().history.isEmpty;

  /// Page levels and today's state before the session, to celebrate changes.
  late final Map<int, MemoryLevel> _levelsBefore = () {
    final state = context.read<AppState>();
    final byPage = state.portionByPage;
    final pages = {
      for (final q in widget.questions)
        QuranSource.page(q.anchor.surah, q.anchor.ayah)
    };
    return {
      for (final pg in pages)
        if (byPage[pg] != null) pg: state.levelOfVerses(byPage[pg]!)
    };
  }();
  late final bool _doneBefore = context.read<AppState>().doneToday;
  late final Set<int> _heldBefore = context.read<AppState>().heldJuz;

  @override
  void initState() {
    super.initState();
    // Read them now, before any answer changes them.
    _levelsBefore;
    _doneBefore;
    _heldBefore;
  }

  Question get _q => widget.questions[_index];
  bool get _answered => _selected != null;

  @override
  void dispose() {
    Recitation.stop();
    super.dispose();
  }

  void _choose(int i) {
    if (_answered) return; // locked after the first tap
    final correct = i == _q.correctIndex;
    if (correct) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    setState(() => _selected = i);
    _answers.add(AnswerRecord(_q, i));
    final state = context.read<AppState>();
    state.recordAnswer(_q, correct);
    if (state.guideActive && state.guideStep == 1) state.advanceGuide();
  }

  void _next() {
    Recitation.stop();
    if (_index + 1 >= widget.questions.length) {
      final state = context.read<AppState>();
      if (state.guideActive) state.skipGuide(); // the tour ends here
      state.refreshToday();
      Widget next = ResultsPage(
          answers: _answers,
          firstSession: _firstEver,
          levelsBefore: _levelsBefore);
      if (!_doneBefore && state.doneToday) {
        next = DayCompletePage(
            mistakes: _answers.where((a) => !a.isCorrect).length,
            session: next);
      }
      final held = state.heldJuz.difference(_heldBefore);
      if (held.isNotEmpty) {
        next = MilestonePage(juz: held.first, next: next);
      }
      Navigator.of(context)
          .pushReplacement(MaterialPageRoute(builder: (_) => next));
      return;
    }
    setState(() {
      _index++;
      _selected = null;
    });
  }

  Future<void> _close() async {
    if (_answers.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final t = context.read<AppState>().t;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.leaveSessionTitle),
        content: Text(t.leaveSessionBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t.keepGoing)),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(t.leave)),
        ],
      ),
    );
    if (leave == true && mounted) {
      context.read<AppState>().refreshToday();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final scale = state.settings.quranFontScale;
    final q = _q;
    final total = widget.questions.length;
    final showSurah = q.page == null &&
        q.type != QuestionType.whichSurah &&
        q.type != QuestionType.similarSurah;

    return Aura(
      strength: 0.45,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar. The close icon sits 8px inside its tap area, so the
            // row starts 8px early to line the icon up with the page margin.
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  Gap.page - 8, Gap.s, Gap.page, Gap.s),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: InkResponse(
                      onTap: _close,
                      radius: 22,
                      child: Icon(Icons.close_rounded, size: 24, color: p.ink),
                    ),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                      child: Chain(
                    count: total,
                    maxHeight: 40,
                    done: {
                      for (var i = 0; i < _index + (_answered ? 1 : 0); i++) i
                    },
                    current: _index,
                    wrong: {
                      for (var i = 0; i < _answers.length; i++)
                        if (!_answers[i].isCorrect) widget.demoIndex + i
                    },
                  )),
                  const SizedBox(width: Gap.m),
                  Text('${t.number(_index + 1)} / ${t.number(total)}',
                      style: theme.textTheme.labelMedium),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    Gap.page, Gap.l, Gap.page, Gap.xxl),
                children: [
                  Text(t.questionTitle(q.type), style: theme.textTheme.titleLarge),
                  if (showSurah)
                    Text(t.surahName(q.anchor.surah),
                        style: theme.textTheme.bodySmall),
                  const SizedBox(height: Gap.l),
                  // The question
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: Gap.xl, vertical: Gap.xxl),
                    decoration: BoxDecoration(
                      color: p.deep,
                      borderRadius: BorderRadius.circular(Gap.radius + 4),
                    ),
                    child: q.page != null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.pageLabel(q.page!),
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(color: p.onDeep)),
                              Text(t.surahName(q.anchor.surah),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                      color: p.onDeep.withAlpha(200))),
                            ],
                          )
                        : Text(
                            q.prompt,
                            textAlign: TextAlign.start,
                            textDirection: TextDirection.rtl,
                            style: AppTheme.quran(context,
                                size: 24, scale: scale, color: p.onDeep),
                          ),
                  ),
                  const SizedBox(height: Gap.xl),
                  for (var i = 0; i < q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.s),
                      child: _OptionTile(
                        text: q.optionsAreSurahs
                            ? t.surahName(int.parse(q.options[i]))
                            : q.options[i],
                        isQuran: !q.optionsAreSurahs,
                        scale: scale,
                        state: !_answered
                            ? _OptionState.idle
                            : i == q.correctIndex
                                ? _OptionState.correct
                                : i == _selected
                                    ? _OptionState.wrong
                                    : _OptionState.dimmed,
                        onTap: () => _choose(i),
                      ),
                    ),
                  if (state.guideActive &&
                      ((!_answered && state.guideStep == 1) ||
                          (_answered && state.guideStep == 2))) ...[
                    const SizedBox(height: Gap.s),
                    GuideBubble(
                      step: t.guideOf(state.guideStep + 1),
                      text: state.guideStep == 1 ? t.guide2 : t.guide3,
                      onSkip: state.skipGuide,
                      onNext: state.advanceGuide,
                      nextLabel: state.guideStep == 2 ? t.done : null,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: !_answered
            ? const SizedBox(width: double.infinity)
            : _FeedbackBar(
                correct: _selected == q.correctIndex,
                reference: t.verseRef(q.answerRef),
                verse: q.answerRef,
                note: q.lookAlike == null ? null : t.lookAlikeLine(q.lookAlike!),
                isLast: _index + 1 >= total,
                onNext: _next,
              ),
      ),
    ),
    );
  }
}

enum _OptionState { idle, correct, wrong, dimmed }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.isQuran,
    required this.scale,
    required this.state,
    required this.onTap,
  });

  final String text;
  final bool isQuran;
  final double scale;
  final _OptionState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tone = switch (state) {
      _OptionState.correct => p.good,
      _OptionState.wrong => p.bad,
      _ => null,
    };
    final style = isQuran
        ? AppTheme.quran(context, size: 20, scale: scale)
        : Theme.of(context).textTheme.titleMedium;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: state == _OptionState.dimmed ? 0.4 : 1,
      child: Panel(
        onTap: state == _OptionState.idle ? onTap : null,
        color: tone == null
            ? p.surface
            : state == _OptionState.correct
                ? p.accentSoft
                : Color.alphaBlend(tone.withAlpha(22), p.surface),
        borderColor: tone ?? p.line,
        padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                textAlign: TextAlign.start,
                textDirection: isQuran ? TextDirection.rtl : null,
                style: style,
              ),
            ),
            if (tone != null) ...[
              const SizedBox(width: Gap.s),
              Icon(
                  state == _OptionState.correct
                      ? Icons.check_rounded
                      : Icons.close_rounded,
                  color: tone,
                  size: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _FeedbackBar extends StatelessWidget {
  const _FeedbackBar({
    required this.correct,
    required this.reference,
    required this.verse,
    this.note,
    required this.isLast,
    required this.onNext,
  });

  final bool correct;
  final String reference;
  final VerseRef verse;
  final String? note;
  final bool isLast;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final tone = correct ? p.good : p.bad;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.l, Gap.page, Gap.m),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(correct ? t.wellDone : t.notQuite,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(color: tone)),
                        Text(reference, style: theme.textTheme.bodySmall),
                        if (note != null)
                          Text(note!,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: p.ink)),
                      ],
                    ),
                  ),
                  _ListenButton(verse: verse, label: t.listen),
                ],
              ),
              const SizedBox(height: Gap.m),
              FilledButton(
                onPressed: onNext,
                child: Text(isLast ? t.seeResults : t.next),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plays the correct verse; tap again to stop.
class _ListenButton extends StatelessWidget {
  const _ListenButton({required this.verse, required this.label});
  final VerseRef verse;
  final String label;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Recitation.state,
      builder: (context, snap) {
        final key = Recitation.verseKey(verse);
        final active = Recitation.isActive(key, snap.data);
        return TextButton.icon(
          onPressed: () => active ? Recitation.stop() : Recitation.play(verse),
          icon: active && Recitation.isLoading(snap.data)
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : SoundIcon(playing: active, size: 18),
          label: Text(label),
        );
      },
    );
  }
}
