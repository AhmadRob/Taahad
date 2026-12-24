// The page turn, version against version, in one app on one machine (CI
// only, never shipped). The finger is played by the app itself.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:taahad/app.dart';
import 'package:taahad/data/mushaf_data.dart';
import 'package:taahad/data/quran_source.dart';
import 'package:taahad/models/portion.dart';
import 'package:taahad/pages/mushaf_page.dart';
import 'package:taahad/state/app_state.dart';

final _what = ValueNotifier<int>(0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await QuranSource.init();
  final state = await AppState.load();
  await state.seedDemo(lang: 'ar', dark: false, part: 8);
  await MushafData.load();
  await state.setPortion(Portion(juz: {for (var j = 1; j <= 30; j++) j}));
  await state.setAskedOffline();
  runApp(ChangeNotifierProvider.value(
      value: state,
      child: TaahadApp(
          demoHome: ValueListenableBuilder<int>(
              valueListenable: _what,
              builder: (_, n, __) => n == 0
                  ? const Scaffold()
                  : MushafPage(key: ValueKey(n), startPage: 100 + n * 14)))));
  await _run();
}

Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

Future<void> _swipe() async {
  final b = WidgetsBinding.instance;
  final size = b.platformDispatcher.views.first.physicalSize /
      b.platformDispatcher.views.first.devicePixelRatio;
  var at = Offset(size.width * 0.25, size.height * 0.5);
  var time = Duration(microseconds: Timeline.now);
  b.handlePointerEvent(PointerDownEvent(pointer: 7, position: at, timeStamp: time));
  final step = Offset(size.width * 0.06, 0);
  for (var i = 0; i < 9; i++) {
    await _wait(16);
    at += step;
    time += const Duration(milliseconds: 16);
    b.handlePointerEvent(PointerMoveEvent(
        pointer: 7, position: at, delta: step, timeStamp: time));
  }
  b.handlePointerEvent(PointerUpEvent(pointer: 7, position: at, timeStamp: time));
}

Future<void> _run() async {
  final names = ['before', 'none', 'both', 'both-noink'];
  final build = {for (final n in names) n: <int>[]};
  final raster = {for (final n in names) n: <int>[]};
  final windows = <(String, int, int)>[];
  WidgetsBinding.instance.addTimingsCallback((l) {
    for (final FrameTiming f in l) {
      final at = f.timestampInMicroseconds(FramePhase.buildStart);
      for (final (n, a, z) in windows) {
        if (at >= a && at <= z) {
          build[n]!.add(f.buildDuration.inMicroseconds);
          raster[n]!.add(f.rasterDuration.inMicroseconds);
        }
      }
    }
  });
  await _wait(20000);
  MushafPage.softTurn = true;
  var screen = 0;
  for (var round = 0; round < 5; round++) {
    for (var k = 0; k < names.length; k++) {
      final n = names[(k + round) % names.length];
      MushafPage.warmUp = switch (n) { 'before' => 1, 'none' => 0, _ => 2 };
      MushafPage.ink = n != 'both-noink';
      _what.value = ++screen;
      await _wait(6000);
      for (var i = 0; i < 8; i++) {
        final a = Timeline.now;
        await _swipe();
        await _wait(450);
        if (i > 0) windows.add((n, a, Timeline.now));
        await _wait(1500);
      }
    }
  }
  await _wait(2000);
  for (final n in names) {
    for (final (what, m) in [('build', build), ('raster', raster)]) {
      final v = m[n]!..sort();
      if (v.isEmpty) continue;
      double at(double q) => v[((v.length - 1) * q).round()] / 1000;
      debugPrint('BENCH $n $what frames=${v.length} '
          'median=${at(.5).toStringAsFixed(1)} p90=${at(.9).toStringAsFixed(1)} '
          'p99=${at(.99).toStringAsFixed(1)} worst=${(v.last / 1000).toStringAsFixed(1)}');
    }
  }
  debugPrint('BENCH done');
}
