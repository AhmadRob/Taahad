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
  int _played = 0;
  bool get active => current != null;
  StreamSubscription<ProcessingState>? _sub;

  void start(VerseRef from) {
    _sub ??= Recitation.player.processingStateStream.listen(_onState);
    current = from;
    _played = 0;
    notifyListeners();
    Recitation.play(from);
  }

  void setRepeat(int n) {
    repeat = n;
    notifyListeners();
  }

  Future<void> stop() async {
    current = null;
    notifyListeners();
    await Recitation.stop();
  }

  void next() {
    final c = current;
    if (c == null) return;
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
