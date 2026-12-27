// Uses the whole app like a person would: first launch, a full revision,
// every tab, every page, every dialog, in light and dark. Every step is
// tried even if one before it failed; all problems are listed at the end.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:taahad/app.dart';
import 'package:taahad/core/strings.dart';
import 'package:taahad/core/theme.dart';
import 'package:taahad/data/quran_source.dart';
import 'package:taahad/data/tafsir_data.dart';
import 'package:taahad/main.dart' as app;
import 'package:taahad/models/verse_ref.dart';
import 'package:taahad/pages/moments_page.dart';
import 'package:taahad/pages/mushaf_page.dart';
import 'package:taahad/pages/onboarding_page.dart';
import 'package:taahad/pages/quiz_page.dart';
import 'package:taahad/pages/results_page.dart';
import 'package:taahad/pages/shell_page.dart';
import 'package:taahad/pages/home_page.dart';
import 'package:taahad/pages/widgets_page.dart';
import 'package:taahad/services/home_widget.dart';
import 'package:taahad/services/mushaf_download.dart';
import 'package:taahad/pages/settings_page.dart' show openTaahadData;
import 'package:taahad/pages/tests_page.dart';
import 'package:taahad/services/incoming.dart';
import 'package:taahad/services/sharing.dart';
import 'package:taahad/services/reader_player.dart';
import 'package:taahad/services/reminder_service.dart';
import 'package:taahad/state/app_state.dart';
import 'package:taahad/widgets/ask.dart';
import 'package:taahad/widgets/icons.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the whole app', (tester) async {
    final problems = <String>[];
    var where = 'start';
    final before = FlutterError.onError;
    FlutterError.onError = (d) {
      final line = d.exceptionAsString().split('\n').take(3).join(' ');
      problems.add('[$where] $line');
      debugPrint('JOURNEY PROBLEM [$where] ${d.toString().split('\n').take(14).join(' | ')}');
    };

    Future<void> wait([int ms = 700]) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    Future<bool> until(bool Function() ok, [int seconds = 15]) async {
      for (var i = 0; i < seconds * 5; i++) {
        if (ok()) return true;
        await wait(200);
      }
      return false;
    }

    Future<void> shot(String name) async {
      await wait(500);
      debugPrint('SHOT $name');
      await wait(1900);
    }

    bool on(Finder f) => f.evaluate().isNotEmpty;

    NavigatorState nav() =>
        tester.state<NavigatorState>(find.byType(Navigator).first);

    Size size() => tester.view.physicalSize / tester.view.devicePixelRatio;

    /// Scrolls (down, then back up) until [f] can really be touched.
    Future<Finder> reach(Finder f) async {
      for (final dy in [0.0, ...List.filled(16, -260.0), ...List.filled(22, 260.0)]) {
        if (dy != 0) {
          await tester.dragFrom(
              Offset(size().width / 2, size().height * 0.55), Offset(0, dy));
          await wait(260);
        }
        final hit = f.hitTestable();
        if (on(hit)) return hit.first;
      }
      throw 'not reachable: $f';
    }

    Future<void> tap(Object what, [int ms = 700]) async {
      final f = what is Finder ? what : find.text(what as String);
      await tester.tap(await reach(f), warnIfMissed: false);
      await wait(ms);
    }

    Future<void> home() async {
      nav().popUntil((r) => r.isFirst);
      await wait(600);
    }

    Future<void> step(String name, Future<void> Function() body) async {
      where = name;
      debugPrint('JOURNEY STEP $name');
      try {
        await body();
      } catch (e, s) {
        problems.add('[$name] ${'$e'.split('\n').first}');
        debugPrint('JOURNEY PROBLEM [$name] $e ${'$s'.split('\n').where((l) => l.contains('journey')).take(3).join(' < ')}');
        debugPrint('SHOT failed-${problems.length}');
        await wait(1500);
      }
    }

    await app.main();
    await wait(400);
    await shot('01-opening');
    await wait(7000);

    AppState st() => tester.element(find.byType(TaahadApp)).read<AppState>();
    Strings t() => st().t;

    // ---------------------------------------------------------------- start
    await step('welcome', () async {
      expect(find.byType(OnboardingPage), findsOneWidget);
      if (!t().isAr) await tap('العربية');
      await tap('English');
      expect(t().isAr, isFalse);
      await shot('02-welcome-en');
      await tap('العربية');
      await shot('02-welcome');
      await tap(t().getStarted);
    });
    await step('my name', () async {
      expect(find.text(t().nameTitle), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'أحمد');
      await wait(800);
      await shot('02-name');
      await tap(t().next);
      expect(st().userName, 'أحمد');
    });
    await step('nothing chosen gives a message', () async {
      await tap(t().next);
      expect(find.text(t().pickSomething), findsWidgets);
      await shot('03-message');
      await wait(3500);
      expect(find.text(t().pickSomething), findsNothing);
    });
    await step('choose what I know', () async {
      await tap(t().juzAmma);
      await tap(t().byJuz);
      await tap(t().bySurah);
      await shot('04-portion');
      await tap(find.textContaining(t().next).last);
    });
    await step('goal', () async {
      await tap(t().minutes(5));
      await shot('05-goal');
      await tap(t().startFirst, 2500);
      expect(find.byType(ShellPage), findsOneWidget);
      expect(st().portionVerses.length, 564);
      expect(st().settings.sessionLength, 10);
    });

    // ------------------------------------------------------------- revision
    Future<void> answer({required bool right}) async {
      final quiz = tester.widget<QuizPage>(find.byType(QuizPage));
      final chain = st().todayStat.answered;
      // The question on screen is the one whose options are all there.
      final q = quiz.questions.firstWhere((q) => q.options.every((o) => on(
          find.text(q.optionsAreSurahs ? t().surahName(int.parse(o)) : o))));
      final o = q.options[
          right ? q.correctIndex : (q.correctIndex + 1) % q.options.length];
      await tap(
          find.text(q.optionsAreSurahs ? t().surahName(int.parse(o)) : o).last);
      if (st().todayStat.answered != chain + 1) throw 'answer not counted';
      if (!on(find.text(right ? t().wellDone : t().notQuite))) {
        throw 'wrong feedback for ${right ? 'a right' : 'a wrong'} answer';
      }
    }

    Future<void> onward() async => tap(
        on(find.text(t().seeResults)) ? t().seeResults : t().next, 900);

    await step('start the first revision', () async {
      await shot('06-today-first');
      await tap(t().startFirst, 1200);
      expect(find.byType(QuizPage), findsOneWidget);
      await shot('07-question');
      await answer(right: true);
      await shot('08-right');
      await onward();
    });
    await step('X asks before leaving', () async {
      await tap(find.byIcon(Icons.close_rounded));
      expect(find.byType(BrandDialog), findsOneWidget);
      await shot('09-leave-dialog');
      await tap(t().keepGoing);
      expect(find.byType(BrandDialog), findsNothing);
      expect(find.byType(QuizPage), findsOneWidget);
    });
    await step('a wrong answer', () async {
      await answer(right: false);
      await shot('10-wrong');
      await onward();
    });
    await step('the rest of the session', () async {
      var guard = 0;
      while (on(find.byType(QuizPage)) && guard++ < 14) {
        await answer(right: true);
        await onward();
      }
      expect(find.byType(DayCompletePage), findsOneWidget);
      expect(st().doneToday, isTrue);
      await shot('11-day-complete');
    });
    await step('see the mistake and retry it', () async {
      await tap(t().seeMistakes(1), 1500);
      expect(find.byType(ResultsPage), findsOneWidget);
      await shot('12-results');
      await tap(t().retryN(1), 1200);
      await answer(right: true);
      await onward();
      expect(find.byType(ResultsPage), findsOneWidget);
      await tap(t().backToToday, 1200);
      expect(find.byType(ShellPage), findsOneWidget);
      expect(find.text(t().dotsMet), findsOneWidget);
      await shot('13-today-done');
    });
    await step('leaving half-way keeps the answers', () async {
      await home();
      await tap(t().navPractice);
      await tap(t().beforePrayer, 1200);
      final n = st().todayStat.answered;
      await answer(right: true);
      await onward();
      await tap(find.byIcon(Icons.close_rounded));
      await tap(t().leave, 1200);
      expect(find.byType(QuizPage), findsNothing);
      expect(st().todayStat.answered, n + 1);
    });

    // ------------------------------------------------------------- practice
    await step('practice tab', () async {
      await home();
      await tap(t().navPractice);
      await shot('14-practice');
    });
    await step('my mistakes', () async {
      await tap(t().myMistakes, 1200);
      if (on(find.byType(QuizPage))) await answer(right: true);
      await home();
    });
    await step('look-alikes', () async {
      await tap(t().similarVerses, 4000);
      await until(() => on(find.text(t().drillSimilar)));
      await shot('15-similar');
      await tap(t().drillSimilar, 1200);
      await answer(right: true);
      await home();
    });
    await step('page to its start', () async {
      await tap(t().pageToStart, 1500);
      await answer(right: true);
      await home();
    });
    await step('one surah: no question about which surah', () async {
      for (var i = 0; i < 20; i++) {
        final qs = st().buildSession(
            only: [for (var a = 1; a <= 40; a++) VerseRef(78, a)]);
        if (qs.isEmpty || qs.any((q) => q.optionsAreSurahs)) {
          throw 'asked which surah inside one surah';
        }
      }
    });
    await step('juz test', () async {
      await tap(t().juzTest, 1500);
      expect(find.byType(QuizPage), findsOneWidget);
      await answer(right: false);
      await home();
    });
    await step('a test between two friends, there and back', () async {
      final sent = <String>[];
      Sharing.intercept = (_, text) => sent.add(text);
      BuildContext ctx() => tester.element(find.byType(ShellPage));
      Future<void> receive() async {
        await home();
        openTaahadData(ctx(), Incoming.parse(sent.last));
        await wait(1500);
      }

      await tap(t().testsTitle, 1200);
      await shot('40-tests');
      await tap(t().prepareTest, 1200);
      await shot('41-prepare-scope');
      await tap(t().byPages);
      await tester.enterText(find.byType(TextField).first, '٥٨٢');
      await tester.enterText(find.byType(TextField).last, '590');
      await wait(400);
      await tap(t().number(5));
      await tap(t().next, 1200);
      await shot('42-prepare-questions');
      await tap(find.byIcon(Icons.close_rounded).first);
      await tap(find.byIcon(Icons.autorenew_rounded).first);
      await tap(t().addVerse, 1500);
      await tap(find.text(t().number(6)).last, 1200);
      await tap(t().next, 1200);
      await shot('43-prepare-words');
      await tap(t().preview, 2200);
      expect(find.byType(ParcelPage), findsOneWidget);
      await tap(find.byIcon(Icons.close_rounded).last, 1000);
      await tap(t().sendTest, 1200);
      if (sent.length != 1) throw 'test not sent';
      if (sent.last.contains(QuranSource.verse(78, 2))) {
        throw 'the file must not carry Quran text';
      }

      // The friend opens it.
      await st().setUserName('عمر');
      await receive();
      expect(find.text(t().preparedForYou('أحمد')), findsOneWidget);
      await wait(1200);
      await shot('44-invite');
      final due = {...st().cards}.length;
      await tap(t().bismillahStart, 1200);
      final qs = tester.widget<QuizPage>(find.byType(QuizPage)).questions;
      for (final (i, q) in qs.indexed) {
        // One right, the rest wrong: the gentle ending.
        final o = q.options[i == 0
            ? q.correctIndex
            : (q.correctIndex + 1) % q.options.length];
        await tap(find
            .text(q.optionsAreSurahs ? t().surahName(int.parse(o)) : o)
            .last);
        await onward();
      }
      await wait(1500);
      expect(find.byType(ParcelResultPage), findsOneWidget);
      expect(find.text(t().moreDefault), findsOneWidget);
      await shot('45-result-more');
      debugPrint('cards before $due after ${st().cards.length}');

      // He only sends the result.
      await tap(t().sendResultOnly, 1000);
      await shot('46-send-result');
      await tap(t().send, 1200);
      if (sent.length != 2) throw 'result not sent';

      // Then a test in return, with the result inside.
      await tap(t().sendTestBack('أحمد'), 1200);
      await tap(t().myOwn);
      await tap(t().next, 1200);
      await tap(t().next, 1200);
      expect(find.text(t().introBack), findsOneWidget);
      await shot('47-in-return');
      await tap(t().sendTest, 1200);
      if (sent.length != 3) throw 'test in return not sent';

      // The first one opens both.
      await st().setUserName('أحمد');
      final back = sent.removeLast();
      await receive();
      expect(find.text(t().solvedYours('عمر')), findsOneWidget);
      expect(find.text(t().correctOf(1, qs.length)), findsOneWidget);
      await shot('48-result-only');
      sent.add(back);
      await receive();
      await shot('49-result-and-test');
      await tap(t().startTheirs, 1200);
      var guard = 0;
      while (on(find.byType(QuizPage)) && guard++ < 25) {
        final all = tester.widget<QuizPage>(find.byType(QuizPage)).questions;
        final q = all[guard - 1];
        await tap(find
            .text(q.optionsAreSurahs
                ? t().surahName(int.parse(q.correctOption))
                : q.correctOption)
            .last);
        await onward();
      }
      await wait(1500);
      expect(find.text(t().goodHeading), findsOneWidget);
      await shot('50-result-good');
      await home();
      expect(st().parcels.length, 3);
      await tap(t().testsTitle, 1200);
      await shot('51-received');
      openTaahadData(tester.element(find.byType(TestsPage)),
          Incoming.parse('{"app":"other"}'));
      await wait(800);
      expect(find.text(t().notTaahadFile), findsWidgets);
      Sharing.intercept = null;
      await wait(4500);
      await home();
    });
    await step('page to page', () async {
      await tap(t().pageJoins, 1500);
      await shot('15b-joins');
      await tap(t().pageJoinsReveal, 700);
      await shot('15c-joins-shown');
      await tap(t().iKnewIt, 500);
      expect(find.text(t().pageJoinsReveal), findsOneWidget);
      await home();
    });
    await step('listening', () async {
      await tap(t().listening, 1500);
      await tap(t().reveal);
      await shot('16-listening');
      await tap(t().iKnewIt);
      await tap(t().reveal);
      await tap(t().iMissedIt);
      await home();
    });
    await step('hands free', () async {
      await tap(t().handsFree, 1200);
      await tap(t().seconds(4));
      await tap(t().handsStart, 3000);
      await shot('17-hands-free');
      await tap(t().stop);
      await home();
    });
    await step('new hifz, all three steps', () async {
      await tap(t().newHifz, 1200);
      await tap(t().edit, 1200);
      await shot('18-surah-list');
      await tap(t().surahName(3), 1200);
      await tap(t().listenThree, 2500);
      await tap(t().stop);
      await tap(t().next);
      for (var i = 1; i <= 3; i++) {
        await tap(t().readOnce(i));
      }
      await shot('19-recite');
      await tap(t().revealToCheck);
      await tap(t().iKnewIt, 1000);
      expect(st().newHifzStart(3), 4);
      await home();
    });

    // --------------------------------------------------------------- mushaf
    await step('mushaf tab and its lists', () async {
      await tap(t().navMushaf, 2500);
      await shot('20-mushaf-index');
      await tap(t().juzTab);
      await tap(t().hizbTab);
      await tap(t().bookmarksTab);
      await tap(t().surahsTab);
    });
    await step('search', () async {
      await tap(find.text(t().searchQuran).first, 1200);
      await tester.enterText(find.byType(TextField).first, 'علم القرآن');
      await wait(1500);
      await shot('21-search');
      expect(find.textContaining(t().surahName(55)), findsWidgets);
      await home();
    });
    await step('start and end a khatma', () async {
      await tap(t().khatmaStart, 1000);
      await shot('22-khatma-sheet');
      await tap(t().khatmaIn(30), 1200);
      expect(st().khatmaDays, 30);
      await tap(find.byIcon(Icons.more_horiz_rounded));
      await shot('23-menu');
      await tap(t().khatmaStop, 1000);
      expect(find.byType(BrandDialog), findsOneWidget);
      await shot('24-khatma-dialog');
      await tap(find.descendant(
          of: find.byType(BrandDialog), matching: find.text(t().khatmaStop)));
      expect(st().khatmaDays, 0);
    });
    Future<void> reader(int page) async {
      nav().push(MaterialPageRoute(builder: (_) => MushafPage(startPage: page)));
      await wait(7000);
    }

    await step('reader, lens and player', () async {
      await reader(562);
      await tap(t().lensName, 900);
      final lens = st().mushafColours;
      await tap(t().lensName, 900);
      expect(st().mushafColours, isNot(lens));
      await tap(find.byType(SoundIcon).first, 5000);
      final player = ReaderPlayer.instance;
      expect(player.playing, isTrue);
      await shot('25-reader-playing');
      await tap(find.byType(SoundIcon).last);
      expect(player.active && player.paused, isTrue);
      final v = player.current;
      await shot('26-reader-paused');
      await tap(find.byType(SoundIcon).last);
      expect(player.playing, isTrue);
      expect(player.current, v);
      await tap(find.textContaining('الآية ').last, 1200);
      await shot('27-recitation-options');
      await tap(t().repeatTimes(3));
      expect(player.repeat, 3);
      nav().pop();
      await wait();
      // A tap on the page puts the bar away and keeps the verse.
      await tester.tapAt(Offset(size().width / 2, size().height * 0.4));
      await wait();
      expect(player.active, isFalse);
      expect(player.current, isNotNull);
      await tap(find.byType(SoundIcon).first);
      expect(player.playing, isTrue);
      expect(player.repeat, 3);
      player.setRepeat(1);
    });
    await step('swipe pages', () async {
      ReaderPlayer.instance.stop();
      final a = st().lastPage;
      await tester.fling(find.byType(PageView).first, const Offset(300, 0), 1200);
      await wait(1500);
      expect(st().lastPage, isNot(a));
    });
    await step('slide to a page', () async {
      await reader(300);
      await tester.tapAt(tester.getCenter(find.byType(MushafPage)));
      await wait(600);
      expect(find.byType(Slider), findsNothing);
      await tap(find.text(t().number(300)), 800);
      expect(find.byType(Slider), findsOneWidget);
      await shot('27-page-slider');
      final box = tester.getRect(find.byType(Slider));
      // Right to left: a quarter from the right is about page 150.
      final finger = await tester.startGesture(box.center);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(box.width / 40, 0));
        await wait(40);
      }
      await finger.up();
      await wait(2500);
      final at = st().lastPage;
      debugPrint('slid to $at');
      if (at < 100 || at > 220) throw 'slid to $at';
      await shot('27-page-slider-moved');
      await tester.tapAt(tester.getCenter(find.byType(MushafPage)));
      await wait(600);
      expect(find.byType(Slider), findsNothing);
      // A verse can still be pressed once the page rests.
      await tester.longPressAt(tester.getCenter(find.byType(MushafPage)));
      await wait(1200);
      expect(find.byType(BottomSheet), findsOneWidget);
      nav().pop();
      await wait(800);
    });
    await step('go to a surah and verse', () async {
      await tap(find.byIcon(Icons.expand_more_rounded).first, 1500);
      await shot('28-go-to');
      await home();
    });
    await step('what a hadith means', () async {
      final ctx = nav().context;
      showHadith(ctx, 5907);
      await wait(1500);
      expect(find.text(t().hadithMeaning), findsOneWidget);
      await shot('28b-hadith');
      nav().pop();
      await wait();
    });
    await step('verse panel, every tafsir', () async {
      await reader(562);
      // Long press on the page itself opens the verse under the finger.
      await tester.longPressAt(Offset(size().width / 2, size().height * 0.5));
      await wait(1500);
      expect(find.text(t().tafsirTitle), findsOneWidget);
      nav().pop();
      await wait();
      final ctx = tester.element(find.byType(MushafPage));
      verseSheet(ctx, const VerseRef(67, 1));
      await wait(1500);
      await shot('29-verse');
      for (final b in TafsirData.books) {
        final chip = find.widgetWithText(ChoiceChip, b.ar).first;
        await tester.ensureVisible(chip);
        await wait(300);
        await tester.tap(chip);
        await wait(900);
        expect(st().tafsirBook, b.id);
        final text = await TafsirData.read(b.id, const VerseRef(67, 1));
        if (text.text.isEmpty) throw 'no text in ${b.id}';
        if (b.id == 'mukhtasar') await shot('29c-mukhtasar');
      }
      await tap(t().copy, 600);
      // On to the next verse, over a page's end, and back.
      expect(find.textContaining(t().verseRef(const VerseRef(67, 1))),
          findsWidgets);
      final rtl = t().isAr ? 1.0 : -1.0;
      // On the verse itself: the row of tafsirs scrolls by itself.
      final on = tester.getTopLeft(find.byType(BottomSheet)) +
          Offset(size().width / 2, 90);
      await tester.flingFrom(
          on, Offset(260 * rtl, 0), 1400);
      await wait(900);
      expect(find.textContaining(t().verseRef(const VerseRef(67, 2))),
          findsWidgets);
      await shot('29b-verse-swiped');
      await tester.flingFrom(
          on, Offset(-260 * rtl, 0), 1400);
      await wait(900);
      await tap(t().bookmark);
      expect(st().isBookmarked(const VerseRef(67, 1)), isTrue);
      await tap(t().repeatRange, 1200);
      await shot('30-range');
      await tap(t().rangeSurah);
      await tap(t().recite, 4000);
      expect(ReaderPlayer.instance.rangeEnd, const VerseRef(67, 30));
      ReaderPlayer.instance.stop();
      await home();
      await tap(t().navMushaf);
      await tap(t().bookmarksTab);
      await shot('31-bookmarks');
      await tap(t().surahsTab);
    });

    // -------------------------------------------------------------- my hifz
    await step('my hifz', () async {
      await home();
      await tap(t().navHifz);
      await shot('32-hifz');
      if (on(find.text(t().startWithThem))) {
        await tap(t().startWithThem, 1200);
        expect(find.byType(QuizPage), findsOneWidget);
        await home();
      }
      final tile = find.text(t().number(590));
      await tester.ensureVisible(tile);
      await wait();
      await tester.tapAt(tester.getCenter(tile));
      await wait(1500);
      expect(find.byType(MushafPage), findsOneWidget);
      await home();
    });
    await step('hifz pages', () async {
      await tap(t().wallTitle, 1500);
      await shot('33-wall');
      await home();
      await tap(t().howTitle, 1500);
      await home();
      await tap(t().moreStats, 1500);
      await shot('34-stats');
      await tap(t().weekReport, 1500);
      await shot('35-week');
      await home();
      await tap(t().memorizingNow, 1500);
      await shot('36-choices');
      await tap(t().surahName(1));
      expect(st().settings.memorizing, 1);
    });

    // ------------------------------------------------------------- settings
    Future<void> settings() async {
      await home();
      await tap(t().navToday);
      await tap(find.byIcon(Icons.tune_rounded), 1200);
    }

    await step('settings: styles, light and dark', () async {
      await settings();
      await shot('37-settings');
      for (final s in [AppStyle.mushaf, AppStyle.minimal, AppStyle.teal]) {
        await tap(t().styleName(s));
        expect(st().settings.style, s);
      }
    });
    await step('settings: language', () async {
      await tap('English', 1200);
      expect(t().isAr, isFalse);
      await tap('العربية', 1200);
      expect(t().isAr, isTrue);
    });
    await step('settings: reminders', () async {
      await tap(t().dailyReminder, 2500);
      expect(st().settings.reminderOn, isTrue);
      await wait(1500);
      expect(await ReminderService.pending(), greaterThan(5));
      expect(find.text(t().noneScheduled), findsNothing);
      await reach(find.text(t().testReminder));
      await shot('38-reminders');
      await tap(t().testReminder, 1500);
      await tap(t().reminderTime, 1500);
      await shot('39-time');
      nav().pop();
      await wait();
    });
    await step('settings: reciter and city', () async {
      await tap(t().reciterTitle, 1200);
      await shot('40-reciter');
      nav().pop();
      await wait();
      await tap(t().prayerCity, 1200);
      await shot('41-city');
      nav().pop();
      await wait();
    });
    await step('settings: save the Mushaf, pause, go on, remove', () async {
      final d = MushafDownload.instance;
      await tap(t().download, 800);
      expect(d.running || d.done, isTrue);
      // The whole card in view.
      await tester.ensureVisible(find.text(t().offlineTitle));
      await wait(300);
      await shot('40b-saving');
      // A fast line may have finished by now.
      if (d.running) {
        await tap(t().offlinePause, 600);
        expect(d.state, DownloadState.paused);
        final n = d.saved!;
        expect(n, greaterThan(0));
        await shot('40c-paused');
        await tap(t().offlineResume, 1000);
        for (var i = 0; i < 40 && d.saved! <= n; i++) {
          await wait(500);
        }
        expect(d.saved, greaterThan(n));
        await shot('40d-notice');
        await wait(2500);
        d.pause();
        await wait(600);
      }
      await tap(t().remove, 1200);
      await shot('40e-remove');
      await tap(find.descendant(
          of: find.byType(BrandDialog), matching: find.text(t().remove)));
      await wait(1500);
      expect(d.saved, lessThan(5));
      await shot('40f-removed');
    });
    await step('settings: a widget onto the home screen', () async {
      await tap(t().widgetsTitle, 2500);
      expect(find.byType(WidgetsPage), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(HomeWidget.names.length));
      await shot('41b-widgets');
      expect(await HomeWidget.canPin(), isTrue);
      await tester.longPress(find.byKey(const ValueKey('widget-today')));
      // Android's window is in front: no frames are asked for meanwhile.
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      debugPrint('SHOT 41c-pin');
      await Future<void>.delayed(const Duration(seconds: 5));
      await wait();
      nav().pop();
      await wait();
    });
    await step('settings: file for a teacher', () async {
      await tap(t().teacherFile, 1200);
      expect(find.byType(BrandDialog), findsOneWidget);
      await shot('42-teacher');
      await tap(t().cancel);
    });

    // ----------------------------------------------- every pop-up in the dark
    await step('dark mode', () async {
      await settings();
      await tap(t().themeDark, 1200);
      expect(st().settings.themeMode, ThemeMode.dark);
      await tap(t().reminderTime, 1500);
      await shot('50-dark-time');
      nav().pop();
      await wait();
      await tap(t().resetProgress, 1200);
      await shot('51-dark-reset');
      await tap(t().cancel);
      expect(st().cards, isNotEmpty);
      await tap(t().reciterTitle, 1200);
      await shot('52-dark-reciter');
      nav().pop();
      await wait();
    });
    await step('dark mode: quiz dialog, options, message', () async {
      await home();
      await tap(t().navPractice);
      await tap(t().beforePrayer, 1200);
      await answer(right: true);
      await onward();
      await tap(find.byIcon(Icons.close_rounded));
      await shot('53-dark-leave');
      await tap(t().leave, 1000);
      await tap(t().navMushaf);
      await tap(t().khatmaStart, 1000);
      await tap(t().khatmaIn(30), 1200);
      await tap(find.byIcon(Icons.more_horiz_rounded));
      await shot('54-dark-menu');
      await tap(t().khatmaStop, 900);
      await tap(find.descendant(
          of: find.byType(BrandDialog), matching: find.text(t().khatmaStop)));
      await reader(562);
      ReaderPlayer.instance.start(const VerseRef(67, 1));
      await wait(2500);
      recitationOptions(tester.element(find.byType(MushafPage)));
      await wait(1000);
      await shot('55-dark-options');
      nav().pop();
      await wait();
      verseSheet(tester.element(find.byType(MushafPage)), const VerseRef(67, 2));
      await wait(1500);
      await shot('56-dark-verse');
      ReaderPlayer.instance.stop();
      nav().pop();
      await wait(600);
      notify(ScaffoldMessenger.of(tester.element(find.byType(MushafPage))),
          t().offlineOffer,
          action: t().download);
      await shot('57-dark-message');
      await home();
    });
    // ------------------------------------------------- what is kept, and reset
    await step('everything is still there after closing the app', () async {
      final again = await AppState.load();
      expect(again.portionVerses.length, st().portionVerses.length);
      expect(again.cards.length, st().cards.length);
      expect(again.todayStat.answered, st().todayStat.answered);
      expect(again.settings.themeMode, ThemeMode.dark);
      expect(again.bookmarks, contains(const VerseRef(67, 1)));
      expect(again.settings.reminderOn, isTrue);
      expect(QuranSource.verseCount(2), 286);
    });
    await step('reset', () async {
      await settings();
      await tap(t().themeLight, 1000);
      await tap(t().resetProgress, 1200);
      await shot('58-reset');
      await tap(t().reset, 1500);
      expect(st().cards, isEmpty);
      expect(st().portionVerses, isNotEmpty);
      await shot('59-reset-done');
      await home();
    });

    FlutterError.onError = before;
    debugPrint('JOURNEY RESULT ${problems.length} problems');
    for (final p in problems) {
      debugPrint('JOURNEY LIST $p');
    }
    expect(problems, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 25)));
}
