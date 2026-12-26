import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../state/app_state.dart';
import 'mushaf_download.dart';

/// Shows the Mushaf download in the phone's notifications, with a bar and a
/// pause button. While it shows, Android lets the download go on when the app
/// is not in front.
class DownloadNotice {
  DownloadNotice._();
  static const _channel = MethodChannel('taahad/download');

  /// Whose language the words are in.
  static late AppState state;
  static bool _on = false;
  static (String, int)? _last;
  static Timer? _enough;

  static void init(AppState s) {
    state = s;
    if (_on || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _on = true;
    final d = MushafDownload.instance;
    _channel.setMethodCallHandler((c) async {
      if (c.method == 'pause') d.pause();
    });
    d.addListener(_show);
    unawaited(d.goOn());
  }

  static void _show() {
    final d = MushafDownload.instance;
    final t = state.t;
    final waits = d.state == DownloadState.waiting ||
        d.state == DownloadState.onMobile;
    if (!d.running && !waits) {
      _enough?.cancel();
      _enough = null;
      if (_last == null) return;
      _last = null;
      final away = WidgetsBinding.instance.lifecycleState !=
          AppLifecycleState.resumed;
      // Not in front: say how it ended, once.
      final end = !away
          ? null
          : d.done
              ? t.offlineDone
              : d.state == DownloadState.full
                  ? t.offlineFull(d.saved ?? 0)
                  : null;
      _send('hide', {'title': t.offlineTitle, 'text': end});
      return;
    }
    if (d.running) {
      _enough?.cancel();
      _enough = null;
    } else {
      // Not a notification that waits all day.
      _enough ??= Timer(const Duration(minutes: 10), () {
        _last = null;
        _send('hide', {'title': '', 'text': null});
      });
      if (!_enough!.isActive) return;
    }
    final saved = d.saved ?? 0;
    final percent = saved * 100 ~/ MushafDownload.pages;
    final text = d.running
        ? t.percent(percent / 100)
        : d.state == DownloadState.onMobile
            ? t.offlineOnMobileShort
            : t.offlineWaitingShort;
    if (_last == (text, percent)) return;
    _last = (text, percent);
    _send('show', {
      'title': t.offlineTitle,
      'text': text,
      'percent': percent,
      'pause': t.offlinePause,
      'channel': t.offlineChannel,
    });
  }

  static Future<void> _send(String what, Map<String, Object?> args) async {
    try {
      await _channel.invokeMethod<void>(what, args);
    } catch (e) {
      debugPrint('Download notice: $e');
    }
  }
}
