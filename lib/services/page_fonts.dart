import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

  /// Loads a page font (from the phone, or downloads it). False if offline.
  static Future<bool> ensure(int page) {
    if (_loaded.contains(page)) return Future.value(true);
    return _loading[page] ??= _load(page).whenComplete(() => _loading.remove(page));
  }

  /// Loads [page] and the pages around it, so swiping is instant.
  static void prefetch(int page) {
    for (final p in [page, page + 1, page - 1, page + 2, page - 2, page + 3, page + 4, page - 3]) {
      if (p >= 1 && p <= 604) ensure(p);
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
      await loader.load();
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
