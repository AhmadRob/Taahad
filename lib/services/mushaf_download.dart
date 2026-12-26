import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'page_font_cache_stub.dart'
    if (dart.library.io) 'page_font_cache_io.dart' as cache;
import 'page_fonts.dart';

/// Where the pages are kept, and where they come from.
abstract class PageStore {
  Future<int> count();
  Future<bool> exists(int page);
  Future<void> write(int page, Uint8List bytes);

  /// Removes every saved page.
  Future<void> clear();

  /// How many bytes they take.
  Future<int> size();

  /// One page from the internet; null when it could not be had.
  Future<Uint8List?> fetch(int page);

  /// Drops whatever is being fetched.
  void abort();

  /// Whether the internet now in use costs the user by the megabyte (the
  /// phone's own data, not Wi-Fi).
  Future<bool> metered();

  /// Whether a download was going on when the app was last closed.
  Future<bool> left();
  Future<void> setLeft(bool on);
}

class _PhoneStore implements PageStore {
  http.Client? _client;

  @override
  Future<int> count() => cache.count();
  @override
  Future<bool> exists(int page) => cache.exists(page);
  @override
  Future<void> write(int page, Uint8List bytes) => cache.write(page, bytes);
  @override
  Future<void> clear() => cache.clear();
  @override
  Future<int> size() => cache.size();

  @override
  Future<Uint8List?> fetch(int page) async {
    try {
      final r = await (_client ??= http.Client())
          .get(Uri.parse(PageFonts.url(page)))
          .timeout(const Duration(seconds: 30));
      return r.statusCode == 200 && r.bodyBytes.length > 1000
          ? r.bodyBytes
          : null;
    } catch (_) {
      return null;
    }
  }

  @override
  void abort() {
    _client?.close();
    _client = null;
  }

  @override
  Future<bool> metered() async {
    try {
      return await const MethodChannel('taahad/download')
              .invokeMethod<bool>('metered') ??
          false;
    } catch (_) {
      return false; // not known here
    }
  }

  static const _key = 'mushaf_download_on';

  @override
  Future<bool> left() async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? false;
  @override
  Future<void> setLeft(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    on ? await prefs.setBool(_key, true) : await prefs.remove(_key);
  }
}

enum DownloadState {
  idle,
  running,

  /// Stopped by the user.
  paused,

  /// No internet. Tries again by itself.
  waiting,

  /// The Wi-Fi went and the phone's own data took over. Goes on by itself
  /// when Wi-Fi is back, or when the user says so.
  onMobile,

  /// The phone has no room left.
  full,
}

/// Saving the whole Mushaf on the phone. One download for the whole app: it
/// goes on when Settings is closed, can be paused, and picks up where it
/// stopped, because a saved page is never asked for again.
class MushafDownload extends ChangeNotifier {
  MushafDownload([PageStore? store, this.retry = const Duration(seconds: 15)])
      : _store = store ?? _PhoneStore();

  static final instance = MushafDownload();
  static const pages = 604;

  final PageStore _store;

  /// How long to wait before trying the internet again.
  final Duration retry;

  /// Pages on the phone; null until it has been looked up.
  int? saved;
  DownloadState state = DownloadState.idle;

  bool get running => state == DownloadState.running;
  bool get done => (saved ?? 0) >= pages;

  /// Changes with every start and stop; an older run then ends quietly.
  Object _turn = Object();
  bool _mobileOk = false;
  Timer? _again;

  void _set(DownloadState s) {
    state = s;
    notifyListeners();
  }

  Future<void> look() async {
    if (running) return;
    final turn = _turn;
    final n = await _store.count();
    if (turn != _turn) return;
    saved = n;
    notifyListeners();
  }

  /// The user's own start: also on the phone's data, if that is what it has.
  Future<void> start() async {
    if (running) return;
    _again?.cancel();
    final turn = _turn = Object();
    _set(DownloadState.running);
    unawaited(_store.setLeft(true));
    _mobileOk = await _store.metered();
    if (turn == _turn) await _run(turn);
  }

  /// Goes on with a download that the closing of the app cut short.
  Future<void> goOn() async {
    if (state != DownloadState.idle || !await _store.left()) return;
    if (state != DownloadState.idle) return;
    final turn = _turn = Object();
    _mobileOk = false;
    _set(DownloadState.running);
    await _run(turn);
  }

  Future<void> _run(Object turn) async {
    final missing = <int>[];
    for (var p = 1; p <= pages; p++) {
      if (!await _store.exists(p)) missing.add(p);
    }
    if (turn != _turn) return;
    saved = pages - missing.length;
    notifyListeners();

    final again = <int>{};
    var misses = 0; // in a row
    DownloadState? stop;
    Future<void> worker() async {
      while (missing.isNotEmpty && misses < 4 && stop == null) {
        if (!_mobileOk && await _store.metered()) {
          stop = DownloadState.onMobile;
        }
        if (turn != _turn || stop != null || missing.isEmpty) return;
        final p = missing.removeAt(0);
        // The reader may have saved it meanwhile.
        var ok = await _store.exists(p);
        if (!ok && turn == _turn) {
          final bytes = await _store.fetch(p);
          if (turn != _turn) return;
          if (bytes != null) {
            try {
              await _store.write(p, bytes);
              ok = true;
            } catch (e) {
              debugPrint('Saving page $p: $e');
              stop = DownloadState.full;
            }
          }
        }
        if (turn != _turn) return;
        if (ok) {
          misses = 0;
          saved = saved! + 1;
          notifyListeners();
        } else {
          misses++;
          if (again.add(p)) missing.add(p); // each page gets a second try
        }
      }
    }

    await Future.wait([for (var i = 0; i < 4; i++) worker()]);
    if (turn != _turn) return;
    if (done) {
      unawaited(_store.setLeft(false));
      return _set(DownloadState.idle);
    }
    _set(stop ?? DownloadState.waiting);
    if (state != DownloadState.full) _again = Timer(retry, () => _try(turn));
  }

  /// Quietly looks whether the internet (or the Wi-Fi) is back.
  Future<void> _try(Object turn) async {
    if (turn != _turn) return;
    final mobile = !_mobileOk && await _store.metered();
    if (turn != _turn) return;
    if (mobile) {
      if (state != DownloadState.onMobile) _set(DownloadState.onMobile);
    } else {
      // One page first: "waiting" stays on the screen until something comes.
      for (var p = 1; p <= pages; p++) {
        if (await _store.exists(p)) continue;
        final bytes = await _store.fetch(p);
        if (turn != _turn) return;
        if (bytes == null) {
          if (state != DownloadState.waiting) _set(DownloadState.waiting);
          break;
        }
        final next = _turn = Object();
        _set(DownloadState.running);
        return _run(next);
      }
    }
    if (turn == _turn) _again = Timer(retry, () => _try(turn));
  }

  void _stop(DownloadState s) {
    _turn = Object();
    _again?.cancel();
    _store.abort();
    unawaited(_store.setLeft(false));
    _set(s);
  }

  void pause() {
    if (state == DownloadState.idle || state == DownloadState.paused) return;
    _stop(DownloadState.paused);
  }

  Future<int> size() => _store.size();

  /// Frees the space. The pages come back one by one as they are opened.
  Future<void> remove() async {
    _stop(DownloadState.idle);
    await _store.clear();
    await look();
  }
}
