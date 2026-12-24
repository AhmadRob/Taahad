import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import 'recitation.dart';

/// Continuous recitation in the Mushaf reader: verse after verse, each
/// repeated [repeat] times (for memorizing), until stopped.
class ReaderPlayer extends ChangeNotifier {
  ReaderPlayer._();
  static final instance = ReaderPlayer._();

  VerseRef? current;
  int repeat = 1;
  double speed = 1.0;

  /// Repeat a stretch: from [rangeStart] to [rangeEnd], [rangeLoops] times
  /// (0 = until stopped).
  VerseRef? rangeStart, rangeEnd;
  int rangeLoops = 0;
  int _loopsDone = 0;

  void playRange(VerseRef from, VerseRef to, int loops) {
    rangeStart = from;
    rangeEnd = to;
    rangeLoops = loops;
    _loopsDone = 0;
    start(from);
  }

  Future<void> setSpeed(double s) async {
    speed = s;
    notifyListeners();
    await Recitation.player.setSpeed(s);
  }
  int _played = 0;

  /// On the page and in its bar (playing or paused).
  bool get active => current != null && !hidden;

  /// Sound is on.
  bool get playing => active && !paused;

  bool paused = false;

  /// Put away by a tap elsewhere: silent, but the verse, stretch, repeats
  /// and speed are kept, so it can go on from the same place.
  bool hidden = false;

  Future<void> pause() async {
    if (current == null || paused) return;
    paused = true;
    notifyListeners();
    await Recitation.pause();
  }

  void resume() {
    final c = current;
    if (c == null) return;
    paused = hidden = false;
    notifyListeners();
    // Something else was played meanwhile: start the verse again.
    if (Recitation.current != Recitation.verseKey(c)) {
      start(c);
    } else {
      Recitation.resume();
    }
  }

  void toggle() => paused ? resume() : pause();

  Future<void> putAway() async {
    if (!active) return;
    paused = hidden = true;
    notifyListeners();
    await Recitation.pause();
  }

  StreamSubscription<ProcessingState>? _sub;

  void start(VerseRef from) {
    _sub ??= Recitation.player.processingStateStream.listen(_onState);
    current = from;
    paused = hidden = false;
    _played = 0;
    notifyListeners();
    Recitation.play(from).then((_) => Recitation.player.setSpeed(speed));
  }

  void setRepeat(int n) {
    repeat = n;
    notifyListeners();
  }

  Future<void> stop() async {
    current = null;
    paused = hidden = false;
    rangeStart = rangeEnd = null;
    notifyListeners();
    await Recitation.stop();
  }

  void next() {
    final c = current;
    if (c == null) return;
    if (rangeEnd != null && c == rangeEnd) {
      _loopsDone++;
      if (rangeLoops == 0 || _loopsDone < rangeLoops) {
        start(rangeStart!);
      } else {
        stop();
      }
      return;
    }
    final n = _after(c);
    if (n == null) {
      stop();
      return;
    }
    start(n);
  }

  void previous() {
    final c = current;
    if (c == null) return;
    if (c.ayah > 1) {
      start(VerseRef(c.surah, c.ayah - 1));
    } else if (c.surah > 1) {
      start(VerseRef(c.surah - 1, QuranSource.verseCount(c.surah - 1)));
    }
  }

  static VerseRef? _after(VerseRef v) {
    if (v.ayah < QuranSource.verseCount(v.surah)) {
      return VerseRef(v.surah, v.ayah + 1);
    }
    if (v.surah < 114) return VerseRef(v.surah + 1, 1);
    return null;
  }

  void _onState(ProcessingState s) {
    final c = current;
    if (c == null || s != ProcessingState.completed) return;
    // Only react to the verse this player started.
    if (Recitation.current != Recitation.verseKey(c)) return;
    _played++;
    if (_played < repeat) {
      Recitation.play(c);
    } else {
      next();
    }
  }
}
