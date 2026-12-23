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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final correct = answers.where((a) => a.isCorrect).length;
    final total = answers.length;
    final ratio = total == 0 ? 0.0 : correct / total;
    final mistakes = answers.where((a) => !a.isCorrect).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
          children: [
            Center(
              child: SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      backgroundColor: scheme.outlineVariant,
                      color: scheme.primary,
                    ),
                    Center(
                      child: Text(t.percent(ratio),
                          style: theme.textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(t.resultHeadline(ratio),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(t.scoreLine(correct, total),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: scheme.onSurfaceVariant)),
            if (mistakes.isNotEmpty) ...[
              SectionLabel(t.yourMistakes),
              for (final m in mistakes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _MistakeCard(record: m),
                ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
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
                const SizedBox(height: 10),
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
    final theme = Theme.of(context);
    final q = record.question;
    final answer = q.optionsAreSurahs
        ? t.surahName(int.parse(q.correctOption))
        : q.correctOption;
    return Panel(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${t.questionTitle(q.type)} · ${t.verseRef(q.anchor)}',
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          Text(q.page != null ? t.pageLabel(q.page!) : q.prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: AppTheme.quran(context,
                  size: 17,
                  color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.check_circle_rounded,
                    size: 18, color: AppColors.correct),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(answer,
                    textDirection:
                        q.optionsAreSurahs ? null : TextDirection.rtl,
                    style: q.optionsAreSurahs
                        ? theme.textTheme.titleSmall
                        : AppTheme.quran(context,
                            size: 18, scale: state.settings.quranFontScale)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
