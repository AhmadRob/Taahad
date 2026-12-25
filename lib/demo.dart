import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/day.dart';
import 'core/theme.dart';
import 'data/quran_source.dart';
import 'models/card_state.dart';
import 'models/parcel.dart';
import 'models/question.dart';
import 'pages/mushaf_home_page.dart';
import 'pages/practice_page.dart';
import 'pages/page_joins_page.dart';
import 'pages/tests_page.dart';
import 'services/parcel_builder.dart';
import 'models/verse_ref.dart';
import 'pages/hands_free_page.dart';
import 'pages/hifz_wall_page.dart';
import 'services/reader_player.dart';
import 'pages/how_it_works_page.dart';
import 'pages/kahf_page.dart';
import 'pages/moments_page.dart';
import 'pages/new_hifz_page.dart';
import 'pages/opening_page.dart';
import 'pages/report_pages.dart';
import 'pages/listening_page.dart';
import 'data/mushaf_data.dart';
import 'pages/mushaf_page.dart';
import 'pages/quran_search_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/progress_page.dart';
import 'pages/settings_page.dart';
import 'pages/quiz_page.dart';
import 'pages/results_page.dart';
import 'pages/shell_page.dart';
import 'pages/similar_page.dart';
import 'services/similar_verses.dart';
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
      lang: p['lang'] == 'en' ? 'en' : 'ar',
      dark: p['theme'] == 'dark',
      style: AppStyle.values.firstWhere((s) => s.name == p['style'],
          orElse: () => AppStyle.teal),
      doneToday: p['done'] == '1',
      firstDay: p['first'] == '1',
      guide: int.tryParse(p['guide'] ?? '') ?? 3,
      part: int.tryParse(p['part'] ?? '') ?? 0,
    );
    state.forceFriday = p['friday'] == '1';

    final gen = QuestionGenerator(Random(3));
    switch (p['screen']) {
      case 'verse':
        await MushafData.load();
        await state.setTafsirBook(p['book'] ?? 'muyassar');
        return _DemoVerse(VerseRef(int.tryParse(p['s'] ?? '') ?? 67,
            int.tryParse(p['a'] ?? '') ?? 1));
      case 'player':
        await MushafData.load();
        final player = ReaderPlayer.instance;
        player.current = const VerseRef(67, 3);
        player.paused = p['paused'] == '1';
        return const MushafPage(startPage: 562);
      case 'hands':
        return const HandsFreePage();
      case 'khatma':
        await MushafData.load();
        await state.startKhatma(30);
        state.khatmaRead = {for (var i = 1; i <= 170; i++) i};
        return const ShellPage(initialIndex: ShellPage.mushaf);
      case 'name':
        return const OnboardingPage(startStep: 1);
      case 'tests':
        await state.setUserName(state.t.isAr ? 'أحمد' : 'Ahmed');
        await state.keepParcel(_demoParcel(state));
        return const TestsPage();
      case 'prepare':
        await state.setUserName(state.t.isAr ? 'أحمد' : 'Ahmed');
        return PreparePage(
            demoStep: int.tryParse(p['step'] ?? '') ?? 0);
      case 'parcel':
        return ParcelPage(parcel: _demoParcel(state));
      case 'parcel-reply':
        return ParcelPage(parcel: _demoParcel(state, reply: true));
      case 'parcel-result':
        final parcel = _demoParcel(state);
        final ok = p['good'] == '1';
        return ParcelResultPage(
            parcel: parcel,
            result: ParcelResult(testId: parcel.id, by: state.t.isAr ? 'أحمد' : 'Ahmed', marks: [
              for (final (i, q) in parcel.questions.indexed)
                (q.verse, ok ? i != 3 : i.isEven && i != 4)
            ]));
      case 'opening':
        return const OpeningCover();
      case 'day-complete':
        return const DayCompletePage(session: SizedBox(), mistakes: 3);
      case 'milestone':
        return const MilestonePage(juz: 30);
      case 'milestone-card':
        return const Scaffold(
            body: SafeArea(
                child: Align(
                    alignment: Alignment.bottomCenter,
                    child: MilestoneCardSheet(juz: 30))));
      case 'new-hifz':
        return const NewHifzPage();
      case 'report':
        return const WeeklyReportPage();
      case 'how':
        return const HowItWorksPage();
      case 'wall':
        return const HifzWallPage();
      case 'onboarding':
        return const OnboardingPage();
      case 'portion':
        return const OnboardingPage(startStep: 2);
      case 'goal':
        return const OnboardingPage(startStep: 3);
      case 'practice':
        return const ShellPage(initialIndex: ShellPage.practice);
      case 'map':
      case 'hifz':
        return const ShellPage(initialIndex: ShellPage.hifz);
      case 'progress':
        return const ProgressPage();
      case 'settings':
        return const SettingsPage();
      case 'mushaf':
        await MushafData.load();
        await state.setReaderScale(double.tryParse(p['scale'] ?? '') ?? 1.0);
        if (p['lens'] == '1') _mixLevels(state, 562);
        return MushafPage(startPage: int.tryParse(p['page'] ?? '') ?? 562);
      case 'mushaf-home':
        await MushafData.load();
        return const ShellPage(initialIndex: ShellPage.mushaf);
      case 'search':
        return const _DemoSearch();
      case 'joins':
        return PageJoinsPage(demoRevealed: p['shown'] == '1');
      case 'index':
        await MushafData.load();
        return _DemoIndex(int.tryParse(p['tab'] ?? '') ?? 1);
      case 'juz-test':
        return const _DemoJuzTest();
      case 'listening':
        return const ListeningPage(demoRevealed: true);
      case 'kahf':
        return const KahfPage();
      case 'similar':
        await SimilarVerses.load();
        return const SimilarPage();
      case 'quiz':
        final type = QuestionType.values.firstWhere(
            (t) => t.name == p['type'],
            orElse: () => QuestionType.nextVerse);
        if (type == QuestionType.similarComplete ||
            type == QuestionType.similarSurah) {
          await SimilarVerses.load();
        }
        // A verse that fits each question type, inside the demo portion.
        final mulkPage = QuranSource.versesOnPage(QuranSource.page(67, 1));
        final inPortion = state.portionVerses.toSet();
        final similar = state.similarInPortion();
        final verse = switch (type) {
          QuestionType.pageStart => VerseRef(mulkPage.first[0], mulkPage.first[1]),
          QuestionType.pageEnd => VerseRef(mulkPage.last[0], mulkPage.last[1]),
          QuestionType.similarComplete || QuestionType.similarSurah =>
            similar.isEmpty
                ? const VerseRef(67, 2)
                : (inPortion.contains(similar.first.a)
                    ? similar.first.a
                    : similar.first.b),
          _ => const VerseRef(67, 2),
        };
        Question? q = gen.build(verse, {type});
        for (final pair in similar) {
          if (q != null) break;
          final v = inPortion.contains(pair.a) ? pair.a : pair.b;
          q = gen.build(v, {type});
        }
        q ??= gen.build(const VerseRef(67, 2), {QuestionType.nextVerse})!;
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
        return ResultsPage(answers: answers, firstSession: p['first'] == '1');
      default:
        return const ShellPage();
    }
  }
}

/// All three colours of the memory lens on one page, for screenshots.
void _mixLevels(AppState state, int page) {
  final today = todayNumber();
  CardState card(double stability, int past, {bool missed = false}) =>
      CardState(
          stability: stability,
          difficulty: 5,
          dueDay: today + 1,
          correct: 6,
          wrong: missed ? 2 : 0,
          lastDay: today - past,
          lastCorrect: !missed);
  // m mastered, s steady, w needs revision
  const levels = 'mmsmwmmsmmwm';
  for (final (i, v) in QuranSource.versesOnPage(page).indexed) {
    state.cards[VerseRef(v[0], v[1]).key] = switch (levels[i % 12]) {
      'm' => card(120, 1),
      's' => card(4, 2),
      _ => card(1, 6, missed: true),
    };
  }
  state.levelStamp++;
}

/// A test from a friend, for screenshots.
Parcel _demoParcel(AppState state, {bool reply = false}) {
  final t = state.t;
  final qs = ParcelBuilder(Random(4)).make(
      [for (var a = 1; a <= 30; a++) VerseRef(67, a), for (var s = 78; s < 90; s++) VerseRef(s, 5)],
      10, QuestionType.daily.toSet());
  return Parcel(
    id: 'demo',
    from: t.isAr ? 'عمر' : 'Omar',
    at: DateTime.now(),
    questions: qs,
    intro: reply ? t.introBack : t.introDefault,
    good: t.goodDefault,
    more: t.moreDefault,
    reply: !reply
        ? null
        : ParcelResult(testId: 'x', by: t.isAr ? 'عمر' : 'Omar', marks: [
            for (var a = 1; a <= 10; a++) (VerseRef(78, a), a != 4 && a != 9)
          ]),
  );
}

/// The verse panel, opened on the reader.
class _DemoVerse extends StatefulWidget {
  const _DemoVerse(this.verse);
  final VerseRef verse;
  @override
  State<_DemoVerse> createState() => _DemoVerseState();
}

class _DemoVerseState extends State<_DemoVerse> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => verseSheet(context, widget.verse));
  }

  @override
  Widget build(BuildContext context) => MushafPage(
      startPage: QuranSource.page(widget.verse.surah, widget.verse.ayah));
}

/// The list of surahs, juz or hizb by itself.
class _DemoIndex extends StatelessWidget {
  const _DemoIndex(this.tab);
  final int tab;

  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(child: MushafIndex(initialTab: tab, onOpen: (_, __) {})));
}

class _DemoJuzTest extends StatefulWidget {
  const _DemoJuzTest();

  @override
  State<_DemoJuzTest> createState() => _DemoJuzTestState();
}

class _DemoJuzTestState extends State<_DemoJuzTest> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance
        .addPostFrameCallback((_) => PracticePage.juzTest(context));
  }

  @override
  Widget build(BuildContext context) =>
      const ShellPage(initialIndex: ShellPage.practice);
}

/// Search screen with a query typed in, for screenshots.
class _DemoSearch extends StatelessWidget {
  const _DemoSearch();
  @override
  Widget build(BuildContext context) => const QuranSearchPage();
}
