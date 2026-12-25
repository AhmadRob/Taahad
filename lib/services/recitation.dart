import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/quran_source.dart';
import '../models/verse_ref.dart';

/// Streams recitation (Mishary Alafasy): one verse, or a whole surah.
class Recitation {
  Recitation._();

  static AudioPlayer? _player;
  static AudioPlayer get player => _player ??= AudioPlayer();

  /// What is playing: 'v:2:255' for a verse, 's:18' for a surah.
  static final nowPlaying = ValueNotifier<String?>(null);
  static String? get current => nowPlaying.value;

  /// A drill that plays by itself, verse after verse with silences between
  /// (hands-free): how to go on with it and how to hold it. The phone's
  /// controls act on the drill, and it stays "playing" through a silence.
  static ({VoidCallback play, VoidCallback pause})? session;
  static final sessionPlaying = ValueNotifier<bool>(false);

  static String verseKey(VerseRef v) => 'v:${v.surah}:${v.ayah}';
  static String surahKey(int s) => 's:$s';

  static Stream<PlayerState> get state => player.playerStateStream;

  /// EveryAyah folder of the reciter (verse by verse, free).
  static String reciter = 'Alafasy_128kbps';

  static String verseUrl(VerseRef v) =>
      'https://everyayah.com/data/$reciter/${v.surah.toString().padLeft(3, '0')}${v.ayah.toString().padLeft(3, '0')}.mp3';

  static Future<void> play(VerseRef v) => _play(verseKey(v), verseUrl(v),
      cache: true);

  static Future<void> playSurah(int s) =>
      _play(surahKey(s), QuranSource.surahAudioUrl(s));

  /// Paused before the audio even finished loading.
  static bool _hold = false;

  static Future<void> pause() async {
    _hold = true;
    try {
      await _player?.pause();
    } catch (_) {}
  }

  static void resume() {
    _hold = false;
    player.play();
  }

  static Future<void> _play(String key, String url, {bool cache = false}) async {
    try {
      nowPlaying.value = key;
      _hold = false;
      if (cache && !kIsWeb) {
        // Kept on the phone after the first listen, so it plays offline.
        // If the cache can't start, stream it directly instead.
        try {
          await player.setAudioSource(LockCachingAudioSource(Uri.parse(url)));
        } catch (e) {
          debugPrint('Cached audio failed, streaming: $e');
          await player.setUrl(url);
        }
      } else {
        await player.setUrl(url);
      }
      // Stopped, paused or replaced while it was loading.
      if (current != key || _hold) return;
      player.play(); // completes when playback ends; don't wait for it
    } catch (e) {
      debugPrint('Recitation failed: $e');
    }
  }

  static Future<void> stop() async {
    nowPlaying.value = null;
    try {
      await _player?.stop();
    } catch (_) {}
  }

  /// True while [key] is loading or playing.
  static bool isActive(String key, PlayerState? st) =>
      current == key &&
      st != null &&
      st.playing &&
      st.processingState != ProcessingState.completed;

  static bool isLoading(PlayerState? st) =>
      st != null &&
      (st.processingState == ProcessingState.loading ||
          st.processingState == ProcessingState.buffering);
}
