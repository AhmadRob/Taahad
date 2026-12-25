import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'page_font_cache_stub.dart'
    if (dart.library.io) 'page_font_cache_io.dart' as cache;

/// The King Fahd page fonts (QPC V2): one font per Mushaf page, in which
/// every word is a single glyph, so lines come out exactly as printed.
/// A page's font is downloaded once, kept on the phone, then loaded from
/// there. Source: QUL (Tarteel), as documented for these fonts.
class PageFonts {
  PageFonts._();

  static String url(int page) =>
      'https://static-cdn.tarteel.ai/qul/fonts/quran_fonts/v2/ttf/p$page.ttf';

  static String family(int page) => 'QPC2P$page';

  static final Set<int> _loaded = {};
  static final Map<int, Future<bool>> _loading = {};

  /// Pages whose font is ready to draw.
  static final ready = ValueNotifier<int>(0);

  static bool isLoaded(int page) => _loaded.contains(page);

  /// Set by the reader from the first touch of a swipe until the page has
  /// come to rest. A font that arrives meanwhile waits: every new font makes
  /// Flutter measure all the text on screen again, and in the middle of a
  /// quick flick that was a visible stutter.
  static final moving = ValueNotifier<bool>(false);

  static Future<void> _still() {
    if (!moving.value) return Future.value();
    final done = Completer<void>();
    void look() {
      if (moving.value) return;
      moving.removeListener(look);
      done.complete();
    }

    moving.addListener(look);
    return done.future;
  }

  /// For the check on the emulator: what work was done, and when.
  static void Function(String what)? trace;

  /// Loads a page font (from the phone, or downloads it). False if offline.
  static Future<bool> ensure(int page) {
    if (_loaded.contains(page)) return Future.value(true);
    return _loading[page] ??= _load(page).whenComplete(() => _loading.remove(page));
  }

  static int _round = 0;

  /// Gets the pages around [page] ready, nearest first, a few at a time and
  /// only while [resting]: each new font makes Flutter measure all text
  /// again, which must never happen under a moving finger.
  static Future<void> prefetch(int page, bool Function() resting,
      {bool near = false}) async {
    final round = ++_round;
    final wanted = [
      page,
      for (final d in near
          ? const [1, -1]
          : const [1, -1, 2, 3, -2, 4, 5, -3, 6, 7, 8])
        page + d
    ].where((p) => p >= 1 && p <= 604 && !_loaded.contains(p)).toList();
    for (var i = 0; i < wanted.length; i += 3) {
      if (round != _round || !resting()) return;
      await Future.wait(
          [for (final p in wanted.skip(i).take(3)) ensure(p)]);
      await Future.delayed(const Duration(milliseconds: 50));
    }
  }

  static Future<bool> _load(int page) async {
    try {
      Uint8List? bytes = await cache.read(page);
      if (bytes == null) {
        final r = await http
            .get(Uri.parse(url(page)))
            .timeout(const Duration(seconds: 20));
        if (r.statusCode != 200 || r.bodyBytes.length < 1000) return false;
        bytes = r.bodyBytes;
        await cache.write(page, bytes);
      }
      final loader = FontLoader(family(page))
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await _still();
      trace?.call('font $page');
      await loader.load();
      // One frame later the engine has it everywhere.
      await WidgetsBinding.instance.endOfFrame;
      _loaded.add(page);
      ready.value++;
      return true;
    } catch (e) {
      debugPrint('Page font $page: $e');
      return false;
    }
  }

  /// How many page fonts are saved on the phone.
  static Future<int> savedCount() => cache.count();

  /// Downloads every page, a few at a time. [onProgress] gets 0..604.
  static Future<int> downloadAll(void Function(int done) onProgress,
      {bool Function()? cancelled}) async {
    var done = 0;
    final pages = List.generate(604, (i) => i + 1);
    Future<void> worker() async {
      while (pages.isNotEmpty) {
        if (cancelled?.call() ?? false) return;
        final p = pages.removeAt(0);
        if (!await cache.exists(p)) {
          try {
            final r = await http.get(Uri.parse(url(p)));
            if (r.statusCode == 200) await cache.write(p, r.bodyBytes);
          } catch (_) {}
        }
        onProgress(++done);
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    return done;
  }

  static bool get canSaveOffline => cache.supported;
}
