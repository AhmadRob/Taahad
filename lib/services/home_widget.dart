import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android home-screen widget. The widget reads two saved lines
/// (shared_preferences keeps them as "flutter.widget_title" and
/// "flutter.widget_line"); the channel only asks Android to redraw it.
class HomeWidget {
  HomeWidget._();

  static const _channel = MethodChannel('taahad/widget');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Saves what the widgets show, then asks Android to redraw them.
  /// widget_strip: one letter per page bar (m mastered, s steady, w weak,
  /// f new); widget_weak: one surah per line, "name|count".
  static Future<void> update(
      SharedPreferences prefs, Map<String, String> values) async {
    if (!_supported) return;
    try {
      for (final e in values.entries) {
        await prefs.setString(e.key, e.value);
      }
      await _channel.invokeMethod('update');
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }
}
