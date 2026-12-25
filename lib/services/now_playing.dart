import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../data/qpc_data.dart';
import '../data/reciters.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/mark.dart';
import 'reader_player.dart';
import 'recitation.dart';

/// Tells the phone that Taahad is playing a recitation: controls in the
/// notifications, on the lock screen and on headphones, and in the "island"
/// of the phones that have one. It also keeps the recitation going when the
/// app is not in front.
class NowPlaying extends BaseAudioHandler with SeekHandler {
  NowPlaying._(this._state) {
    _reader.addListener(_soon);
    Recitation.nowPlaying.addListener(_soon);
    Recitation.sessionPlaying.addListener(_soon);
    final p = Recitation.player;
    p.playbackEventStream.listen((_) => _soon(), onError: (_) => _soon());
    p.playingStream.listen((on) {
      _soon();
      if (!on) _silenced();
    });
    p.durationStream.listen((_) => _soon());
  }

  static Future<void> init(AppState state) async {
    if (kIsWeb) return; // browsers draw their own
    try {
      await AudioService.init(
        builder: () => NowPlaying._(state),
        config: AudioServiceConfig(
          androidNotificationChannelId: 'com.ahmadrob.taahad.recitation',
          androidNotificationChannelName: state.t.recitationChannel,
          androidNotificationIcon: 'drawable/ic_stat_taahad',
          notificationColor: const Color(0xFF004D40),
          androidNotificationOngoing: true,
        ),
      );
    } catch (e) {
      debugPrint('Now playing: $e');
    }
  }

  final AppState _state;
  final _reader = ReaderPlayer.instance;

  bool get _isReader {
    final c = _reader.current;
    return c != null &&
        !_reader.hidden &&
        Recitation.current == Recitation.verseKey(c);
  }

  bool _asked = false;

  /// Many things change together between two verses: told once, after all.
  void _soon() {
    if (_asked) return;
    _asked = true;
    scheduleMicrotask(() {
      _asked = false;
      _tell();
    });
  }

  /// A call, or headphones pulled out: the page shows it as paused too.
  void _silenced() => Timer(const Duration(milliseconds: 500), () {
        final p = Recitation.player;
        if (_isReader &&
            _reader.playing &&
            !p.playing &&
            p.processingState == ProcessingState.ready) {
          _reader.pause();
        }
      });

  void _tell() {
    final key = Recitation.current;
    final p = Recitation.player;
    final session = Recitation.session != null;
    final reader = _isReader;
    final surah = key != null && key.startsWith('s:');
    // A single verse inside a question is not something to control from the
    // lock screen.
    final show = key != null &&
        (session ||
            reader ||
            (surah && p.processingState != ProcessingState.completed));
    if (!show) {
      if (playbackState.value.processingState != AudioProcessingState.idle) {
        playbackState.add(PlaybackState());
        _item = null;
      }
      return;
    }

    _describe(key);
    final playing = session ? Recitation.sessionPlaying.value : p.playing;
    final controls = [
      if (reader) MediaControl.skipToPrevious,
      playing ? MediaControl.pause : MediaControl.play,
      if (reader) MediaControl.skipToNext,
    ];
    playbackState.add(PlaybackState(
      controls: controls,
      systemActions: session ? const {} : const {MediaAction.seek},
      androidCompactActionIndices: [
        for (var i = 0; i < controls.length; i++) i
      ],
      // Between two verses it is still one recitation.
      processingState: switch (p.processingState) {
        ProcessingState.buffering => AudioProcessingState.buffering,
        ProcessingState.ready => AudioProcessingState.ready,
        _ => session
            ? AudioProcessingState.ready
            : AudioProcessingState.buffering,
      },
      playing: playing,
      updatePosition: p.position,
      bufferedPosition: p.bufferedPosition,
      speed: p.speed,
    ));
  }

  MediaItem? _item;

  void _describe(String key) {
    final t = _state.t;
    final parts = key.split(':').map(int.tryParse).toList();
    final s = parts[1]!;
    final whole = key.startsWith('s:');
    final by = whole ? reciters.first : reciterOf(Recitation.reciter);
    final art = _art[s];
    final item = MediaItem(
      id: key,
      title: whole
          ? t.surahTitle(s)
          : t.recitingTitle(VerseRef(s, parts[2]!)),
      artist: t.isAr ? by.ar : by.en,
      album: t.isAr ? 'تعاهَد' : 'Taahad',
      duration: Recitation.player.duration,
      artUri: art,
    );
    final old = _item;
    if (old == null ||
        old.id != item.id ||
        old.title != item.title ||
        old.artist != item.artist ||
        old.duration != item.duration ||
        old.artUri != item.artUri) {
      _item = item;
      mediaItem.add(item);
    }
    if (art == null) _draw(s);
  }

  // ---- the picture ----
  final _art = <int, Uri>{};
  final _drawing = <int>{};

  Future<void> _draw(int surah) async {
    if (!_drawing.add(surah)) return;
    try {
      final dir = Directory(
          '${(await getApplicationSupportDirectory()).path}/covers');
      final file = File('${dir.path}/3-$surah.png');
      if (!await file.exists()) {
        await dir.create(recursive: true);
        await file.writeAsBytes(await cover(surah), flush: true);
      }
      _art[surah] = file.uri;
      _soon();
    } catch (e) {
      debugPrint('Cover: $e'); // the player then has no picture
    }
  }

  /// The cover of a surah: its name in the Mushaf's calligraphy, signed with
  /// the two dots, on the brand's green field. Android's own player shows only
  /// the middle band of it, with the title on its lower half: the name is
  /// in the upper half of that band.
  static Future<Uint8List> cover(int surah, {int side = 800}) async {
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final w = side.toDouble();
    paintPattern(canvas, Size.square(w), scale: w / 1150, calm: 0.9);

    TextPainter name(double size) => TextPainter(
          text: TextSpan(
              text: QpcData.surahNameGlyph(surah),
              style: TextStyle(
                  fontFamily: 'QpcSurahNames',
                  fontSize: size,
                  height: 1.1,
                  color: Colors.white)),
          textDirection: TextDirection.rtl,
        )..layout();
    // The glyphs have wide blank sides: the ink takes about four fifths.
    final trial = name(100);
    final tp = name((100 * w * 0.76 / trial.width).clamp(60, w * 0.33));
    trial.dispose();
    tp.paint(canvas, Offset((w - tp.width) / 2, w * 0.415 - tp.height / 2));
    tp.dispose();

    canvas.save();
    canvas.translate(w / 2, w * 0.74);
    canvas.scale(w * 0.20 / 620);
    paintMark(canvas, MarkInk.reverse);
    canvas.restore();

    final image = await rec.endRecording().toImage(side, side);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  // ---- what the buttons do ----
  @override
  Future<void> play() async {
    final session = Recitation.session;
    if (session != null) {
      session.play();
    } else if (_isReader) {
      _reader.resume();
    } else {
      Recitation.resume();
    }
  }

  @override
  Future<void> pause() async {
    final session = Recitation.session;
    if (session != null) {
      session.pause();
    } else if (_isReader) {
      await _reader.pause();
    } else {
      await Recitation.pause();
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_isReader) _reader.next();
  }

  @override
  Future<void> skipToPrevious() async {
    if (_isReader) _reader.previous();
  }

  @override
  Future<void> seek(Duration position) => Recitation.player.seek(position);

  @override
  Future<void> stop() async {
    Recitation.session?.pause();
    if (_reader.current != null) {
      await _reader.stop();
    } else {
      await Recitation.stop();
    }
  }

  /// The app was swiped away: a recitation goes on, silence ends.
  @override
  Future<void> onTaskRemoved() async {
    if (!playbackState.value.playing) await stop();
  }
}
