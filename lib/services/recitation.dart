import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/quran_source.dart';
import '../models/verse_ref.dart';

/// Plays one verse, streamed (Mishary Alafasy).
class Recitation {
  Recitation._();

  static AudioPlayer? _player;
  static AudioPlayer get player => _player ??= AudioPlayer();

  static VerseRef? _current;
  static VerseRef? get current => _current;

  static Stream<PlayerState> get state => player.playerStateStream;

  static Future<void> play(VerseRef v) async {
    try {
      _current = v;
      await player.setUrl(QuranSource.audioUrl(v.surah, v.ayah));
      player.play(); // completes when playback ends; don't wait for it
    } catch (e) {
      debugPrint('Recitation failed: $e');
    }
  }

  static Future<void> stop() async {
    _current = null;
    try {
      await _player?.stop();
    } catch (_) {}
  }
}
