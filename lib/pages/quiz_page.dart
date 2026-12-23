import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../services/recitation.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'results_page.dart';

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

  Question get _q => widget.questions[_index];
  bool get _answered => _selected != null;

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
    context.read<AppState>().recordAnswer(_q, correct);
  }

  @override
  void dispose() {
    Recitation.stop();
    super.dispose();
  }

  void _next() {
    Recitation.stop();
    if (_index + 1 >= widget.questions.length) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => ResultsPage(answers: _answers)));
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
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t.leave)),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final scale = state.settings.quranFontScale;
    final q = _q;
    final total = widget.questions.length;
    final showSurah = q.page == null &&
        q.type != QuestionType.whichSurah &&
        q.type != QuestionType.similarSurah;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: close, progress, counter
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
              child: Row(
                children: [
                  IconButton(
                      onPressed: _close, icon: const Icon(Icons.close_rounded)),
                  const SizedBox(width: 4),
                  Expanded(
                      child: SlimBar(
                          value: (_index + (_answered ? 1 : 0)) / total)),
                  const SizedBox(width: 14),
                  Text('${t.number(_index + 1)} / ${t.number(total)}',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  Text(t.questionTitle(q.type),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  if (showSurah)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(t.surahName(q.anchor.surah),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant)),
                    ),
                  const SizedBox(height: 14),
                  // The question verse
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 22, vertical: 24),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: q.page != null
                        ? Column(
                            children: [
                              Text(t.pageLabel(q.page!),
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                          color: scheme.onPrimary,
                                          fontWeight: FontWeight.w700)),
                              const SizedBox(height: 4),
                              Text(t.surahName(q.anchor.surah),
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                      color: scheme.onPrimary.withAlpha(200))),
                            ],
                          )
                        : Text(
                            q.prompt,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: AppTheme.quran(context,
                                size: 22, scale: scale, color: scheme.onPrimary),
                          ),
                  ),
                  const SizedBox(height: 22),
                  for (var i = 0; i < q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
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
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: AnimatedSize(
        duration: const Duration(milliseconds: 200),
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
    final scheme = Theme.of(context).colorScheme;
    final (Color border, Color fill, IconData? icon, Color? iconColor) =
        switch (state) {
      _OptionState.correct => (
          AppColors.correct,
          AppColors.correct.withAlpha(24),
          Icons.check_circle_rounded,
          AppColors.correct
        ),
      _OptionState.wrong => (
          AppColors.wrong,
          AppColors.wrong.withAlpha(20),
          Icons.cancel_rounded,
          AppColors.wrong
        ),
      _ => (scheme.outlineVariant, scheme.surface, null, null),
    };
    final style = isQuran
        ? AppTheme.quran(context, size: 19, scale: scale)
        : Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w600);

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: state == _OptionState.dimmed ? 0.45 : 1,
      child: Panel(
        onTap: state == _OptionState.idle ? onTap : null,
        color: fill,
        borderColor: border,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                textAlign: TextAlign.center,
                textDirection: isQuran ? TextDirection.rtl : null,
                style: style,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 10),
              Icon(icon, color: iconColor, size: 22),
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
    final theme = Theme.of(context);
    final color = correct ? AppColors.correct : AppColors.wrong;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(correct ? Icons.check_circle_rounded : Icons.info_rounded,
                      color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(correct ? t.wellDone : t.notQuite,
                            style: theme.textTheme.titleMedium?.copyWith(
                                color: color, fontWeight: FontWeight.w700)),
                        Text(reference,
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant)),
                        if (note != null)
                          Text(note!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  _ListenButton(verse: verse, label: t.listen),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: onNext,
                style: FilledButton.styleFrom(backgroundColor: color),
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
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder(
      stream: Recitation.state,
      builder: (context, snap) {
        final st = snap.data;
        final busy = Recitation.current == verse &&
            st != null &&
            st.playing &&
            st.processingState.name != 'completed';
        final loading = busy &&
            (st.processingState.name == 'loading' ||
                st.processingState.name == 'buffering');
        return TextButton.icon(
          onPressed: () => busy ? Recitation.stop() : Recitation.play(verse),
          icon: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(busy ? Icons.stop_rounded : Icons.volume_up_rounded),
          label: Text(label),
          style: TextButton.styleFrom(foregroundColor: scheme.primary),
        );
      },
    );
  }
}
