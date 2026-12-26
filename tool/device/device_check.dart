// A separate entry point for the emulator check in CI (never shipped):
// sample data, a real reminder a few seconds ahead, then a few screens.
import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taahad/app.dart';
import 'package:taahad/data/mushaf_data.dart';
import 'package:taahad/data/quran_source.dart';
import 'package:taahad/data/tafsir_data.dart';
import 'package:taahad/models/portion.dart';
import 'package:taahad/models/verse_ref.dart';
import 'package:taahad/pages/hifz_wall_page.dart';
import 'package:taahad/pages/home_page.dart';
import 'package:taahad/pages/mushaf_page.dart';
import 'package:taahad/pages/progress_page.dart';
import 'package:taahad/pages/quran_search_page.dart';
import 'package:taahad/pages/settings_page.dart';
import 'package:taahad/pages/shell_page.dart';
import 'package:taahad/services/reader_player.dart';
import 'package:taahad/services/now_playing.dart';
import 'package:taahad/services/page_fonts.dart';
import 'package:taahad/services/reminder_service.dart';
import 'package:taahad/state/app_state.dart';
import 'package:taahad/widgets/tafsir_section.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await QuranSource.init();
  final state = await AppState.load();
  await ReminderService.init();
  await state.seedDemo(lang: 'ar', dark: false, part: 8);
  await MushafData.load();
  // The heaviest case: someone who knows the whole Quran.
  await state.setPortion(Portion(juz: {for (var j = 1; j <= 30; j++) j}));
  debugPrint('CHECK allowed=${await ReminderService.allowed()} '
      'exact=${await ReminderService.exact()}');
  debugPrint('CHECK daily=${await state.setReminder(on: true, hour: 20, minute: 30)}');
  await state.refreshToday();
  await ReminderService.replaceOnce([777], [
    DatedReminder(777, DateTime.now().add(const Duration(seconds: 25)),
        state.t.reminderTitle, 'SCHEDULED'),
  ]);
  debugPrint('CHECK pending=${await ReminderService.pending()} '
      'error=${ReminderService.lastError} next=${state.nextDailyReminder}');
  debugPrint('CHECK shown=${await ReminderService.test(state.t.reminderTitle, 'NOW')}');
  await state.setPrayer(city: 6);
  runApp(ChangeNotifierProvider.value(
      value: state, child: const TaahadApp(demoHome: _Tour())));
  await NowPlaying.init(state);
}

class _Tour extends StatefulWidget {
  const _Tour();
  @override
  State<_Tour> createState() => _TourState();
}

class _TourState extends State<_Tour> {
  int _i = 0;

  /// When pages were moving, on the clock of the frame times.
  final _moves = <(int, int)>[];
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) _moves.add((Timeline.now, 1 << 62));
    if (n is ScrollEndNotification && _moves.isNotEmpty) {
      _moves.add((_moves.removeLast().$1, Timeline.now));
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    if (const bool.fromEnvironment('LAG')) {
      Timer(const Duration(seconds: 15), () async {
        try {
          await _lag();
        } catch (e) {
          debugPrint('CHECK lag stopped: $e');
        }
        debugPrint('CHECK lag end');
      });
      return;
    }
    Timer(const Duration(seconds: 50), () {
      setState(() => _i = 1);
      Timer(const Duration(seconds: 8),
          () => ReaderPlayer.instance.start(const VerseRef(67, 3)));
      Timer(const Duration(seconds: 18), () {
        final p = ReaderPlayer.instance;
        debugPrint('CHECK playing=${p.playing} verse=${p.current}');
        p.setRepeat(3);
        p.pause();
        debugPrint('CHECK paused active=${p.active} playing=${p.playing}');
      });
      Timer(const Duration(seconds: 26), () {
        final p = ReaderPlayer.instance;
        final was = p.current;
        p.resume();
        debugPrint('CHECK resumed same=${p.current == was} repeat=${p.repeat}');
      });
      // Frame times while the script swipes through pages.
      final build = <int>[], raster = <int>[];
      final restBuild = <int>[], restRaster = <int>[];
      final work = <(int, String)>[], heavy = <String>[];
      void timings(List<FrameTiming> l) {
        for (final f in l) {
          final at = f.timestampInMicroseconds(FramePhase.buildStart);
          final moving = _moves.any((m) => at >= m.$1 && at <= m.$2);
          if (moving && f.buildDuration.inMilliseconds > 16) {
            final end = f.timestampInMicroseconds(FramePhase.buildFinish);
            final start = _moves.lastWhere((m) => at >= m.$1).$1;
            heavy.add('${f.buildDuration.inMilliseconds}ms at +${(at - start) ~/ 1000}: '
                '${[
              for (final w in work)
                if (w.$1 >= at - 40000 && w.$1 <= end) w.$2
            ].join(', ')}');
          }
          (moving ? build : restBuild).add(f.buildDuration.inMicroseconds);
          (moving ? raster : restRaster).add(f.rasterDuration.inMicroseconds);
        }
      }

      Timer(const Duration(seconds: 34), () {
        ReaderPlayer.instance.stop();
        PageFonts.trace = (what) => work.add((Timeline.now, what));
        WidgetsBinding.instance.addTimingsCallback(timings);
        debugPrint('CHECK swipe-now');
      });
      Timer(const Duration(seconds: 84), () {
        WidgetsBinding.instance.removeTimingsCallback(timings);
        PageFonts.trace = null;
        String line(String n, List<int> v) {
          v.sort();
          if (v.isEmpty) return '$n none';
          int at(double q) => v[((v.length - 1) * q).round()] ~/ 100;
          return '$n frames=${v.length} median=${at(0.5) / 10} '
              'p90=${at(0.9) / 10} p99=${at(0.99) / 10} worst=${v.last ~/ 100 / 10}ms '
              'over16=${v.where((x) => x > 16000).length} '
              'total=${v.fold(0, (a, b) => a + b) ~/ 1000}ms';
        }

        for (final h in heavy) {
          debugPrint('CHECK heavy $h');
        }
        debugPrint('CHECK moves=${_moves.length} ${line('build', build)}');
        debugPrint('CHECK rest ${line('build', restBuild)}');
        debugPrint('CHECK rest ${line('raster', restRaster)}');
        debugPrint('CHECK ${line('raster', raster)}');
        setState(() => _i = 2);
      });
    });
  }

  /// Touches every screen the way a hand does, and prints how long the app
  /// was held up after each touch (the longest frame, in milliseconds).
  Future<void> _lag() async {
    final frames = <int>[];
    void note(List<FrameTiming> l) =>
        frames.addAll([for (final f in l) f.buildDuration.inMicroseconds]);
    WidgetsBinding.instance.addTimingsCallback(note);
    Future<void> step(String name, FutureOr<void> Function() act,
        [int ms = 1600]) async {
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      frames.clear();
      // Also what is done between frames: how late a clock of 4 ms rings.
      final holds = <(int, int)>[]; // how long, and when after the touch
      final clock = Stopwatch()..start();
      var last = 0;
      final tick = Timer.periodic(const Duration(milliseconds: 4), (_) {
        final now = clock.elapsedMilliseconds;
        if (now - last > 12) holds.add((now - last - 4, last));
        last = now;
      });
      await act();
      await Future<void>.delayed(Duration(milliseconds: ms + 1100));
      tick.cancel();
      frames.sort();
      holds.sort((a, b) => b.$1 - a.$1);
      debugPrint('CHECK lag $name: longest frame '
          '${frames.isEmpty ? 0 : frames.last ~/ 100 / 10}ms, held ${holds.take(4).map((h) => '${h.$1}@${h.$2}').join(' ')}, '
          'over16=${frames.where((x) => x > 16000).length}/${frames.length}');
    }

    /// Presses the first widget of this kind on the screen in front.
    var pointer = 900;
    void press(String kind, {bool long = false}) {
      RenderBox? box;
      void look(Element e) {
        if (e.widget is Offstage && (e.widget as Offstage).offstage) return;
        if (e.widget.runtimeType.toString() == kind) {
          final b = e.renderObject;
          // The last one is on the screen in front.
          if (b is RenderBox && b.hasSize) {
            final c = b.localToGlobal(b.size.center(Offset.zero));
            if ((Offset.zero & MediaQuery.sizeOf(context)).contains(c)) box = b;
          }
        }
        e.visitChildren(look);
      }

      WidgetsBinding.instance.rootElement!.visitChildren(look);
      if (box == null) return debugPrint('CHECK lag no $kind');
      final at = box!.localToGlobal(box!.size.center(Offset.zero));
      final view = View.of(context).viewId;
      final id = ++pointer;
      GestureBinding.instance.handlePointerEvent(
          PointerDownEvent(pointer: id, position: at, viewId: view));
      Timer(Duration(milliseconds: long ? 700 : 60), () {
        GestureBinding.instance.handlePointerEvent(
            PointerUpEvent(pointer: id, position: at, viewId: view));
      });
    }

    setState(() => _i = 0);
    await step('settling', () {}, 2500);
    for (var i = 1; i <= 4; i++) {
      await step('tab ${i % 4}', () => ShellPage.tab.value = i % 4);
    }
    if (!mounted) return;
    await step('start a session', () => HomePage.startSession(context));
    for (var i = 1; i <= 4; i++) {
      await step('answer $i', () => press('_OptionTile'));
      await step('next $i', () => press('FilledButton'));
    }
    if (!mounted) return;
    final nav = Navigator.of(context);
    await step('leave the session', nav.pop);
    await step('search opens', () {
      nav.push(MaterialPageRoute<void>(builder: (_) => const QuranSearchPage()));
    });
    await step('search two letters', () {
      debugPrint('CHECK lag found ${QuranSearch.verses('رحم').length}');
    });
    await step('search closes', nav.pop);
    await step('wall', () {
      nav.push(MaterialPageRoute<void>(builder: (_) => const HifzWallPage()));
    });
    await step('wall closes', nav.pop);
    await step('progress', () {
      nav.push(MaterialPageRoute<void>(builder: (_) => const ProgressPage()));
    });
    await step('progress closes', nav.pop);
    await step('tafsir of al-Baqarah', () async {
      await TafsirData.read('kathir', const VerseRef(2, 255));
    });

    // Swiping from verse to verse, on the long tafsir.
    if (!mounted) return;
    await context.read<AppState>().setTafsirBook('kathir');
    await step('reader opens', () {
      nav.push(MaterialPageRoute<void>(
          builder: (_) => const MushafPage(startPage: 42)));
    }, 3000);
    await step('verse opens', () => press('MushafPageView', long: true), 2500);
    final view = View.of(context);
    final size = view.physicalSize / view.devicePixelRatio;
    var panels = 0;
    void count(Element e) {
      if (e.widget is TafsirSection) panels++;
      e.visitChildren(count);
    }

    WidgetsBinding.instance.rootElement!.visitChildren(count);
    debugPrint('CHECK lag verse panels built: $panels');
    for (var i = 1; i <= 6; i++) {
      await step('verse swipe $i', () async {
        final id = ++pointer;
        // High on the panel, on the verse itself; to the right is onward.
        final from = Offset(size.width * 0.2, size.height * 0.5);
        GestureBinding.instance.handlePointerEvent(PointerDownEvent(
            pointer: id, position: from, viewId: view.viewId));
        final clock = Stopwatch()..start();
        for (var k = 1; k <= 12; k++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          GestureBinding.instance.handlePointerEvent(PointerMoveEvent(
              timeStamp: clock.elapsed,
              pointer: id,
              position: from + Offset(size.width * 0.05 * k, 0),
              delta: Offset(size.width * 0.05, 0),
              viewId: view.viewId));
        }
        GestureBinding.instance.handlePointerEvent(PointerUpEvent(
            timeStamp: clock.elapsed,
            pointer: id,
            position: from + Offset(size.width * 0.6, 0),
            viewId: view.viewId));
      });
    }
  }

  @override
  Widget build(BuildContext context) => switch (_i) {
        0 => const ShellPage(),
        1 => NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: const MushafPage(startPage: 562)),
        _ => const SettingsPage(),
      };
}
