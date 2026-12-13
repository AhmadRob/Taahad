import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'models/question.dart';
import 'models/verse_ref.dart';
import 'pages/onboarding_page.dart';
import 'pages/quiz_page.dart';
import 'pages/results_page.dart';
import 'pages/shell_page.dart';
import 'services/question_generator.dart';
import 'state/app_state.dart';

/// Web-only demo mode for screenshots and previews.
/// Example: /Taahad/?demo=1&screen=home&lang=en&theme=dark
/// Screens: onboarding, portion, home, progress, settings, quiz, results.
class Demo {
  Demo._();

  static Map<String, String> get _params =>
      kIsWeb ? Uri.base.queryParameters : const {};

  static bool get active => _params.containsKey('demo');

  /// Fills the app with sample progress and returns the screen to open,
  /// or null when demo mode is off.
  static Future<Widget?> setup(AppState state) async {
    if (!active) return null;
    final p = _params;
    await state.seedDemo(
        lang: p['lang'] == 'en' ? 'en' : 'ar', dark: p['theme'] == 'dark');

    final gen = QuestionGenerator(Random(3));
    switch (p['screen']) {
      case 'onboarding':
        return const OnboardingPage();
      case 'portion':
        return const OnboardingPage(startStep: 1);
      case 'progress':
        return const ShellPage(initialIndex: 1);
      case 'settings':
        return const ShellPage(initialIndex: 2);
      case 'quiz':
        final type = QuestionType.values.firstWhere(
            (t) => t.name == p['type'],
            orElse: () => QuestionType.nextVerse);
        final q = gen.build(const VerseRef(67, 2), {type})!;
        final pick = p['pick'];
        return QuizPage(
          questions: [q, q, q, q, q, q, q, q, q, q],
          demoIndex: 3,
          demoSelected: pick == null
              ? null
              : pick == 'wrong'
                  ? (q.correctIndex + 1) % q.options.length
                  : q.correctIndex,
        );
      case 'results':
        final answers = <AnswerRecord>[];
        for (var a = 3; a <= 22 && answers.length < 10; a += 2) {
          final q = gen.build(VerseRef(67, a), state.settings.questionTypes);
          if (q == null) continue;
          final right = answers.length != 2 && answers.length != 6;
          answers.add(AnswerRecord(
              q, right ? q.correctIndex : (q.correctIndex + 1) % q.options.length));
        }
        return ResultsPage(answers: answers);
      default:
        return const ShellPage();
    }
  }
}
