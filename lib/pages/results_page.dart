import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/question.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'quiz_page.dart';

class ResultsPage extends StatelessWidget {
  const ResultsPage({super.key, required this.answers});
  final List<AnswerRecord> answers;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final correct = answers.where((a) => a.isCorrect).length;
    final total = answers.length;
    final ratio = total == 0 ? 0.0 : correct / total;
    final mistakes = answers.where((a) => !a.isCorrect).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(Gap.page, Gap.xxl * 1.5, Gap.page, Gap.xxl),
          children: [
            Center(
              child: SizedBox(
                width: 140,
                height: 140,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 6,
                      strokeCap: StrokeCap.round,
                      backgroundColor: p.line,
                      color: p.accent,
                    ),
                    Center(
                      child: Text(t.percent(ratio),
                          style: theme.textTheme.headlineMedium),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Gap.xl),
            Text(t.resultHeadline(ratio),
                textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
            const SizedBox(height: Gap.xs),
            Text(t.scoreLine(correct, total),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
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
                  child: Text(t.retryMistakes),
                ),
                const SizedBox(height: Gap.s),
              ],
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.done),
              ),
            ],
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
        crossAxisAlignment: CrossAxisAlignment.start,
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
